-- Editing a post's text, as Instagram lets people edit a caption: only the author, only the text (photos, listing
-- details and the time stay as posted), and the post then says "Edited". Its hashtags follow the new text.

alter table public.posts add column edited_at timestamptz;

grant update (body) on public.posts to authenticated;

-- A post hidden by moderators cannot be edited back into the feed; it stays hidden whatever its text.
create policy "Authors edit their own posts"
  on public.posts for update to authenticated
  using (author_id = (select auth.uid()) and hidden_at is null)
  with check (author_id = (select auth.uid()));

-- Set by the server, so "Edited" cannot be faked or hidden. Saving the same text again is not an edit.
create function private.mark_post_edited()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.body is distinct from old.body then
    new.edited_at := now();
  end if;
  return new;
end;
$$;

create trigger posts_mark_edited before update of body on public.posts
  for each row execute function private.mark_post_edited();

revoke execute on function private.mark_post_edited () from public;

-- The post's tags are rebuilt from its new text. They keep the post's own time, so tag pages stay in posting order.
create function private.resave_post_hashtags()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.post_hashtags where post_id = new.id;
  insert into public.post_hashtags (post_id, tag, post_created_at)
  select new.id, tag, new.created_at from unnest(private.extract_hashtags(new.body)) as tag;
  return null;
end;
$$;

create trigger posts_resave_hashtags after update of body on public.posts
  for each row when (new.body is distinct from old.body) execute function private.resave_post_hashtags();

revoke execute on function private.resave_post_hashtags () from public;
