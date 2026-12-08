-- Procap design: a headline and short bio on the profile's credential card, and posts people save for later
-- (the Saved screen on the profile).

alter table public.profiles
  add column headline text check (char_length(headline) between 1 and 60 and headline ~ '[^[:space:]]'),
  add column bio text check (char_length(bio) between 1 and 300 and bio ~ '[^[:space:]]');
grant select (headline, bio), update (headline, bio) on public.profiles to authenticated;

create table public.saved_posts (
  user_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  post_id uuid not null references public.posts (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, post_id)
);

-- The Saved screen, newest first, by a (created_at, post_id) cursor; also the rate limit's count.
create index saved_posts_user_idx on public.saved_posts (user_id, created_at desc, post_id desc);
-- Removing a post's saves when it goes (the cascade) without scanning the table.
create index saved_posts_post_idx on public.saved_posts (post_id);

alter table public.saved_posts enable row level security;
revoke all on public.saved_posts from anon, authenticated;
grant select, delete on public.saved_posts to authenticated;
grant insert (post_id) on public.saved_posts to authenticated;

-- Saves are private: nobody sees what someone else saved. A hidden post, or one by a deleted or suspended person,
-- drops out of the list because the posts rule no longer shows it.
create policy "People see their own saved posts that they can still see" on public.saved_posts for select to authenticated
  using (user_id = (select auth.uid()) and exists (select 1 from public.posts p where p.id = saved_posts.post_id));
create policy "People save posts they can see" on public.saved_posts for insert to authenticated
  with check (user_id = (select auth.uid()) and exists (select 1 from public.posts p where p.id = saved_posts.post_id));
create policy "People unsave their own saved posts" on public.saved_posts for delete to authenticated
  using (user_id = (select auth.uid()));

create trigger saved_posts_rate_limit before insert on public.saved_posts
  for each row execute function private.enforce_rate_limit('user_id', '500', '1 day');
