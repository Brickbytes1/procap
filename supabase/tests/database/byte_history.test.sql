-- Your bytes keeps an author's expired bytes for them alone; everyone else still loses them at expiry.
begin;
create extension if not exists pgtap with schema extensions;
select plan(8);

-- Asha (1) drops bytes; Ravi (2) follows her.
insert into auth.users (id, phone, aud, role)
  select ('a0000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid, '9300000000' || n, 'authenticated', 'authenticated'
  from generate_series(1, 2) n;
insert into public.profiles (id, full_name, city, confirmed_adult) values
  ('a0000000-0000-0000-0000-000000000001', 'Asha', 'jaipur', true),
  ('a0000000-0000-0000-0000-000000000002', 'Ravi', 'jaipur', true);
insert into public.follows (follower_id, followee_id) values
  ('a0000000-0000-0000-0000-000000000002', 'a0000000-0000-0000-0000-000000000001');
-- One byte that expired a week ago.
insert into public.bytes (id, author_id, media_path, created_at, expires_at) values
  ('c0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000001',
   'a0000000-0000-0000-0000-000000000001/c0000000-0000-0000-0000-000000000001.jpg',
   now() - interval '8 days', now() - interval '7 days');

select is((select count(*) from cron.job where jobname = 'remove-expired-bytes'), 0::bigint,
  'no nightly job deletes expired bytes');

set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
select is((select count(*) from public.bytes), 1::bigint, 'the author still sees their expired byte');
select ok(private.can_fetch_byte_file('a0000000-0000-0000-0000-000000000001/c0000000-0000-0000-0000-000000000001.jpg'),
  'and can fetch its photo');

set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select is((select count(*) from public.bytes), 0::bigint, 'a follower does not see an expired byte');
select is((select count(*) from public.bytes_row()), 0::bigint, 'nor in their row');
select ok(not private.can_fetch_byte_file('a0000000-0000-0000-0000-000000000001/c0000000-0000-0000-0000-000000000001.jpg'),
  'nor fetch its photo');
delete from public.bytes;

set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
select is((select count(*) from public.bytes), 1::bigint, 'nor delete it');
delete from public.bytes where id = 'c0000000-0000-0000-0000-000000000001';
reset role;
select is((select count(*) from public.storage_cleanup_queue
  where bucket_id = 'bytes' and object_name = 'a0000000-0000-0000-0000-000000000001/c0000000-0000-0000-0000-000000000001.jpg'),
  1::bigint, 'deleting a byte queues its photo for removal');

select * from finish();
rollback;
