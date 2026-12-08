-- Game progress: the server decides what counts (one level a day), works out the streak, and shows a
-- player's progress only to them and the people who follow them.
begin;
create extension if not exists pgtap with schema extensions;
select plan(17);

-- Asha (1) plays; Ravi (2) follows her; Meena (3) does not.
insert into auth.users (id, phone, aud, role)
  select ('a0000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid, '9310000000' || n, 'authenticated', 'authenticated'
  from generate_series(1, 3) n;
insert into public.profiles (id, full_name, city, confirmed_adult) values
  ('a0000000-0000-0000-0000-000000000001', 'Asha', 'jaipur', true),
  ('a0000000-0000-0000-0000-000000000002', 'Ravi', 'jaipur', true),
  ('a0000000-0000-0000-0000-000000000003', 'Meena', 'jaipur', true);
insert into public.follows (follower_id, followee_id) values
  ('a0000000-0000-0000-0000-000000000002', 'a0000000-0000-0000-0000-000000000001');

set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';

select throws_ok($$ insert into public.game_progress (user_id, game_id, stars) values ('a0000000-0000-0000-0000-000000000001', 'realty_rush', 999) $$,
  '42501', null, 'nobody writes their own score directly');
select throws_ok($$ select public.record_game_level('realty_rush', 4) $$, '22023', null, 'stars stay between 1 and 3');
select is((select stars from public.record_game_level('realty_rush', 3)), 3, 'level 1 counts');
select is((select levels_solved from public.record_game_level('realty_rush', 3)), 1, 'a second level the same day does not count');
select is((select streak from public.game_progress), 1, 'the first day starts a 1-day streak');

-- Pretend level 1 was yesterday: today's level carries the streak on.
reset role;
update public.game_progress set last_played_on = (now() at time zone 'Asia/Kolkata')::date - 1;
set local role authenticated;
select is((select streak from public.record_game_level('realty_rush', 2)), 2, 'playing the next day carries the streak on');
select is((select stars from public.game_progress), 5, 'stars add up');

-- A missed day starts the streak again.
reset role;
update public.game_progress set last_played_on = (now() at time zone 'Asia/Kolkata')::date - 3;
set local role authenticated;
select is((select streak from public.game_leaderboard()), 0, 'a broken streak shows as 0');
select is((select streak from public.record_game_level('realty_rush', 1)), 1, 'after a missed day the streak starts again');

select is((select stars from public.record_game_level('tower_sort', 2)), 2, 'each game keeps its own day');
select is((select stars from public.game_leaderboard()), 8, 'the leaderboard adds up stars across games');
select is((select stars from public.record_game_level('smash_city', 1)), 1, 'Smash City results count too');
select throws_ok($$ select public.record_game_level('chess', 3) $$, '22023', null, 'only known games count');

set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select is((select count(*) from public.game_progress), 3::bigint, 'a follower sees the progress of whom they follow');
select is((select full_name from public.game_leaderboard()), 'Asha', 'and finds them on their leaderboard');

set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000003", "role": "authenticated"}';
select is((select count(*) from public.game_progress), 0::bigint, 'someone who does not follow sees nothing');
select is((select count(*) from public.game_leaderboard()), 0::bigint, 'and has an empty leaderboard');
reset role;

select * from finish();
rollback;
