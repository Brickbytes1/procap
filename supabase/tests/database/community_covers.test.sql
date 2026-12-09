-- Community covers: anyone signed in can read a community's cover; nobody can set it through the API; the covers
-- bucket is public to read and has no upload rule.
begin;
create extension if not exists pgtap with schema extensions;
select plan(4);

insert into auth.users (id, phone, aud, role) values ('e3000000-0000-0000-0000-000000000001', '945000100001', 'authenticated', 'authenticated');
insert into public.profiles (id, full_name, city, confirmed_adult) values ('e3000000-0000-0000-0000-000000000001', 'Cover Tester', 'jaipur', true);
insert into public.community_groups (id, name, city, created_by, cover_path)
values ('e3100000-0000-0000-0000-000000000001', 'Cover Club', 'jaipur', null, 'e3100000/cover.jpg');

set local role authenticated;
set local request.jwt.claims = '{"sub": "e3000000-0000-0000-0000-000000000001", "role": "authenticated"}';
select is((select cover_path from public.community_groups where id = 'e3100000-0000-0000-0000-000000000001'), 'e3100000/cover.jpg',
  'a signed-in person sees the cover');
select throws_ok($$update public.community_groups set cover_path = 'x/y.jpg' where id = 'e3100000-0000-0000-0000-000000000001'$$,
  '42501', null, 'nobody can set a cover through the API');
reset role;

select is((select public from storage.buckets where id = 'community-covers'), true, 'covers are public pictures');
select is((select count(*)::integer from pg_policies where schemaname = 'storage' and tablename = 'objects'
  and (qual like '%community-covers%' or with_check like '%community-covers%')), 0, 'no upload rule for covers yet');

select * from finish();
rollback;
