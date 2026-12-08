-- People can drop several bytes at once from the gallery, so the daily limit goes from 30 to 100. Still a limit:
-- anything a stranger can trigger is rate-limited.
drop trigger bytes_rate_limit on public.bytes;
create trigger bytes_rate_limit before insert on public.bytes
  for each row execute function private.enforce_rate_limit('author_id', '100', '1 day');
