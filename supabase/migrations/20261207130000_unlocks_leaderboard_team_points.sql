-- Levels, step 3: what levels unlock, team points, and the city leaderboard.
--
-- Unlocks (PRD rank ladder): posting a story and joining or creating a community group need level 2, Bronze, for
-- everyone, decided by the owner on 2026-12-07. The server refuses with the message 'level_too_low', which the app
-- turns into a friendly line. Groups someone is already in stay theirs; only new joins are checked. The other
-- unlocks (teams, hashtag challenges, boosts, courses) wait for those features.
--
-- Team points: +50 when someone you invited is still active a week after joining (earns a streak day on day 7 or
-- later), once per person, ten a day.
--
-- Leaderboard: points this week (from Monday, Indian time) and of all time, top 50 per city, worked out every hour
-- by a background job and never counted while someone waits.

-- The level a person's points reach today.
create function private.current_level(person uuid)
returns smallint
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(max(l.level), 1)::smallint from public.levels l
  where l.min_points <= (select coalesce(sum(e.points), 0) from public.point_events e where e.user_id = person);
$$;

-- The trigger's argument names the column holding the person. Rows with no person (made by staff or the server)
-- are not checked.
create function private.require_level_2()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  person uuid := (to_jsonb(new) ->> tg_argv[0])::uuid;
begin
  if person is not null and private.current_level(person) < 2 then
    raise exception 'level_too_low' using errcode = '42501', hint = 'Reach level 2 (Bronze) first';
  end if;
  return new;
end;
$$;

create trigger stories_need_level_2 before insert on public.stories
  for each row execute function private.require_level_2('author_id');
create trigger community_groups_need_level_2 before insert on public.community_groups
  for each row execute function private.require_level_2('created_by');
create trigger community_group_members_need_level_2 before insert on public.community_group_members
  for each row execute function private.require_level_2('user_id');

-- Team points.
alter table public.point_events drop constraint point_events_source_check;
alter table public.point_events add constraint point_events_source_check
  check (source in ('post', 'post_removed', 'post_liked', 'game_level', 'streak_day', 'streak_week', 'team_member'));

create function private.points_for_active_invitee()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  inviter uuid;
begin
  select i.inviter_id into inviter
  from public.invites i
  join public.profiles p on p.id = i.invitee_id
  where i.invitee_id = new.user_id and p.created_at <= now() - interval '7 days';
  if inviter is not null then
    perform private.award_points(inviter, 'team_member', new.user_id::text, 50, 10);
  end if;
  return null;
end;
$$;

create trigger point_events_team_points after insert on public.point_events
  for each row when (new.source = 'streak_day')
  execute function private.points_for_active_invitee();

-- The leaderboard, rebuilt every hour.
create table public.points_leaderboard (
  period text not null check (period in ('week', 'all')),
  city text not null,
  place integer not null check (place between 1 and 50),
  user_id uuid not null references public.profiles (id) on delete cascade,
  points integer not null,
  level smallint not null,
  primary key (period, city, place)
);

alter table public.points_leaderboard enable row level security;
revoke all on public.points_leaderboard from anon, authenticated;

-- The weekly totals read only this week's rows.
create index point_events_created_idx on public.point_events (created_at);

create function private.refresh_points_leaderboard()
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.points_leaderboard;
  with week_start as (
    select date_trunc('week', now() at time zone 'Asia/Kolkata') at time zone 'Asia/Kolkata' as at
  ),
  all_time as (
    select user_id, sum(points)::integer as points from public.point_events group by user_id
  ),
  this_week as (
    select user_id, sum(points)::integer as points from public.point_events, week_start
    where created_at >= week_start.at group by user_id
  ),
  totals as (
    select 'all' as period, user_id, points from all_time
    union all
    select 'week', user_id, points from this_week
  ),
  ranked as (
    select t.period, p.city, t.user_id, t.points,
           row_number() over (partition by t.period, p.city order by t.points desc, t.user_id) as place
    from totals t
    join public.profiles p on p.id = t.user_id and p.deleted_at is null and p.suspended_at is null
    where t.points > 0
  )
  insert into public.points_leaderboard (period, city, place, user_id, points, level)
  select r.period, r.city, r.place, r.user_id, r.points,
         (select max(l.level) from public.levels l where l.min_points <= coalesce(a.points, 0))
  from ranked r
  left join all_time a on a.user_id = r.user_id
  where r.place <= 50;
end;
$$;

revoke execute on function
  private.current_level (uuid),
  private.require_level_2 (),
  private.points_for_active_invitee (),
  private.refresh_points_leaderboard ()
from public;

select cron.schedule('refresh-points-leaderboard', '10 * * * *', $$select private.refresh_points_leaderboard()$$);

-- The top 50 in the signed-in person's city, this week or of all time.
create function public.city_leaderboard(all_time boolean)
returns table (place integer, person_id uuid, full_name text, avatar_path text, points integer, level smallint)
language sql
stable
security definer
set search_path = ''
as $$
  select b.place, p.id, p.full_name, p.avatar_path, b.points, b.level
  from public.points_leaderboard b
  join public.profiles p on p.id = b.user_id and p.deleted_at is null and p.suspended_at is null
  where b.period = case when all_time then 'all' else 'week' end
    and b.city = (select me.city from public.profiles me where me.id = (select auth.uid()))
  order by b.place;
$$;

revoke execute on function public.city_leaderboard (boolean) from public, anon;
grant execute on function public.city_leaderboard (boolean) to authenticated;
