-- Followers and Following on every profile: anyone signed in sees the counts and lists, without deleted or suspended
-- accounts, and the follows table itself still shows each person only their own rows.
begin;
create extension if not exists pgtap with schema extensions;
select plan(11);

select has_index('public', 'follows', 'follows_followee_idx', 'Followers is read newest first through an index');
select has_index('public', 'follows', 'follows_follower_idx', 'Following is read newest first through an index');

-- Ravi (2) and Meena (3) follow Asha (1); Asha follows Ravi. Kiran (4) only looks.
insert into auth.users (id, phone, aud, role)
  select ('a0000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid, '9330000000' || n, 'authenticated', 'authenticated'
  from generate_series(1, 4) n;
insert into public.profiles (id, full_name, city, confirmed_adult) values
  ('a0000000-0000-0000-0000-000000000001', 'Asha', 'jaipur', true),
  ('a0000000-0000-0000-0000-000000000002', 'Ravi', 'jaipur', true),
  ('a0000000-0000-0000-0000-000000000003', 'Meena', 'jaipur', true),
  ('a0000000-0000-0000-0000-000000000004', 'Kiran', 'jaipur', true);
insert into public.follows (follower_id, followee_id, created_at) values
  ('a0000000-0000-0000-0000-000000000002', 'a0000000-0000-0000-0000-000000000001', now() - interval '2 hours'),
  ('a0000000-0000-0000-0000-000000000003', 'a0000000-0000-0000-0000-000000000001', now() - interval '1 hour'),
  ('a0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000002', now());

set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000004", "role": "authenticated"}';
select results_eq($$ select followers, following from public.follow_counts('a0000000-0000-0000-0000-000000000001') $$,
  $$ values (2::bigint, 1::bigint) $$, 'Kiran sees how many follow Asha and how many she follows');
select results_eq($$ select full_name from public.follow_list('a0000000-0000-0000-0000-000000000001', true) $$,
  $$ values ('Meena'), ('Ravi') $$, 'and who follows her, newest first');
select results_eq($$ select full_name from public.follow_list('a0000000-0000-0000-0000-000000000001', false) $$,
  $$ values ('Ravi') $$, 'and whom she follows');
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
select results_eq($$ select full_name, followed_by_me from public.follow_list('a0000000-0000-0000-0000-000000000001', true) $$,
  $$ values ('Meena', false), ('Ravi', true) $$, 'each row says whether the reader follows that person');
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000004", "role": "authenticated"}';
select results_eq(
  $$ select full_name from public.follow_list('a0000000-0000-0000-0000-000000000001', true, now() - interval '1 hour', 'a0000000-0000-0000-0000-000000000003') $$,
  $$ values ('Ravi') $$, 'the next page starts after the cursor');
select is((select count(*) from public.follows where followee_id = 'a0000000-0000-0000-0000-000000000001'), 0::bigint,
  'the follows table still shows Kiran none of Asha''s rows');

reset role;
update public.profiles set suspended_at = now() where id = 'a0000000-0000-0000-0000-000000000003';
set local role authenticated;
select results_eq($$ select followers from public.follow_counts('a0000000-0000-0000-0000-000000000001') $$,
  $$ values (1::bigint) $$, 'a suspended follower is not counted');
select is((select count(*) from public.follow_list('a0000000-0000-0000-0000-000000000003', false)), 0::bigint,
  'and a suspended account''s list shows nothing');

set local role anon;
select throws_ok($$ select * from public.follow_counts('a0000000-0000-0000-0000-000000000001') $$, '42501', null,
  'signed-out visitors cannot read follows');

select * from finish();
rollback;
