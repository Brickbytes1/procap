-- Explore's Following feed shows only posts by the people the reader follows.
begin;
create extension if not exists pgtap with schema extensions;
select plan(4);

-- Ravi (2) follows Asha (1), not Meena (3).
insert into auth.users (id, phone, aud, role)
  select ('a0000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid, '9320000000' || n, 'authenticated', 'authenticated'
  from generate_series(1, 3) n;
insert into public.profiles (id, full_name, city, confirmed_adult) values
  ('a0000000-0000-0000-0000-000000000001', 'Asha', 'jaipur', true),
  ('a0000000-0000-0000-0000-000000000002', 'Ravi', 'jaipur', true),
  ('a0000000-0000-0000-0000-000000000003', 'Meena', 'jaipur', true);
insert into public.follows (follower_id, followee_id) values
  ('a0000000-0000-0000-0000-000000000002', 'a0000000-0000-0000-0000-000000000001');
insert into public.posts (author_id, body) values
  ('a0000000-0000-0000-0000-000000000001', 'Asha one'),
  ('a0000000-0000-0000-0000-000000000001', 'Asha two'),
  ('a0000000-0000-0000-0000-000000000003', 'Meena one');

set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select is((select count(*) from public.following_feed()), 2::bigint, 'the reader sees the posts of whom they follow');
select is((select count(*) from public.following_feed() where body like 'Meena%'), 0::bigint, 'and nobody else''s');

reset role;
update public.posts set hidden_at = now(), hidden_reason = 'removed' where body = 'Asha two';
set local role authenticated;
select is((select count(*) from public.following_feed()), 1::bigint, 'a removed post stays hidden');

set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000003", "role": "authenticated"}';
select is((select count(*) from public.following_feed()), 0::bigint, 'someone who follows nobody sees nothing');
reset role;

select * from finish();
rollback;
