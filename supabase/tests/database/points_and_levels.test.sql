-- Points and levels: only the server awards points, once per thing, under the daily caps; people see only their own
-- points and streak; removed posts give their points back; levels follow the sum.
begin;
create extension if not exists pgtap with schema extensions;
select plan(20);

insert into auth.users (id, phone, aud, role)
select ('a0000000-0000-0000-0000-00000000000' || n)::uuid, '94100000000' || n, 'authenticated', 'authenticated'
from generate_series(1, 7) as n;
insert into public.profiles (id, full_name, city, confirmed_adult)
select ('a0000000-0000-0000-0000-00000000000' || n)::uuid, 'Person ' || n, 'jaipur', true from generate_series(1, 7) as n;

-- Asha (1) posts four times today: three pay, the fourth is over the cap.
insert into public.posts (id, author_id, body) values
  ('e0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000001', 'One'),
  ('e0000000-0000-0000-0000-000000000002', 'a0000000-0000-0000-0000-000000000001', 'Two'),
  ('e0000000-0000-0000-0000-000000000003', 'a0000000-0000-0000-0000-000000000001', 'Three'),
  ('e0000000-0000-0000-0000-000000000004', 'a0000000-0000-0000-0000-000000000001', 'Four');

select is((select count(*)::integer from public.point_events where user_id = 'a0000000-0000-0000-0000-000000000001' and source = 'post'),
  3, 'three posts a day pay');
select is((select count(*)::integer from public.point_events where user_id = 'a0000000-0000-0000-0000-000000000001' and source = 'streak_day'),
  1, 'posting counts today in the streak once');
select is((select current_days from public.streaks where user_id = 'a0000000-0000-0000-0000-000000000001'), 1, 'a one-day streak');

-- Likes: the author's own like does not count; the fifth other person pays +2 once.
insert into public.post_likes (post_id, user_id) values
  ('e0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000001'),
  ('e0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000002'),
  ('e0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000003'),
  ('e0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000004'),
  ('e0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000005');
select is((select count(*)::integer from public.point_events where source = 'post_liked'), 0, 'four other likers are not enough');
insert into public.post_likes (post_id, user_id) values ('e0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000006');
select is((select points from public.point_events where source = 'post_liked'), 2, 'the fifth other liker pays the author');
delete from public.post_likes where post_id = 'e0000000-0000-0000-0000-000000000001' and user_id = 'a0000000-0000-0000-0000-000000000006';
insert into public.post_likes (post_id, user_id) values ('e0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000006');
insert into public.post_likes (post_id, user_id) values ('e0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000007');
select is((select count(*)::integer from public.point_events where source = 'post_liked'), 1, 'unliking and liking again does not pay twice');

-- Moderators remove the liked post: its 5 + 2 come back as a new row; holding a post takes nothing.
update public.posts set hidden_at = now(), hidden_reason = 'held' where id = 'e0000000-0000-0000-0000-000000000002';
select is((select count(*)::integer from public.point_events where source = 'post_removed'), 0, 'a held post keeps its points');
update public.posts set hidden_at = now(), hidden_reason = 'removed' where id = 'e0000000-0000-0000-0000-000000000001';
select is((select points from public.point_events where source = 'post_removed'), -7, 'a removed post gives back what it earned');
select is((select count(*)::integer from public.point_events where source = 'post'), 3, 'as a new row: the old ones stay');

-- Games: record_game_level pays +10 for the day's level, once.
set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select public.record_game_level('tower_sort', 3);
select public.record_game_level('tower_sort', 3);
select public.record_game_level('realty_rush', 1);
reset role;
select is((select sum(points)::integer from public.point_events where user_id = 'a0000000-0000-0000-0000-000000000002' and source = 'game_level'),
  20, 'one paid level a day per game');
select is((select count(*)::integer from public.point_events where user_id = 'a0000000-0000-0000-0000-000000000002' and source = 'streak_day'),
  1, 'playing counts today in the streak once');

-- Streaks: yesterday continues it, a gap restarts it, and the seventh day pays the weekly bonus.
insert into public.streaks (user_id, current_days, longest_days, last_day)
values ('a0000000-0000-0000-0000-000000000003', 6, 6, (now() at time zone 'Asia/Kolkata')::date - 1);
select private.touch_streak('a0000000-0000-0000-0000-000000000003');
insert into public.streaks (user_id, current_days, longest_days, last_day)
values ('a0000000-0000-0000-0000-000000000004', 6, 9, (now() at time zone 'Asia/Kolkata')::date - 3);
select private.touch_streak('a0000000-0000-0000-0000-000000000004');
select is((select current_days from public.streaks where user_id = 'a0000000-0000-0000-0000-000000000003'), 7, 'yesterday continues the streak');
select is((select points from public.point_events where user_id = 'a0000000-0000-0000-0000-000000000003' and source = 'streak_week'),
  50, 'the seventh day in a row pays 50');
select is((select current_days || '/' || longest_days from public.streaks where user_id = 'a0000000-0000-0000-0000-000000000004'),
  '1/9', 'a gap restarts the streak and keeps the longest');

-- Levels: 240 points is level 2, between 200 and 600.
insert into public.point_events (user_id, source, source_key, points)
values ('a0000000-0000-0000-0000-000000000005', 'streak_week', 'seed', 240);
set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000005", "role": "authenticated"}';
select is((select points || ' L' || level || ' ' || level_min || '-' || next_min from public.my_level()), '240 L2 200-600',
  'my_level gives the points, level and its range');
select is((select count(*)::integer from public.point_events), 1, 'people see only their own points');
select is((select count(*)::integer from public.levels), 6, 'everyone signed in sees the six levels');
select throws_ok($$insert into public.point_events (user_id, source, source_key, points)
  values ('a0000000-0000-0000-0000-000000000005', 'post', 'x', 1000)$$, '42501', null, 'nobody awards themselves points');
select throws_ok($$select private.award_points('a0000000-0000-0000-0000-000000000005', 'post', 'y', 1000, null)$$,
  '42501', null, 'or calls the award function');
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000006", "role": "authenticated"}';
select is((select points || ' L' || level || ' streak ' || streak_days from public.my_level()), '0 L1 streak 0',
  'a new person starts at level 1 with no streak');

select * from finish();
rollback;
