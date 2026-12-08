-- Post editing: only the author changes only the text of a visible post; the server marks it edited and its
-- hashtags follow the new text.
begin;
create extension if not exists pgtap with schema extensions;
select plan(11);

insert into auth.users (id, phone, aud, role) values
  ('a0000000-0000-0000-0000-000000000001', '940000000001', 'authenticated', 'authenticated'),
  ('b0000000-0000-0000-0000-000000000002', '940000000002', 'authenticated', 'authenticated');
insert into public.profiles (id, full_name, city, confirmed_adult) values
  ('a0000000-0000-0000-0000-000000000001', 'Asha', 'jaipur', true),
  ('b0000000-0000-0000-0000-000000000002', 'Ravi', 'jaipur', true);
insert into public.posts (id, author_id, body, created_at) values
  ('e0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000001', 'Plots in #Vaishali', now() - interval '1 day'),
  ('e0000000-0000-0000-0000-000000000002', 'a0000000-0000-0000-0000-000000000001', 'Hidden one', now() - interval '1 day');
update public.posts set hidden_at = now(), hidden_reason = 'removed' where id = 'e0000000-0000-0000-0000-000000000002';

set local role authenticated;
set local request.jwt.claims = '{"sub": "b0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
update public.posts set body = 'Ravi was here' where id = 'e0000000-0000-0000-0000-000000000001';
reset role;
select is((select body from public.posts where id = 'e0000000-0000-0000-0000-000000000001'), 'Plots in #Vaishali',
  'someone else cannot edit the post');

set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
select throws_ok($$update public.posts set created_at = now() where id = 'e0000000-0000-0000-0000-000000000001'$$,
  '42501', null, 'the author cannot change the time');
select throws_ok($$update public.posts set photos = '[]' where id = 'e0000000-0000-0000-0000-000000000001'$$,
  '42501', null, 'or anything but the text');
select throws_ok($$update public.posts set edited_at = null where id = 'e0000000-0000-0000-0000-000000000001'$$,
  '42501', null, 'or the edited mark');
select throws_ok($$update public.posts set author_id = 'b0000000-0000-0000-0000-000000000002' where id = 'e0000000-0000-0000-0000-000000000001'$$,
  '42501', null, 'or the author');
select throws_ok($$update public.posts set body = '   ' where id = 'e0000000-0000-0000-0000-000000000001'$$,
  '23514', null, 'a text post cannot be emptied');

update public.posts set body = 'Plots in #Vaishali' where id = 'e0000000-0000-0000-0000-000000000001';
select is((select edited_at from public.posts where id = 'e0000000-0000-0000-0000-000000000001'), null,
  'saving the same text is not an edit');

update public.posts set body = 'Plots in #Mansarovar and #JDA' where id = 'e0000000-0000-0000-0000-000000000001';
select isnt((select edited_at from public.posts where id = 'e0000000-0000-0000-0000-000000000001'), null,
  'the author edits the text, and the post is marked edited');
select results_eq(
  $$select tag, post_created_at = (select created_at from public.posts where id = 'e0000000-0000-0000-0000-000000000001')
    from public.post_hashtags where post_id = 'e0000000-0000-0000-0000-000000000001' order by tag$$,
  $$values ('jda', true), ('mansarovar', true)$$,
  'its hashtags follow the new text and keep the post''s time');

update public.posts set body = 'Back in the feed' where id = 'e0000000-0000-0000-0000-000000000002';
reset role;
select is((select body from public.posts where id = 'e0000000-0000-0000-0000-000000000002'), 'Hidden one',
  'a post hidden by moderators cannot be edited');

set local role anon;
select throws_ok($$update public.posts set body = 'x' where id = 'e0000000-0000-0000-0000-000000000001'$$,
  '42501', null, 'signed-out visitors cannot edit');

select * from finish();
rollback;
