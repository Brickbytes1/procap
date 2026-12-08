-- Search everything from the top bar (2026-12-08): people, companies, communities, hashtags, Q&A questions and
-- posts, the five best of each. Nothing about the search is stored.
--
-- Matching is "contains", case-insensitive, from 3 characters up, served by trigram indexes so it stays fast with
-- 10 lakh people. Names that start with the words typed come first.
--
-- The function runs as its owner (security definer) and applies the same visibility as each table's read rules
-- itself: Postgres cannot use a trigram index for LIKE under a read rule (LIKE is not "leakproof"), so as the person
-- searching it would read every profile. What it shows matches those rules, and the database tests check it:
--   profiles  not deleted or suspended
--   posts     not hidden, by an account that is not deleted or suspended (hashtags follow their posts)
--   questions not hidden, by an account that is not deleted or suspended
--   companies, communities and trending hashtags: everyone signed in sees them all
-- Only public columns come back.

create extension if not exists pg_trgm with schema extensions;

create index profiles_name_search_idx on public.profiles using gin (lower(full_name) extensions.gin_trgm_ops)
  where deleted_at is null and suspended_at is null;
create index companies_name_search_idx on public.companies using gin (lower(name) extensions.gin_trgm_ops);
create index community_groups_name_search_idx on public.community_groups using gin (lower(name) extensions.gin_trgm_ops);
create index questions_title_search_idx on public.questions using gin (lower(title) extensions.gin_trgm_ops)
  where hidden_at is null;
create index posts_body_search_idx on public.posts using gin (lower(body) extensions.gin_trgm_ops)
  where hidden_at is null and body is not null;

-- Whether an account is shown to others: the profiles read rule.
create function private.is_active_account(person uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.profiles p where p.id = person and p.deleted_at is null and p.suspended_at is null);
$$;

revoke execute on function private.is_active_account (uuid) from public;

-- kind is person, company, community, hashtag, question or post. detail is a person's headline (or company), a
-- question's topic; city is a city code; amount is followers, members, answers or likes, for the app to word.
create function public.search_everything(query text)
returns table (kind text, id text, title text, detail text, city text, amount integer, photo_path text)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  needle text := lower(btrim(query));
  typed_tag text := ltrim(lower(btrim(query)), '#');
  pattern text;
  starts text;
  tag_pattern text;
begin
  if (select auth.uid()) is null then
    raise exception 'not_signed_in' using errcode = '42501';
  end if;
  if needle is null or char_length(needle) < 3 or char_length(needle) > 60 or char_length(typed_tag) < 1 then
    return;
  end if;
  -- What was typed is matched as plain text: %, _ and \ are not wildcards.
  pattern := '%' || replace(replace(replace(needle, '\', '\\'), '%', '\%'), '_', '\_') || '%';
  starts := substr(pattern, 2);
  tag_pattern := '%' || replace(replace(replace(typed_tag, '\', '\\'), '%', '\%'), '_', '\_') || '%';

  return query
    (select 'person', p.id::text, p.full_name, coalesce(p.headline, p.company_name), p.city, null::integer, p.avatar_path
     from public.profiles p
     where lower(p.full_name) like pattern and p.deleted_at is null and p.suspended_at is null
     order by lower(p.full_name) like starts desc, p.full_name, p.id
     limit 5)
    union all
    (select 'company', c.id::text, c.name, null, c.city, c.follower_count, c.logo_path
     from public.companies c
     where lower(c.name) like pattern
     order by lower(c.name) like starts desc, c.follower_count desc, c.id
     limit 5)
    union all
    (select 'community', g.id::text, g.name, null, g.city, g.member_count, null
     from public.community_groups g
     where lower(g.name) like pattern
     order by lower(g.name) like starts desc, g.member_count desc, g.id
     limit 5)
    union all
    -- The tag exactly as typed, if a post others can see uses it, then trending tags that contain it.
    (select distinct on (t.tag) 'hashtag', t.tag, t.tag, null::text, null::text, null::integer, null::text
     from (
       (select h.tag
        from public.post_hashtags h
        join public.posts hp on hp.id = h.post_id
        where h.tag = typed_tag and hp.hidden_at is null and private.is_active_account(hp.author_id)
        limit 1)
       union all
       select tr.tag from public.trending_hashtags tr where tr.tag like tag_pattern
     ) as t
     order by t.tag
     limit 5)
    union all
    (select 'question', q.id::text, q.title, q.topic, null, q.answer_count, null
     from public.questions q
     where lower(q.title) like pattern and q.hidden_at is null and private.is_active_account(q.author_id)
     order by q.upvote_count desc, q.created_at desc, q.id
     limit 5)
    union all
    (select 'post', po.id::text, po.body, null, po.city, po.like_count, null
     from public.posts po
     where lower(po.body) like pattern and po.hidden_at is null and po.body is not null and private.is_active_account(po.author_id)
     order by po.created_at desc, po.id
     limit 5);
end;
$$;

revoke execute on function public.search_everything (text) from public, anon;
grant execute on function public.search_everything (text) to authenticated;
