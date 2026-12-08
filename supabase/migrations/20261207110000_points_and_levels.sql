-- Points and levels, step 1. Points are never stored as a total: every award or reversal is one row in point_events,
-- and a level is the sum compared with the thresholds in levels. Only the server awards points, from triggers on the
-- things people do; the app can read its own rows and nothing else. Days are Indian days, as in the games.
--
-- What earns points now: a post (+5, three a day), a post reaching five likes from other people (+2, ten a day), a
-- game level (+10, one a day per game, decided by record_game_level), and the daily streak (+5 a day you post or
-- play, +50 on every seventh day in a row). A post that moderators remove takes its points back.

create table public.point_events (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  source text not null check (source in ('post', 'post_removed', 'post_liked', 'game_level', 'streak_day', 'streak_week')),
  points integer not null check (points <> 0),
  -- What the points are for (a post id, a game and day, a day), so the same thing never pays twice.
  source_key text not null,
  created_at timestamptz not null default now(),
  unique (user_id, source, source_key)
);

-- History, newest first, and the daily caps (rows of one source since the start of today).
create index point_events_history_idx on public.point_events (user_id, created_at desc, id desc);
create index point_events_cap_idx on public.point_events (user_id, source, created_at);

alter table public.point_events enable row level security;
revoke insert, update, delete on public.point_events from anon, authenticated;

create policy "People see their own points"
  on public.point_events for select to authenticated
  using (user_id = (select auth.uid()));

-- The six levels and the points each starts at. Their names live in the app's translation files.
create table public.levels (
  level smallint primary key check (level between 1 and 6),
  min_points integer not null unique check (min_points >= 0)
);

insert into public.levels (level, min_points) values (1, 0), (2, 200), (3, 600), (4, 1500), (5, 4000), (6, 10000);

alter table public.levels enable row level security;
revoke insert, update, delete on public.levels from anon, authenticated;

create policy "Signed-in people see the levels"
  on public.levels for select to authenticated
  using (true);

-- The daily streak: days in a row with a post or a game level.
create table public.streaks (
  user_id uuid primary key references public.profiles (id) on delete cascade,
  current_days integer not null default 0 check (current_days >= 0),
  longest_days integer not null default 0 check (longest_days >= 0),
  last_day date
);

alter table public.streaks enable row level security;
revoke insert, update, delete on public.streaks from anon, authenticated;

create policy "People see their own streak"
  on public.streaks for select to authenticated
  using (user_id = (select auth.uid()));

-- Awards points once per (person, source, key), and only while the person is under today's cap for that source.
-- A null cap means no cap. Returns whether anything was awarded.
create function private.award_points(person uuid, point_source text, key text, points integer, daily_cap integer)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  today_start timestamptz := date_trunc('day', now() at time zone 'Asia/Kolkata') at time zone 'Asia/Kolkata';
begin
  -- One award at a time per person, so two posts at the same moment cannot both slip under the cap.
  perform pg_advisory_xact_lock(hashtext('award_points'), hashtext(person::text));
  if daily_cap is not null and (
    select count(*) from public.point_events
    where user_id = person and source = point_source and created_at >= today_start
  ) >= daily_cap then
    return false;
  end if;
  insert into public.point_events (user_id, source, source_key, points)
  values (person, point_source, key, points)
  on conflict do nothing;
  return found;
end;
$$;

