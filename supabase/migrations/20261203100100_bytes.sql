-- Bytes: one-time-view photo stories. Someone drops a byte; the people who follow them can open it once, and it is
-- gone for them after that. Every byte expires 24 hours after it was dropped.
--
-- One-time is enforced on the server: the photo sits in a private bucket, and a viewer can only fetch it within five
-- minutes of opening it through open_byte(), which records the open and refuses a second one.

create table public.bytes (
  id uuid primary key default gen_random_uuid(),
  author_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  -- '<author>/<byte id>.jpg' in the bytes bucket; the insert rule makes sure of it.
  media_path text not null,
  -- The funky frame the byte shows in.
  shape text not null default 'blob' check (shape in ('blob', 'star', 'arch', 'ticket', 'burst')),
  caption text check (char_length(caption) between 1 and 80 and caption ~ '[^[:space:]]'),
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default now() + interval '24 hours',
  check (expires_at > created_at and expires_at <= created_at + interval '24 hours')
);

-- A person's own bytes, newest first; also the rate limit's count.
create index bytes_author_idx on public.bytes (author_id, created_at desc, id desc);
-- The nightly clean-up finds expired bytes.
create index bytes_expires_idx on public.bytes (expires_at);

create table public.byte_opens (
  byte_id uuid not null references public.bytes (id) on delete cascade,
  viewer_id uuid not null references public.profiles (id) on delete cascade,
  opened_at timestamptz not null default now(),
  primary key (byte_id, viewer_id)
);

create index byte_opens_viewer_idx on public.byte_opens (viewer_id, opened_at desc);

alter table public.bytes enable row level security;
alter table public.byte_opens enable row level security;
revoke all on public.bytes, public.byte_opens from anon, authenticated;
grant select, delete on public.bytes to authenticated;
grant insert (id, media_path, shape, caption) on public.bytes to authenticated;
-- Opens are written only by open_byte().
grant select on public.byte_opens to authenticated;

-- Whether the signed-in person may see this byte in their row: their own, or a live byte by someone they follow
-- (and can see: deleted and suspended people are hidden by the profiles rule).
create function private.can_see_byte(byte_author uuid, byte_expires_at timestamptz)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select byte_author = (select auth.uid())
    or (byte_expires_at > now()
      and exists (select 1 from public.follows f where f.follower_id = (select auth.uid()) and f.followee_id = byte_author)
      and exists (select 1 from public.profiles p where p.id = byte_author and p.deleted_at is null and p.suspended_at is null));
$$;
revoke execute on function private.can_see_byte (uuid, timestamptz) from public;
grant execute on function private.can_see_byte (uuid, timestamptz) to authenticated;

create policy "People see their own bytes and live bytes of people they follow" on public.bytes for select to authenticated
  using (private.can_see_byte(author_id, expires_at));
create policy "People drop bytes as themselves, into their own folder" on public.bytes for insert to authenticated
  with check (author_id = (select auth.uid()) and media_path = author_id::text || '/' || id::text || '.jpg');
create policy "People delete their own bytes" on public.bytes for delete to authenticated
  using (author_id = (select auth.uid()));

-- A viewer sees their own opens; an author sees who opened their bytes.
create policy "Viewers see their opens, authors see who opened" on public.byte_opens for select to authenticated
  using (viewer_id = (select auth.uid())
    or exists (select 1 from public.bytes b where b.id = byte_opens.byte_id and b.author_id = (select auth.uid())));

create trigger bytes_rate_limit before insert on public.bytes
  for each row execute function private.enforce_rate_limit('author_id', '30', '1 day');

-- Opens a byte once. Returns its photo's path, to fetch within five minutes; the author can open their own any time.
-- Errors: 'byte_not_found' (gone, expired or not shown to this person), 'byte_already_opened'.
create function public.open_byte(target_byte uuid)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
  found_byte public.bytes;
begin
  select * into found_byte from public.bytes b where b.id = target_byte;
  if found_byte.id is null or not private.can_see_byte(found_byte.author_id, found_byte.expires_at) then
    raise exception 'byte_not_found' using errcode = 'P0002';
  end if;
  if found_byte.author_id = me then
    return found_byte.media_path;
  end if;
  insert into public.byte_opens (byte_id, viewer_id) values (target_byte, me) on conflict do nothing;
  if not found then
    raise exception 'byte_already_opened' using errcode = 'P0001';
  end if;
  return found_byte.media_path;
end;
$$;
revoke execute on function public.open_byte (uuid) from public, anon;
grant execute on function public.open_byte (uuid) to authenticated;

-- The Bytes row: live bytes of people the reader follows, newest first, with whether the reader has opened each.
-- Bounded: bytes live 24 hours and each person drops at most 30 a day; the row shows the 50 newest.
create function public.bytes_row()
returns table (byte_id uuid, author_id uuid, author_name text, author_photo_path text, shape text, caption text,
  created_at timestamptz, opened boolean)
language sql
stable
security invoker
set search_path = ''
as $$
  select b.id, b.author_id, p.full_name, p.avatar_path, b.shape, b.caption, b.created_at,
    exists (select 1 from public.byte_opens o where o.byte_id = b.id and o.viewer_id = (select auth.uid()))
  from public.follows f
  join public.bytes b on b.author_id = f.followee_id and b.expires_at > now()
  join public.profiles p on p.id = b.author_id
  where f.follower_id = (select auth.uid())
  order by b.created_at desc, b.id desc
  limit 50;
$$;
revoke execute on function public.bytes_row () from public, anon;
grant execute on function public.bytes_row () to authenticated;

-------------------------------------------------------------------------------
-- Storage: private. Authors upload into their own folder; a viewer fetches only within five minutes of opening.
-------------------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('bytes', 'bytes', false, 2097152, array['image/jpeg']);

create function private.can_fetch_byte_file(object_name text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select (storage.foldername(object_name))[1] = (select auth.uid())::text
    or exists (
      select 1 from public.bytes b
      join public.byte_opens o on o.byte_id = b.id and o.viewer_id = (select auth.uid())
      where b.media_path = object_name and b.expires_at > now() and o.opened_at > now() - interval '5 minutes'
    );
$$;
revoke execute on function private.can_fetch_byte_file (text) from public;
grant execute on function private.can_fetch_byte_file (text) to authenticated;

create index bytes_media_path_idx on public.bytes (media_path);

create policy "People upload bytes into their own folder"
  on storage.objects for insert to authenticated
  with check (bucket_id = 'bytes' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "Authors and viewers who just opened a byte fetch its photo"
  on storage.objects for select to authenticated
  using (bucket_id = 'bytes' and private.can_fetch_byte_file(name));

-- Nightly: expired bytes are deleted a day after they expire (authors still see "seen by" until then), and their
-- photos go to the remove-stored-files queue.
create function private.remove_expired_bytes()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  removed integer;
begin
  with gone as (
    delete from public.bytes where expires_at < now() - interval '1 day' returning media_path
  )
  insert into public.storage_cleanup_queue (bucket_id, object_name)
  select 'bytes', media_path from gone
  on conflict do nothing;
  get diagnostics removed = row_count;
  return removed;
end;
$$;
revoke execute on function private.remove_expired_bytes () from public;

select cron.schedule('remove-expired-bytes', '15 3 * * *', $$select private.remove_expired_bytes()$$);
