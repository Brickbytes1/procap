-- Explore's "Following" switch: posts by the people the reader follows. Security invoker, so the posts policy
-- still hides removed posts and deleted accounts; the app pages it newest first (posts_author_idx).
create function public.following_feed()
returns setof public.posts
language sql
stable
security invoker
set search_path = ''
as $$
  select p.*
  from public.posts p
  join public.follows f on f.followee_id = p.author_id and f.follower_id = (select auth.uid())
$$;

revoke execute on function public.following_feed() from public, anon;
grant execute on function public.following_feed() to authenticated;
