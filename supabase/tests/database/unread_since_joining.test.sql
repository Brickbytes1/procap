-- A group's messages from before the reader joined never count as unread, even when an older read mark exists
-- (someone removed and added back): no blue dot and no badge for a chat that then shows nothing.
begin;
create extension if not exists pgtap with schema extensions;
select plan(4);

insert into auth.users (id, phone, aud, role) values
  ('a0000000-0000-0000-0000-000000000001', '940000000001', 'authenticated', 'authenticated'),
  ('b0000000-0000-0000-0000-000000000002', '940000000002', 'authenticated', 'authenticated');
insert into public.profiles (id, full_name, city, confirmed_adult) values
  ('a0000000-0000-0000-0000-000000000001', 'Asha', 'jaipur', true),
  ('b0000000-0000-0000-0000-000000000002', 'Ravi', 'jaipur', true);
insert into public.conversations (id, kind, title, created_by, created_at) values
  ('d0000000-0000-0000-0000-000000000001', 'group', 'Site visit', 'b0000000-0000-0000-0000-000000000002', now() - interval '1 day');
insert into public.conversation_members (conversation_id, user_id, role, joined_at, read_up_to) values
  ('d0000000-0000-0000-0000-000000000001', 'b0000000-0000-0000-0000-000000000002', 'admin', now() - interval '1 day', null),
  -- Asha read up to 3 hours ago, left, and was added back an hour ago.
  ('d0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000001', 'member', now() - interval '1 hour', now() - interval '3 hours');
insert into public.messages (conversation_id, sender_id, body, created_at) values
  ('d0000000-0000-0000-0000-000000000001', 'b0000000-0000-0000-0000-000000000002', 'While Asha was away', now() - interval '2 hours');

set local role authenticated;
set local request.jwt.claims = '{"sub": "a0000000-0000-0000-0000-000000000001", "role": "authenticated"}';
select results_eq($$select unread from public.my_chats()$$, $$values (false)$$, 'no blue dot for a message from before rejoining');
select is(public.unread_chat_count(), 0, 'and no badge');

reset role;
insert into public.messages (conversation_id, sender_id, body, created_at) values
  ('d0000000-0000-0000-0000-000000000001', 'b0000000-0000-0000-0000-000000000002', 'Welcome back', now());
set local role authenticated;
select results_eq($$select unread from public.my_chats()$$, $$values (true)$$, 'a message after joining is unread');
select is(public.unread_chat_count(), 1, 'and counts on the badge');

select * from finish();
rollback;
