-- Sharing a post into a chat: a post message points at a post the sender can see, with an optional note; it cannot
-- point at a hidden post, and other kinds of message cannot carry a post.
begin;
create extension if not exists pgtap with schema extensions;
select plan(7);

insert into auth.users (id, phone, aud, role) values
  ('a0000000-0000-0000-0000-000000000001', '920000000001', 'authenticated', 'authenticated'),
  ('b0000000-0000-0000-0000-000000000002', '920000000002', 'authenticated', 'authenticated'),
  ('c0000000-0000-0000-0000-000000000003', '920000000003', 'authenticated', 'authenticated');
insert into public.profiles (id, full_name, city, confirmed_adult) values
  ('a0000000-0000-0000-0000-000000000001', 'Asha', 'jaipur', true),
  ('b0000000-0000-0000-0000-000000000002', 'Ravi', 'jaipur', true),
  ('c0000000-0000-0000-0000-000000000003', 'Neha', 'jaipur', true);
insert into public.posts (id, author_id, body) values
  ('40000000-0000-0000-0000-000000000001', 'c0000000-0000-0000-0000-000000000003', 'Plot near the ring road'),
  ('40000000-0000-0000-0000-000000000002', 'c0000000-0000-0000-0000-000000000003', 'Removed post');
update public.posts set hidden_at = now(), hidden_reason = 'removed' where id = '40000000-0000-0000-0000-000000000002';

set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
create temporary table chat on commit drop as
  select public.start_direct_conversation('b0000000-0000-0000-0000-000000000002') as id;
grant select on chat to authenticated;

select lives_ok(
  format($$insert into public.messages (id, conversation_id, kind, post_id)
    values ('30000000-0000-0000-0000-000000000001', %L, 'post', '40000000-0000-0000-0000-000000000001')$$, (select id from chat)),
  'a member shares a post on its own'
);
select lives_ok(
  format($$insert into public.messages (id, conversation_id, kind, post_id, body)
    values ('30000000-0000-0000-0000-000000000002', %L, 'post', '40000000-0000-0000-0000-000000000001', 'Look at this')$$, (select id from chat)),
  'or with a note'
);
select results_eq($$select last_message_kind, last_message_preview from public.my_chats()$$, $$values ('post', 'Look at this')$$,
  'the chat list knows the last message was a shared post, with its note');
select throws_ok(
  format($$insert into public.messages (id, conversation_id, kind, post_id)
    values ('30000000-0000-0000-0000-000000000003', %L, 'post', '40000000-0000-0000-0000-000000000002')$$, (select id from chat)),
  '42501', null, 'a hidden post cannot be shared'
);
select throws_ok(
  format($$insert into public.messages (id, conversation_id, kind)
    values ('30000000-0000-0000-0000-000000000004', %L, 'post')$$, (select id from chat)),
  '23514', null, 'a post message needs its post'
);
select throws_ok(
  format($$insert into public.messages (id, conversation_id, body, post_id)
    values ('30000000-0000-0000-0000-000000000005', %L, 'Hi', '40000000-0000-0000-0000-000000000001')$$, (select id from chat)),
  '23514', null, 'a text message cannot carry a post'
);

set local request.jwt.claims = '{"sub": "b0000000-0000-0000-0000-000000000002", "role": "authenticated"}';
select results_eq($$select post_id from public.messages where kind = 'post' order by created_at, id$$,
  $$values ('40000000-0000-0000-0000-000000000001'::uuid), ('40000000-0000-0000-0000-000000000001'::uuid)$$,
  'the other member reads which post was shared');

select * from finish();
rollback;
