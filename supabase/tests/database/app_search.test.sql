-- Search everything: finds people, companies, communities, hashtags, questions and posts by what they contain; never
-- shows deleted or suspended accounts, hidden posts or hidden questions; treats % and _ as plain text; needs 3
-- characters; and only signed-in people can search.
begin;
create extension if not exists pgtap with schema extensions;
select plan(12);

insert into auth.users (id, phone, aud, role)
select ('e2000000-0000-0000-0000-00000000000' || n)::uuid, '94500000000' || n, 'authenticated', 'authenticated'
from generate_series(1, 4) as n;
insert into public.profiles (id, full_name, city, confirmed_adult, headline) values
  ('e2000000-0000-0000-0000-000000000001', 'Zorawar Searcher', 'jaipur', true, null),
  ('e2000000-0000-0000-0000-000000000002', 'Qamar Zorawarpur', 'kota', true, 'Plots in Kota'),
  ('e2000000-0000-0000-0000-000000000003', 'Zorawar Suspended', 'jaipur', true, null),
  ('e2000000-0000-0000-0000-000000000004', 'Zorawar Deleted', 'jaipur', true, null);
update public.profiles set suspended_at = now() where id = 'e2000000-0000-0000-0000-000000000003';
update public.profiles set deleted_at = now() where id = 'e2000000-0000-0000-0000-000000000004';

insert into public.companies (id, name, city) values ('e2100000-0000-0000-0000-000000000001', 'Zorawar Estates', 'jaipur');
insert into public.community_groups (id, name, city, created_by) values
  ('e2200000-0000-0000-0000-000000000001', 'Zorawar Plot Club', 'jaipur', null);
insert into public.posts (id, author_id, body) values
  ('e2300000-0000-0000-0000-000000000001', 'e2000000-0000-0000-0000-000000000002', 'Zorawar Nagar plots, call me #zorawarnagar'),
  ('e2300000-0000-0000-0000-000000000002', 'e2000000-0000-0000-0000-000000000002', 'Zorawar hidden post'),
  ('e2300000-0000-0000-0000-000000000003', 'e2000000-0000-0000-0000-000000000003', 'Zorawar post by a suspended account'),
  ('e2300000-0000-0000-0000-000000000004', 'e2000000-0000-0000-0000-000000000002', 'Discount of 100% off_price today');
update public.posts set hidden_at = now(), hidden_reason = 'removed' where id = 'e2300000-0000-0000-0000-000000000002';
insert into public.questions (id, author_id, topic, title) values
  ('e2400000-0000-0000-0000-000000000001', 'e2000000-0000-0000-0000-000000000002', 'land', 'Zorawar Nagar land: is JDA approval needed?'),
  ('e2400000-0000-0000-0000-000000000002', 'e2000000-0000-0000-0000-000000000002', 'land', 'Zorawar hidden question here');
update public.questions set hidden_at = now() where id = 'e2400000-0000-0000-0000-000000000002';

set local role authenticated;
set local request.jwt.claims = '{"sub": "e2000000-0000-0000-0000-000000000001", "role": "authenticated"}';

select is(
  (select array_agg(title order by title) from public.search_everything('zorawar') where kind = 'person'),
  array['Qamar Zorawarpur', 'Zorawar Searcher'],
  'people are found by any part of their name, but not deleted or suspended accounts');
select is((select title from public.search_everything('ZORAWAR') where kind = 'person' limit 1), 'Zorawar Searcher',
  'case does not matter, and names that start with the words come first');
select is((select detail from public.search_everything('qamar') where kind = 'person'), 'Plots in Kota', 'a person comes with their headline');
select is((select title from public.search_everything('zorawar est') where kind = 'company'), 'Zorawar Estates', 'companies');
select is((select title from public.search_everything('plot club') where kind = 'community'), 'Zorawar Plot Club', 'communities');
select is((select title from public.search_everything('#zorawarnagar') where kind = 'hashtag'), 'zorawarnagar', 'a hashtag someone uses');
select is((select array_agg(title) from public.search_everything('zorawar') where kind = 'question'),
  array['Zorawar Nagar land: is JDA approval needed?'], 'questions, but not hidden ones');
select is((select array_agg(title) from public.search_everything('zorawar') where kind = 'post'),
  array['Zorawar Nagar plots, call me #zorawarnagar'], 'posts, but not hidden ones or those by suspended accounts');
select is((select count(*)::integer from public.search_everything('0%')), 0, '% is plain text, not "anything"');
select is((select count(*)::integer from public.search_everything('n_g')), 0, '_ is plain text, not "any character" (it would match Nagar)');
select is((select count(*)::integer from public.search_everything('zo')), 0, 'fewer than 3 characters finds nothing');

reset role;
set local role anon;
select throws_ok($$select * from public.search_everything('zorawar')$$, '42501', null, 'only signed-in people can search');

select * from finish();
rollback;
