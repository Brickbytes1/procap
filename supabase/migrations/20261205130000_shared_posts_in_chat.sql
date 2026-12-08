-- Sharing a post into a chat, like Instagram: the message points at the post and the app shows it as a card, with an
-- optional note from the sender in body. The post itself stays under its own rules: whoever opens the card sees it
-- only if the posts policy lets them (a hidden or removed post shows as unavailable).

alter table public.messages
  add column post_id uuid,
  drop constraint messages_kind_check,
  add constraint messages_kind_check check (kind in ('text', 'photo', 'voice', 'post')),
  drop constraint messages_kind_check_content,
  -- As before, plus: a shared post has its post and no file; its note is optional.
  -- (coalesce: a check that comes out unknown would pass, so a missing value must count as false.)
  add constraint messages_kind_check_content check (coalesce(
    case kind
      when 'text' then body is not null and media_path is null and post_id is null
      when 'photo' then media_path = conversation_id || '/' || id || '.jpg' and media_width is not null and media_height is not null
        and post_id is null
      when 'voice' then media_path = conversation_id || '/' || id || '.m4a' and media_duration_ms is not null and body is null
        and post_id is null
      when 'post' then post_id is not null and media_path is null
    end, false));

grant insert (post_id) on public.messages to authenticated;

-- Only a post the sender can see can be shared (the subquery runs under the sender's own posts policy).
drop policy "Members with a live account send messages as themselves" on public.messages;
create policy "Members with a live account send messages as themselves"
  on public.messages for insert to authenticated
  with check (
    sender_id = (select auth.uid())
    and private.is_conversation_member(conversation_id)
    and exists (select 1 from public.profiles p where p.id = (select auth.uid()))
    and (post_id is null or exists (select 1 from public.posts p where p.id = post_id))
  );

-- The live copy carries the post too, so the card shows without reloading the chat.
create or replace function private.deliver_message()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.conversations
  set last_message_at = new.created_at, last_message_preview = left(coalesce(new.body, ''), 100),
      last_message_kind = new.kind, last_sender_id = new.sender_id
  where id = new.conversation_id;
  perform realtime.send(
    jsonb_build_object(
      'id', new.id, 'conversation_id', new.conversation_id, 'sender_id', new.sender_id, 'body', new.body,
      'created_at', new.created_at, 'kind', new.kind, 'media_path', new.media_path, 'media_width', new.media_width,
      'media_height', new.media_height, 'media_duration_ms', new.media_duration_ms, 'post_id', new.post_id
    ),
    'message',
    'conversation:' || new.conversation_id,
    true
  );
  return null;
end;
$$;
