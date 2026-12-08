-- Stories: 24-hour photo stories, shown in a row at the top of Explore to the people who follow the author. Unlike
-- bytes they can be watched again until they expire; each viewer's first look is recorded, so the row can mark a
-- story as seen. Photos sit in a private bucket that only the author and their followers can fetch from while the
-- story is live.

create table public.stories (
  id uuid primary key default gen_random_uuid(),
  author_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  -- '<author>/<story id>.jpg' in the stories bucket; the insert rule makes sure of it.
  media_path text not null,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default now() + interval '24 hours',
  check (expires_at > created_at and expires_at <= created_at + interval '24 hours')
);

-- A person's own stories, newest first; also the rate limit's count.
create index stories_author_idx on public.stories (author_id, created_at desc, id desc);
-- The nightly clean-up finds expired stories.
create index stories_expires_idx on public.stories (expires_at);
-- The bucket rule looks a story up by its photo.
create index stories_media_path_idx on public.stories (media_path);

create table public.story_views (
  story_id uuid not null references public.stories (id) on delete cascade,
  viewer_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  viewed_at timestamptz not null default now(),
  primary key (story_id, viewer_id)
);

create index story_views_viewer_idx on public.story_views (viewer_id, viewed_at desc);
-- The author's Viewed by list, latest first.
create index story_views_story_idx on public.story_views (story_id, viewed_at desc, viewer_id desc);

alter table public.stories enable row level security;
alter table public.story_views enable row level security;
revoke all on public.stories, public.story_views from anon, authenticated;
grant select, delete on public.stories to authenticated;
grant insert (id, media_path) on public.stories to authenticated;
grant select on public.story_views to authenticated;
grant insert (story_id) on public.story_views to authenticated;

-- Whether the signed-in person may see this story: their own, or a live story by someone they follow (and can see:
-- deleted and suspended people are hidden).
create function private.can_see_story(story_author uuid, story_expires_at timestamptz)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select story_author = (select auth.uid())
    or (story_expires_at > now()
      and exists (select 1 from public.follows f where f.follower_id = (select auth.uid()) and f.followee_id = story_author)
      and exists (select 1 from public.profiles p where p.id = story_author and p.deleted_at is null and p.suspended_at is null));
$$;
revoke execute on function private.can_see_story (uuid, timestamptz) from public;
grant execute on function private.can_see_story (uuid, timestamptz) to authenticated;

create policy "People see their own stories and live ones of whom they follow" on public.stories for select to authenticated
  using (private.can_see_story(author_id, expires_at));
create policy "People post stories as themselves, into their own folder" on public.stories for insert to authenticated
  with check (author_id = (select auth.uid()) and media_path = author_id::text || '/' || id::text || '.jpg');
create policy "People delete their own stories" on public.stories for delete to authenticated
  using (author_id = (select auth.uid()));

create policy "Viewers see their views, authors see who viewed" on public.story_views for select to authenticated
  using (viewer_id = (select auth.uid())
    or exists (select 1 from public.stories s where s.id = story_views.story_id and s.author_id = (select auth.uid())));
create policy "People mark stories they can see as seen, as themselves" on public.story_views for insert to authenticated
  with check (viewer_id = (select auth.uid())
    and exists (select 1 from public.stories s where s.id = story_id and private.can_see_story(s.author_id, s.expires_at)));

create trigger stories_rate_limit before insert on public.stories
  for each row execute function private.enforce_rate_limit('author_id', '30', '1 day');

-- The Stories row: the reader's own live stories and those of the people they follow, oldest first within each
-- author (the order they are watched in), with whether the reader has seen each and, on the reader's own, how many
-- people viewed it (story_views' primary key makes that count an index lookup). Bounded: stories live 24 hours and
-- each person posts at most 30 a day; the row holds the 200 newest.
create function public.stories_row()
returns table (story_id uuid, author_id uuid, author_name text, author_photo_path text, media_path text,
  created_at timestamptz, seen boolean, view_count integer)
language sql
stable
security invoker
set search_path = ''
as $$
  select * from (
    select s.id as story_id, s.author_id, p.full_name as author_name, p.avatar_path as author_photo_path, s.media_path,
      s.created_at,
      s.author_id = (select auth.uid())
        or exists (select 1 from public.story_views v where v.story_id = s.id and v.viewer_id = (select auth.uid())) as seen,
      case when s.author_id = (select auth.uid())
        then (select count(*) from public.story_views v where v.story_id = s.id)::integer else 0 end as view_count
    from public.stories s
    join public.profiles p on p.id = s.author_id
    where s.expires_at > now()
      and (s.author_id = (select auth.uid())
        or s.author_id in (select f.followee_id from public.follows f where f.follower_id = (select auth.uid())))
    order by s.created_at desc, s.id desc
    limit 200
  ) newest
  order by created_at, story_id;
$$;
revoke execute on function public.stories_row () from public, anon;
grant execute on function public.stories_row () to authenticated;

-------------------------------------------------------------------------------
-- Storage: private. Authors upload into their own folder; followers fetch a photo while its story is live.
-------------------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('stories', 'stories', false, 2097152, array['image/jpeg']);

create function private.can_fetch_story_file(object_name text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select (storage.foldername(object_name))[1] = (select auth.uid())::text
    or exists (
      select 1 from public.stories s
      where s.media_path = object_name and private.can_see_story(s.author_id, s.expires_at)
    );
$$;
revoke execute on function private.can_fetch_story_file (text) from public;
grant execute on function private.can_fetch_story_file (text) to authenticated;

create policy "People upload stories into their own folder"
  on storage.objects for insert to authenticated
  with check (bucket_id = 'stories' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "Authors and followers fetch live story photos"
  on storage.objects for select to authenticated
  using (bucket_id = 'stories' and private.can_fetch_story_file(name));

-- Nightly: expired stories are deleted a day after they expire (authors still see who viewed until then), and their
-- photos go to the remove-stored-files queue.
create function private.remove_expired_stories()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  removed integer;
begin
  with gone as (
    delete from public.stories where expires_at < now() - interval '1 day' returning media_path
  )
  insert into public.storage_cleanup_queue (bucket_id, object_name)
  select 'stories', media_path from gone
  on conflict do nothing;
  get diagnostics removed = row_count;
  return removed;
end;
$$;
revoke execute on function private.remove_expired_stories () from public;

select cron.schedule('remove-expired-stories', '20 3 * * *', $$select private.remove_expired_stories()$$);
