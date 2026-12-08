-- Game progress on the server, so the Games tab can rank you against the people you follow. One row per player and
-- game, holding running totals; the leaderboard reads them directly instead of counting results live.
-- The app only reports "I solved today's level with S stars"; the server decides whether it counts (one a day) and
-- works out the streak and the level count.
create table public.game_progress (
  user_id uuid not null references public.profiles (id) on delete cascade,
  game_id text not null check (game_id in ('realty_rush', 'tower_sort', 'smash_city')),
  levels_solved integer not null default 0 check (levels_solved >= 0),
  stars integer not null default 0 check (stars >= 0),
  streak integer not null default 0 check (streak >= 0),
  last_played_on date,
  updated_at timestamptz not null default now(),
  primary key (user_id, game_id)
);

alter table public.game_progress enable row level security;
revoke insert, update, delete on public.game_progress from anon, authenticated;

create policy "People see their own game progress and that of whom they follow"
  on public.game_progress for select to authenticated
  using (
    user_id = (select auth.uid())
    or exists (select 1 from public.follows f where f.follower_id = (select auth.uid()) and f.followee_id = user_id)
  );

-- Records today's level. Days are Indian days. A second level the same day changes nothing; the row comes back as
-- it is.
create function public.record_game_level(game text, level_stars integer)
returns public.game_progress
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
  today date := (now() at time zone 'Asia/Kolkata')::date;
  progress public.game_progress;
begin
  if me is null then
    raise exception 'Sign in first' using errcode = '42501';
  end if;
  if game not in ('realty_rush', 'tower_sort', 'smash_city') or level_stars is null or level_stars not between 1 and 3 then
    raise exception 'Not a valid game result' using errcode = '22023';
  end if;

  insert into public.game_progress (user_id, game_id) values (me, game) on conflict do nothing;
  select * into progress from public.game_progress where user_id = me and game_id = game for update;

  if progress.last_played_on = today then
    return progress;
  end if;

  update public.game_progress
     set levels_solved = levels_solved + 1,
         stars = stars + level_stars,
         streak = case when last_played_on = today - 1 then streak + 1 else 1 end,
         last_played_on = today,
         updated_at = now()
   where user_id = me and game_id = game
  returning * into progress;
  return progress;
end;
$$;

-- You and the people you follow, most stars across every game first (top 20). A streak shows only while it is still
-- alive (played today or yesterday); a player's best live streak across the games is shown.
create function public.game_leaderboard()
returns table (person_id uuid, full_name text, avatar_path text, stars integer, levels_solved integer, streak integer)
language sql
stable
security definer
set search_path = ''
as $$
  with players as (
    select (select auth.uid()) as id
    union
    select f.followee_id from public.follows f where f.follower_id = (select auth.uid())
  ),
  totals as (
    select g.user_id,
           sum(g.stars)::integer as stars,
           sum(g.levels_solved)::integer as levels_solved,
           max(case when g.last_played_on >= (now() at time zone 'Asia/Kolkata')::date - 1 then g.streak else 0 end) as streak
    from players
    join public.game_progress g on g.user_id = players.id and g.levels_solved > 0
    group by g.user_id
  )
  select p.id, p.full_name, p.avatar_path, t.stars, t.levels_solved, t.streak
  from totals t
  join public.profiles p on p.id = t.user_id and p.deleted_at is null and p.suspended_at is null
  order by t.stars desc, t.levels_solved desc, p.id
  limit 20;
$$;

revoke execute on function public.record_game_level (text, integer), public.game_leaderboard () from public, anon;
grant execute on function public.record_game_level (text, integer), public.game_leaderboard () to authenticated;
