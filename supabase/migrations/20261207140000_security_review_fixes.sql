-- Fixes from the security review of post editing and levels (2026-12-07).
--
-- 1. Post editing let an author change a reported post before staff looked at it, so the moderation queue showed
--    the new, harmless text and the evidence was gone. Every edit now keeps the text it replaced, readable by the
--    author and by moderators and admins only; the moderation queue in the staff panel shows it through
--    post_edit_history(). Edits are also limited to 20 an hour per person, as posting is, since each one
--    rewrites the post's hashtags.
-- 2. Founding Member numbers were "how many are given + 1". Once a numbered account was deleted for good, that
--    number was already taken, the insert quietly did nothing, and nobody got the badge again. It is now "highest
--    number given + 1", up to 1,000.

create table public.post_edits (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.posts (id) on delete cascade,
  author_id uuid not null references public.profiles (id) on delete cascade,
  -- The text as it was before this edit.
  old_body text,
  created_at timestamptz not null default now()
);

create index post_edits_post_idx on public.post_edits (post_id, created_at desc);
-- The hourly edit limit counts a person's recent edits.
create index post_edits_author_idx on public.post_edits (author_id, created_at desc);

alter table public.post_edits enable row level security;
revoke insert, update, delete on public.post_edits from anon, authenticated;

create policy "Authors and moderators see what a post said before"
  on public.post_edits for select to authenticated
  using (author_id = (select auth.uid()) or private.staff_role() in ('moderator', 'admin'));

create trigger post_edits_rate_limit before insert on public.post_edits
  for each row execute function private.enforce_rate_limit('author_id', '20', '1 hour');

create function private.keep_post_edit()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.post_edits (post_id, author_id, old_body) values (old.id, old.author_id, old.body);
  return new;
end;
$$;

create trigger posts_keep_edit before update of body on public.posts
  for each row when (new.body is distinct from old.body)
  execute function private.keep_post_edit();

revoke execute on function private.keep_post_edit () from public;

-- For the moderation queue: each post's ten most recent earlier versions, newest first, and how many edits it has
-- had in all. At most 50 posts, as the queue shows.
create function public.post_edit_history(post_ids uuid[])
returns table (post_id uuid, old_body text, edited_at timestamptz, edit_count bigint)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform private.require_staff(array['moderator', 'admin']);
  return query
    select ids.id, recent.old_body, recent.created_at,
           (select count(*) from public.post_edits c where c.post_id = ids.id)
    from unnest(post_ids[1:50]) as ids (id)
    cross join lateral (
      select e.old_body, e.created_at from public.post_edits e
      where e.post_id = ids.id order by e.created_at desc limit 10
    ) as recent
    order by ids.id, recent.created_at desc;
end;
$$;

revoke execute on function public.post_edit_history (uuid[]) from public, anon;
grant execute on function public.post_edit_history (uuid[]) to authenticated;

create or replace function private.founding_member_badge()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  highest integer;
begin
  perform pg_advisory_xact_lock(hashtext('founding_member'));
  select coalesce(max(number), 0) into highest from public.user_badges where number is not null;
  if highest < 1000 then
    insert into public.user_badges (user_id, badge_id, number) values (new.id, 'founding_member', highest + 1)
    on conflict do nothing;
  end if;
  return null;
end;
$$;
