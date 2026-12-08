-- Badges: earned once on the server from what people do, kept when points go back, seen only by their owner, and
-- marked celebrated only by them.
begin;
create extension if not exists pgtap with schema extensions;
select plan(15);

-- Start from no Founding Members, so the numbers below are certain whatever the local data holds.
delete from public.user_badges;

insert into auth.users (id, phone, aud, role)
select ('b1000000-0000-0000-0000-00000000000' || n)::uuid, '94200000000' || n, 'authenticated', 'authenticated'
from generate_series(1, 3) as n;
insert into public.profiles (id, full_name, city, confirmed_adult)
select ('b1000000-0000-0000-0000-00000000000' || n)::uuid, 'Person ' || n, 'jaipur', true from generate_series(1, 3) as n;

select is((select array_agg(number order by number) from public.user_badges where badge_id = 'founding_member'),
  array[1, 2, 3], 'new profiles become numbered Founding Members');

-- A first post gives first_post once.
insert into public.posts (author_id, body) values
  ('b1000000-0000-0000-0000-000000000001', 'One'), ('b1000000-0000-0000-0000-000000000001', 'Two');
select is((select count(*)::integer from public.user_badges where user_id = 'b1000000-0000-0000-0000-000000000001' and badge_id = 'first_post'),
  1, 'the first post gives a badge, once');

-- 205 points reach level 2.
insert into public.point_events (user_id, source, source_key, points)
values ('b1000000-0000-0000-0000-000000000001', 'streak_week', 'seed', 195);
select ok(exists(select 1 from public.user_badges where user_id = 'b1000000-0000-0000-0000-000000000001' and badge_id = 'level_2'),
  'reaching 200 points gives the level 2 badge');
select ok(not exists(select 1 from public.user_badges where user_id = 'b1000000-0000-0000-0000-000000000001' and badge_id = 'level_3'),
  'but not level 3');

-- A big jump gives every level passed.
insert into public.point_events (user_id, source, source_key, points)
values ('b1000000-0000-0000-0000-000000000002', 'streak_week', 'seed', 1600);
select is((select array_agg(badge_id order by badge_id) from public.user_badges where user_id = 'b1000000-0000-0000-0000-000000000002' and badge_id like 'level_%'),
  array['level_2', 'level_3', 'level_4'], 'a jump to 1600 gives levels 2, 3 and 4');

-- Points taken back do not take the badge.
insert into public.point_events (user_id, source, source_key, points)
values ('b1000000-0000-0000-0000-000000000002', 'post_removed', 'x', -1500);
select ok(exists(select 1 from public.user_badges where user_id = 'b1000000-0000-0000-0000-000000000002' and badge_id = 'level_4'),
  'a level badge stays after points go back');

-- Ten game levels.
insert into public.point_events (user_id, source, source_key, points)
select 'b1000000-0000-0000-0000-000000000003', 'game_level', 'tower_sort:' || n, 10 from generate_series(1, 9) as n;
select ok(not exists(select 1 from public.user_badges where user_id = 'b1000000-0000-0000-0000-000000000003' and badge_id = 'games_10'),
  'nine game levels are not enough');
insert into public.point_events (user_id, source, source_key, points)
values ('b1000000-0000-0000-0000-000000000003', 'game_level', 'tower_sort:10', 10);
select ok(exists(select 1 from public.user_badges where user_id = 'b1000000-0000-0000-0000-000000000003' and badge_id = 'games_10'),
  'the tenth gives games_10');

-- Streaks of 7 and 30 days.
insert into public.streaks (user_id, current_days, longest_days, last_day)
values ('b1000000-0000-0000-0000-000000000003', 6, 6, (now() at time zone 'Asia/Kolkata')::date - 1);
select ok(not exists(select 1 from public.user_badges where user_id = 'b1000000-0000-0000-0000-000000000003' and badge_id = 'streak_7'),
  'six days are not a week');
select private.touch_streak('b1000000-0000-0000-0000-000000000003');
select ok(exists(select 1 from public.user_badges where user_id = 'b1000000-0000-0000-0000-000000000003' and badge_id = 'streak_7'),
  'the seventh day in a row gives streak_7');
update public.streaks set current_days = 30 where user_id = 'b1000000-0000-0000-0000-000000000003';
select ok(exists(select 1 from public.user_badges where user_id = 'b1000000-0000-0000-0000-000000000003' and badge_id = 'streak_30'),
  'thirty days give streak_30');

-- Only the owner sees and celebrates their badges.
set local role authenticated;
set local request.jwt.claims = '{"sub": "b1000000-0000-0000-0000-000000000001", "role": "authenticated"}';
select is((select count(*)::integer from public.user_badges where user_id <> 'b1000000-0000-0000-0000-000000000001'),
  0, 'people see only their own badges');
select throws_ok($$insert into public.user_badges (user_id, badge_id) values ('b1000000-0000-0000-0000-000000000001', 'level_6')$$,
  '42501', null, 'nobody gives themselves a badge');
select public.mark_badges_seen();
select is((select count(*)::integer from public.user_badges where seen_at is null), 0, 'mark_badges_seen marks mine');
reset role;
select ok((select count(*) from public.user_badges where user_id = 'b1000000-0000-0000-0000-000000000002' and seen_at is null) > 0,
  'and leaves everyone else''s new');

select * from finish();
rollback;
