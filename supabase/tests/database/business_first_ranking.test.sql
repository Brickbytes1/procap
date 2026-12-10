-- Business-first Home feed: listings and verified associates rise, posts already seen or skipped sink, no author
-- fills a page, localities a person keeps looking at rise after the hourly refresh, nothing is learned without the
-- personalised-feed consent, and nobody reads the learned signals directly.
begin;
create extension if not exists pgtap with schema extensions;
select plan(11);

insert into auth.users (id, phone, aud, role)
select ('f0000000-0000-0000-0000-0000000000' || lpad(n::text, 2, '0'))::uuid, '9460000000' || lpad(n::text, 2, '0'),
       'authenticated', 'authenticated'
from generate_series(1, 14) n;
insert into public.profiles (id, full_name, city, confirmed_adult)
select ('f0000000-0000-0000-0000-0000000000' || lpad(n::text, 2, '0'))::uuid, 'Person ' || n, 'jaipur', true
from generate_series(1, 14) n;
update public.profiles set full_name = 'Asha (reader)' where id = 'f0000000-0000-0000-0000-000000000001';
update public.profiles set verified = true where id = 'f0000000-0000-0000-0000-000000000003';
insert into public.consents (user_id, kind, granted, notice_version) values
  ('f0000000-0000-0000-0000-000000000001', 'personalised_feed', true, '2026-11-14');

insert into public.posts (id, author_id, body, listing_kind, locality, created_at) values
  -- A listing, a verified associate's post and a plain post, all from strangers in my city, all an hour old.
  ('f1000000-0000-0000-0000-000000000001', 'f0000000-0000-0000-0000-000000000002', 'Plain', null, null, now() - interval '1 hour'),
  ('f1000000-0000-0000-0000-000000000002', 'f0000000-0000-0000-0000-000000000005', 'Listing', 'listing', 'Malviya Nagar', now() - interval '1 hour'),
  ('f1000000-0000-0000-0000-000000000003', 'f0000000-0000-0000-0000-000000000003', 'Verified plain', null, null, now() - interval '1 hour'),
  -- Seen, skipped and unseen.
  ('f1000000-0000-0000-0000-000000000004', 'f0000000-0000-0000-0000-000000000006', 'Viewed', null, null, now() - interval '2 hours'),
  ('f1000000-0000-0000-0000-000000000005', 'f0000000-0000-0000-0000-000000000007', 'Skipped', null, null, now() - interval '2 hours'),
  ('f1000000-0000-0000-0000-000000000006', 'f0000000-0000-0000-0000-000000000008', 'Unseen', null, null, now() - interval '2 hours'),
  -- One busy author's four posts, and another author's post as old as the third.
  ('f1000000-0000-0000-0000-000000000007', 'f0000000-0000-0000-0000-000000000004', 'Busy 1', null, null, now() - interval '3 hours'),
  ('f1000000-0000-0000-0000-000000000008', 'f0000000-0000-0000-0000-000000000004', 'Busy 2', null, null, now() - interval '3 hours 1 minute'),
  ('f1000000-0000-0000-0000-000000000009', 'f0000000-0000-0000-0000-000000000004', 'Busy 3', null, null, now() - interval '3 hours 2 minutes'),
  ('f1000000-0000-0000-0000-000000000010', 'f0000000-0000-0000-0000-000000000004', 'Busy 4', null, null, now() - interval '3 hours 3 minutes'),
  ('f1000000-0000-0000-0000-000000000011', 'f0000000-0000-0000-0000-000000000009', 'Other', null, null, now() - interval '3 hours 2 minutes'),
  -- An old Vaishali Nagar listing I liked, then two new listings: one in Vaishali Nagar, one elsewhere.
  ('f1000000-0000-0000-0000-000000000012', 'f0000000-0000-0000-0000-000000000010', 'Liked listing', 'listing', 'Vaishali Nagar', now() - interval '2 days'),
  ('f1000000-0000-0000-0000-000000000013', 'f0000000-0000-0000-0000-000000000011', 'Vaishali listing', 'listing', 'Vaishali Nagar', now() - interval '4 hours'),
  ('f1000000-0000-0000-0000-000000000014', 'f0000000-0000-0000-0000-000000000012', 'Mansarovar listing', 'listing', 'Mansarovar', now() - interval '4 hours');

