-- Your bytes keeps every byte you have dropped, not only live ones. Expired bytes were deleted a day after expiry;
-- now they stay until their author deletes them (or their account goes). Viewers are unaffected: the select rule,
-- bytes_row(), open_byte() and the photo rule already hide an expired byte from everyone but its author.
select cron.unschedule('remove-expired-bytes');
drop function private.remove_expired_bytes();

-- Deleting a byte also removes its photo, now that the nightly clean-up no longer does.
create function private.queue_removed_byte_photo()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.storage_cleanup_queue (bucket_id, object_name) values ('bytes', old.media_path)
  on conflict do nothing;
  return old;
end;
$$;
revoke execute on function private.queue_removed_byte_photo () from public;

create trigger bytes_queue_photo_removal after delete on public.bytes
  for each row execute function private.queue_removed_byte_photo();
