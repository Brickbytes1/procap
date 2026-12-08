-- The Feed's photo grid lists posts that have photos, newest first, by a (created_at, id) cursor
-- (FeedRepository.fetchPhotoPage). This index serves exactly that query without scanning text-only posts.
create index posts_photo_feed_idx on public.posts (created_at desc, id desc) where photos <> '[]'::jsonb and hidden_at is null;
