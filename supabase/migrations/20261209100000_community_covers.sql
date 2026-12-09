-- Community cover photos (2026-12-09). A community may have a cover photo; without one the app keeps drawing its
-- contour picture. Covers are public pictures, like a community's name, so they live in a public bucket that anyone
-- can read by address. Nobody can upload through the API yet: there are no write policies, so only server-side
-- tools with the secret key can add covers (for the demo and, later, for staff). Uploading by community admins
-- comes with its own write policy when that screen is built.

alter table public.community_groups
  add column cover_path text check (char_length(cover_path) between 1 and 300 and cover_path !~ '\.\.');

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('community-covers', 'community-covers', true, 2097152, array['image/jpeg', 'image/png', 'image/webp']);
