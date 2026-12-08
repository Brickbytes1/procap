-- Security review fixes: an edit keeps the text it replaced for the author and moderators only, edits are limited to 20
-- an hour, and Founding Member numbers carry on after a numbered account is deleted.
begin;
create extension if not exists pgtap with schema extensions;
select plan(11);

delete from public.user_badges;
insert into auth.users (id, phone, aud, role)
select ('e1000000-0000-0000-0000-00000000000' || n)::uuid, '94400000000' || n, 'authenticated', 'authenticated'
from generate_series(1, 5) as n;
insert into public.profiles (id, full_name, city, confirmed_adult)
select ('e1000000-0000-0000-0000-00000000000' || n)::uuid, 'Person ' || n, 'jaipur', true from generate_series(1, 3) as n;
insert into public.profiles (id, full_name, city, confirmed_adult) values ('e1000000-0000-0000-0000-000000000005', 'Person 5', 'jaipur', true);
insert into public.staff_members (user_id, role) values
  ('e1000000-0000-0000-0000-000000000003', 'moderator'), ('e1000000-0000-0000-0000-000000000005', 'verifier');
insert into public.posts (id, author_id, body)
values ('f1000000-0000-0000-0000-000000000001', 'e1000000-0000-0000-0000-000000000001', 'Something rude');

set local role authenticated;
set local request.jwt.claims = '{"sub": "e1000000-0000-0000-0000-000000000001", "role": "authenticated"}';
update public.posts set body = 'Something nice' where id = 'f1000000-0000-0000-0000-000000000001';
select is((select old_body from public.post_edits), 'Something rude', 'the author sees what the post said before');
select throws_ok($$delete from public.post_edits$$, '42501', null, 'and cannot wipe it');

set local request.jwt.claims = '{"sub": "e1000000-0000-0000-0000-000000000003", "role": "authenticated"}';
select is((select old_body from public.post_edits), 'Something rude', 'moderators see it, for reports');
select is((select old_body || ' / ' || edit_count from public.post_edit_history(array['f1000000-0000-0000-0000-000000000001'::uuid])),
  'Something rude / 1', 'the queue gets earlier versions and the edit count');

set local request.jwt.claims = '{"sub": "e1000000-0000-0000-0000-000000000005", "role": "authenticated"}';
select is((select count(*)::integer from public.post_edits), 0, 'verifiers do not');
select throws_ok($$select * from public.post_edit_history(array['f1000000-0000-0000-0000-000000000001'::uuid])$$,
  '42501', null, 'nor can they use the queue history');

set local request.jwt.claims = '{"sub": "e1000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select is((select count(*)::integer from public.post_edits), 0, 'nobody else does');
select throws_ok($$select * from public.post_edit_history(array['f1000000-0000-0000-0000-000000000001'::uuid])$$,
  '42501', null, 'or uses the queue history');

set local request.jwt.claims = '{"sub": "e1000000-0000-0000-0000-000000000001", "role": "authenticated"}';
select lives_ok($$
  do $do$ begin
    for n in 2..20 loop
      update public.posts set body = 'Edit ' || n where id = 'f1000000-0000-0000-0000-000000000001';
    end loop;
  end $do$;
$$, 'twenty edits in an hour are fine');
select throws_ok($$update public.posts set body = 'One too many' where id = 'f1000000-0000-0000-0000-000000000001'$$,
  'P0001', 'rate_limited', 'the 21st is refused');
reset role;

-- Founding Members 1 to 4; number 2 leaves for good; the next person is number 5, not a clash with 4.
delete from public.profiles where id = 'e1000000-0000-0000-0000-000000000002';
insert into public.profiles (id, full_name, city, confirmed_adult)
values ('e1000000-0000-0000-0000-000000000004', 'Person 4', 'jaipur', true);
select is((select number from public.user_badges where user_id = 'e1000000-0000-0000-0000-000000000004'), 5,
  'numbers carry on after a deleted account');

select * from finish();
rollback;
