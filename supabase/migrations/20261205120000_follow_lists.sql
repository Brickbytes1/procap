-- Followers and Following on every profile, like Instagram: the counts and the lists of anyone the reader can see.
-- The follows policy still lets a person read only their own rows, so these functions are the one way to see someone
-- else's; they leave out deleted and suspended accounts on both sides.

-- Following reads newest first through this index; Followers already reads through follows_followee_idx.
create index follows_follower_idx on public.follows (follower_id, created_at desc);

-- How many people follow [person] and how many they follow. Nothing for a profile the reader cannot see.
create function public.follow_counts(person uuid)
returns table (followers bigint, following bigint)
language sql
stable
security definer
set search_path = ''
as $$
  select
    (select count(*) from public.follows f
       join public.profiles p on p.id = f.follower_id and p.deleted_at is null and p.suspended_at is null
       where f.followee_id = person),
    (select count(*) from public.follows f
       join public.profiles p on p.id = f.followee_id and p.deleted_at is null and p.suspended_at is null
       where f.follower_id = person)
  from public.profiles target
  where target.id = person and target.deleted_at is null and target.suspended_at is null;
$$;

-- The people who follow [person] (followers) or whom [person] follows, newest first, 20 at a time, after the cursor.
-- Two plain queries rather than one with a case, so each reads its own index. followed_by_me sets each row's Follow
-- button without a query per row.
create function public.follow_list(person uuid, followers boolean, before_at timestamptz default null, before_id uuid default null)
returns table (person_id uuid, full_name text, avatar_path text, city text, company_name text, followed_at timestamptz,
  followed_by_me boolean)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not exists (select 1 from public.profiles t where t.id = person and t.deleted_at is null and t.suspended_at is null) then
    return;
  end if;
  if followers then
    return query
      select p.id, p.full_name, p.avatar_path, p.city, p.company_name, f.created_at,
        exists (select 1 from public.follows m where m.follower_id = (select auth.uid()) and m.followee_id = p.id)
      from public.follows f
      join public.profiles p on p.id = f.follower_id and p.deleted_at is null and p.suspended_at is null
      where f.followee_id = person
        and (before_at is null or (f.created_at, p.id) < (before_at, before_id))
      order by f.created_at desc, p.id desc
      limit 20;
  else
    return query
      select p.id, p.full_name, p.avatar_path, p.city, p.company_name, f.created_at,
        exists (select 1 from public.follows m where m.follower_id = (select auth.uid()) and m.followee_id = p.id)
      from public.follows f
      join public.profiles p on p.id = f.followee_id and p.deleted_at is null and p.suspended_at is null
      where f.follower_id = person
        and (before_at is null or (f.created_at, p.id) < (before_at, before_id))
      order by f.created_at desc, p.id desc
      limit 20;
  end if;
end;
$$;

revoke execute on function public.follow_counts (uuid), public.follow_list (uuid, boolean, timestamptz, uuid) from public, anon;
grant execute on function public.follow_counts (uuid), public.follow_list (uuid, boolean, timestamptz, uuid) to authenticated;
