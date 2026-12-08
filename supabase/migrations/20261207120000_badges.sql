-- Badges, step 2 of levels. A badge is earned once and kept, even if points are later taken back. Reaching a level
-- is a badge too (level_2 to level_6), so the app celebrates level-ups and badges the same way: it shows every
-- badge whose seen_at is still empty, then marks them seen. Only the server awards badges, from the point_events,
-- streaks and profiles triggers below; the names live in the app's translation files.
--
-- founding_member: the first 1,000 people to set up a profile, numbered. first_post: a first post. liked_post: a
-- post liked by five other people. streak_7, streak_30: days in a row. games_10: ten game levels. level_N: level N.

create table public.user_badges (
  user_id uuid not null references public.profiles (id) on delete cascade,
  badge_id text not null check (badge_id in (
    'founding_member', 'first_post', 'liked_post', 'streak_7', 'streak_30', 'games_10',
    'level_2', 'level_3', 'level_4', 'level_5', 'level_6'
  )),
  -- The Founding Member number, 1 to 1,000; null for every other badge.
  number integer check (number between 1 and 1000),
  earned_at timestamptz not null default now(),
  -- When the app celebrated it; null until then.
  seen_at timestamptz,
  primary key (user_id, badge_id),
  check ((badge_id = 'founding_member') = (number is not null))
);

create unique index user_badges_founding_number_idx on public.user_badges (number) where number is not null;

alter table public.user_badges enable row level security;
revoke insert, update, delete on public.user_badges from anon, authenticated;

create policy "People see their own badges"
  on public.user_badges for select to authenticated
  using (user_id = (select auth.uid()));

create function private.give_badge(person uuid, badge text)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.user_badges (user_id, badge_id) values (person, badge) on conflict do nothing;
$$;

-- Badges that follow from points: the first of a kind, ten game levels, and every level the total now reaches.
create function private.badges_for_points()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  total integer;
begin
  if new.source = 'post' then
    perform private.give_badge(new.user_id, 'first_post');
  elsif new.source = 'post_liked' then
    perform private.give_badge(new.user_id, 'liked_post');
  elsif new.source = 'game_level' and (
    select count(*) from (
      select 1 from public.point_events where user_id = new.user_id and source = 'game_level' limit 10
    ) as first_ten
  ) = 10 then
    perform private.give_badge(new.user_id, 'games_10');
  end if;

  if new.points > 0 then
    select sum(points) into total from public.point_events where user_id = new.user_id;
    insert into public.user_badges (user_id, badge_id)
    select new.user_id, 'level_' || l.level from public.levels l where l.level >= 2 and l.min_points <= total
    on conflict do nothing;
  end if;
  return null;
end;
$$;

create trigger point_events_award_badges after insert on public.point_events
  for each row execute function private.badges_for_points();

create function private.badges_for_streak()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.current_days >= 7 then
    perform private.give_badge(new.user_id, 'streak_7');
  end if;
  if new.current_days >= 30 then
    perform private.give_badge(new.user_id, 'streak_30');
  end if;
  return null;
end;
$$;

create trigger streaks_award_badges after insert or update of current_days on public.streaks
  for each row when (new.current_days >= 7)
  execute function private.badges_for_streak();

-- The next Founding Member number while there are fewer than 1,000. One at a time, so no number is given twice.
create function private.founding_member_badge()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  given integer;
begin
  perform pg_advisory_xact_lock(hashtext('founding_member'));
  select count(*) into given from public.user_badges where number is not null;
  if given < 1000 then
    insert into public.user_badges (user_id, badge_id, number) values (new.id, 'founding_member', given + 1)
    on conflict do nothing;
  end if;
  return null;
end;
$$;

create trigger profiles_founding_member after insert on public.profiles
  for each row execute function private.founding_member_badge();

-- The people who set up a profile before badges existed are the first Founding Members, in the order they joined.
insert into public.user_badges (user_id, badge_id, number)
select id, 'founding_member', row_number() over (order by created_at, id)
from public.profiles
order by created_at, id
limit 1000;

revoke execute on function
  private.give_badge (uuid, text),
  private.badges_for_points (),
  private.badges_for_streak (),
  private.founding_member_badge ()
from public;

-- Marks the signed-in person's new badges as celebrated.
create function public.mark_badges_seen()
returns void
language sql
security definer
set search_path = ''
as $$
  update public.user_badges set seen_at = now() where user_id = (select auth.uid()) and seen_at is null;
$$;

revoke execute on function public.mark_badges_seen () from public, anon;
grant execute on function public.mark_badges_seen () to authenticated;
