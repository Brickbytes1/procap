-- The Messages page marks chats with something new and filters to them (All / Unread / Groups), so each row of the
-- chat list says whether it is unread. Same rule as unread_chat_count(). Otherwise my_chats() is unchanged.
drop function public.my_chats (timestamptz, uuid);
create function public.my_chats(before_at timestamptz default null, before_id uuid default null)
returns table (
  conversation_id uuid,
  kind text,
  title text,
  other_person_id uuid,
  other_name text,
  other_photo_path text,
  last_message_at timestamptz,
  last_message_preview text,
  last_message_kind text,
  last_sender_id uuid,
  unread boolean
)
language sql
stable
security invoker
set search_path = ''
as $$
  select c.id, c.kind, c.title, other.user_id, p.full_name, p.avatar_path, c.last_message_at,
    case when hidden then '' else c.last_message_preview end,
    case when hidden then 'text' else c.last_message_kind end,
    case when hidden then null else c.last_sender_id end,
    c.last_sender_id is distinct from mine.user_id and c.last_message_at > coalesce(mine.read_up_to, mine.joined_at)
  from public.conversation_members mine
  join public.conversations c on c.id = mine.conversation_id
  -- A group's last message from before the reader joined stays hidden.
  cross join lateral (select c.kind = 'group' and c.last_message_at < mine.joined_at as hidden) h
  left join public.conversation_members other
    on c.kind = 'direct' and other.conversation_id = c.id and other.user_id <> mine.user_id
  left join public.profiles p on p.id = other.user_id
  where mine.user_id = (select auth.uid())
    and c.last_message_at is not null
    -- A direct chat whose other person deleted their account drops out of the list.
    and (c.kind = 'group' or p.id is not null)
    and (before_at is null or (c.last_message_at, c.id) < (before_at, before_id))
  order by c.last_message_at desc, c.id desc
  limit 20;
$$;

revoke execute on function public.my_chats (timestamptz, uuid) from public, anon;
grant execute on function public.my_chats (timestamptz, uuid) to authenticated;