insert into public.events (user_id, name, subject_type, subject_id, occurred_at) values
  ('f0000000-0000-0000-0000-000000000001', 'view', 'post', 'f1000000-0000-0000-0000-000000000004', now() - interval '10 minutes'),
  ('f0000000-0000-0000-0000-000000000001', 'skip', 'post', 'f1000000-0000-0000-0000-000000000005', now() - interval '10 minutes'),
  ('f0000000-0000-0000-0000-000000000001', 'view', 'post', 'f1000000-0000-0000-0000-000000000012', now() - interval '1 day'),
  -- Person 13 has no personalised-feed consent.
  ('f0000000-0000-0000-0000-000000000013', 'view', 'post', 'f1000000-0000-0000-0000-000000000013', now() - interval '1 hour');
insert into public.post_likes (post_id, user_id) values
  ('f1000000-0000-0000-0000-000000000012', 'f0000000-0000-0000-0000-000000000001');

select private.refresh_feed_signals();

select is((select score from public.feed_interests where user_id = 'f0000000-0000-0000-0000-000000000001'
  and kind = 'locality' and subject = 'vaishali nagar'), 4::real,
  'the hourly refresh learns a locality from a view (+1) and a like (+3)');
select is((select count(*)::integer from public.feed_interests where user_id = 'f0000000-0000-0000-0000-000000000013'), 0,
  'nothing is learned about someone without the personalised-feed consent');
select is((select views from public.view_counts where subject_type = 'post' and subject_id = 'f1000000-0000-0000-0000-000000000013'), 1,
  'views are counted per post');

set local role authenticated;
set local request.jwt.claims = '{"sub": "f0000000-0000-0000-0000-000000000001", "role": "authenticated"}';

select throws_ok($$select * from public.feed_interests$$, '42501', null, 'nobody reads the learned interests directly');
select throws_ok($$select * from public.view_counts$$, '42501', null, 'nobody reads the view counts directly');

-- Every page, in order, following the cursor.
create temporary table ranked (position integer, post_id uuid, body text) on commit drop;
do $$
declare
  as_at timestamptz := now();
  last_score numeric;
  last_id uuid;
  got integer;
begin
  loop
    insert into ranked
      select (select count(*) from ranked) + f.n, f.post_id, p.body
      from public.ranked_feed(as_at, last_score, last_id) with ordinality f(post_id, score, scored_as_of, n)
      join public.posts p on p.id = f.post_id;
    get diagnostics got = row_count;
    exit when got < 10;
    select f.score, f.post_id into last_score, last_id
    from public.ranked_feed(as_at, last_score, last_id) f order by f.score asc, f.post_id asc limit 1;
  end loop;
end;
$$;

create function pg_temp.place(wanted text) returns integer language sql as $$ select position from ranked where body = wanted $$;

select is((select count(*)::integer from ranked), 14, 'every page together brings each post exactly once');
select ok(pg_temp.place('Listing') < pg_temp.place('Verified plain') and pg_temp.place('Verified plain') < pg_temp.place('Plain'),
  'business first: a listing, then a verified associate''s post, then a plain post of the same age');
select ok(pg_temp.place('Unseen') < pg_temp.place('Viewed') and pg_temp.place('Viewed') < pg_temp.place('Skipped'),
  'a post I already saw sinks, and one I scrolled past sinks further');
select ok(pg_temp.place('Other') < pg_temp.place('Busy 3') and pg_temp.place('Other') < pg_temp.place('Busy 4'),
  'no author fills the feed: an author''s third post comes after another author''s post of the same age');
select ok(pg_temp.place('Vaishali listing') < pg_temp.place('Mansarovar listing'),
  'a listing in a locality I keep looking at ranks above one of the same age elsewhere');

reset role;
insert into public.consents (user_id, kind, granted, notice_version) values
  ('f0000000-0000-0000-0000-000000000001', 'personalised_feed', false, '2026-11-14');
set local role authenticated;
select results_eq(
  $$select p.body from public.ranked_feed(now()) f join public.posts p on p.id = f.post_id
    order by f.score desc, f.post_id desc limit 3$$,
  $$values ('Verified plain'), ('Listing'), ('Plain')$$,
  'with personalisation off, the feed is plain newest first with no boosts (same-age ties by id)'
);

select * from finish();
rollback;