-- Counts today in the person's streak (once a day) and pays the streak points.
create function private.touch_streak(person uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  today date := (now() at time zone 'Asia/Kolkata')::date;
  streak public.streaks;
begin
  insert into public.streaks (user_id) values (person) on conflict do nothing;
  select * into streak from public.streaks where user_id = person for update;
  if streak.last_day = today then
    return;
  end if;

  update public.streaks
     set current_days = case when last_day = today - 1 then current_days + 1 else 1 end,
         last_day = today
   where user_id = person
  returning * into streak;
  update public.streaks set longest_days = greatest(longest_days, current_days) where user_id = person;

  perform private.award_points(person, 'streak_day', today::text, 5, null);
  if streak.current_days % 7 = 0 then
    perform private.award_points(person, 'streak_week', today::text, 50, null);
  end if;
end;
$$;

create function private.points_for_post()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.award_points(new.author_id, 'post', new.id::text, 5, 3);
  perform private.touch_streak(new.author_id);
  return null;
end;
$$;

create trigger posts_award_points after insert on public.posts
  for each row execute function private.points_for_post();

-- A post removed by moderators gives back what it earned. Held posts keep their points until a decision.
create function private.points_back_for_removed_post()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  earned integer;
begin
  select coalesce(sum(points), 0) into earned from public.point_events
  where user_id = new.author_id and source in ('post', 'post_liked') and source_key = new.id::text;
  if earned > 0 then
    perform private.award_points(new.author_id, 'post_removed', new.id::text, -earned, null);
  end if;
  return null;
end;
$$;

create trigger posts_take_back_points after update of hidden_reason on public.posts
  for each row when (new.hidden_reason = 'removed' and old.hidden_reason is distinct from 'removed')
  execute function private.points_back_for_removed_post();

-- Pays the author when the fifth person other than themselves likes the post. Unliking and liking again does not
-- pay twice (the key is the post).
create function private.points_for_liked_post()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  author uuid;
  likers integer;
begin
  select author_id into author from public.posts where id = new.post_id and hidden_at is null;
  if author is null or author = new.user_id then
    return null;
  end if;
  select count(*) into likers from (
    select 1 from public.post_likes where post_id = new.post_id and user_id <> author limit 5
  ) as first_five;
  if likers = 5 then
    perform private.award_points(author, 'post_liked', new.post_id::text, 2, 10);
  end if;
  return null;
end;
$$;

create trigger post_likes_award_points after insert on public.post_likes
  for each row execute function private.points_for_liked_post();

-- record_game_level already allows one level a day per game; each one it counts pays.
create function private.points_for_game_level()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.award_points(new.user_id, 'game_level', new.game_id || ':' || new.last_played_on::text, 10, null);
  perform private.touch_streak(new.user_id);
  return null;
end;
$$;

create trigger game_progress_award_points after update of levels_solved on public.game_progress
  for each row when (new.levels_solved > old.levels_solved)
  execute function private.points_for_game_level();

revoke execute on function
  private.award_points (uuid, text, text, integer, integer),
  private.touch_streak (uuid),
  private.points_for_post (),
  private.points_back_for_removed_post (),
  private.points_for_liked_post (),
  private.points_for_game_level ()
from public;

-- The signed-in person's points, level, where the level starts and the next begins (null at the top), and their
-- streak. A streak not continued yesterday or today shows as 0.
create function public.my_level()
returns table (points integer, level smallint, level_min integer, next_min integer, streak_days integer, longest_days integer)
language sql
stable
security definer
set search_path = ''
as $$
  with me as (
    select greatest(coalesce(sum(e.points), 0), 0)::integer as points
    from public.point_events e where e.user_id = (select auth.uid())
  ),
  reached as (
    select l.level, l.min_points from public.levels l, me where l.min_points <= me.points order by l.level desc limit 1
  )
  select me.points, reached.level, reached.min_points,
         (select min(l.min_points) from public.levels l where l.level > reached.level),
         coalesce((select s.current_days from public.streaks s
                   where s.user_id = (select auth.uid())
                     and s.last_day >= (now() at time zone 'Asia/Kolkata')::date - 1), 0),
         coalesce((select s.longest_days from public.streaks s where s.user_id = (select auth.uid())), 0)
  from me, reached
  where (select auth.uid()) is not null;
$$;

revoke execute on function public.my_level () from public, anon;
grant execute on function public.my_level () to authenticated;
