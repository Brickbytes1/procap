-- Nearby postings: a post can be a listing, a site visit or a rental, with a price, a locality and a place on the map.
-- The Feed's Map pill shows those within 1, 3 or 5 km of the reader.
--
-- Privacy: the place is stored with 3 decimals (numeric(6, 3) rounds it, about 110 m), so a post never pins a home
-- exactly.

alter table public.posts
  add column listing_kind text check (listing_kind in ('listing', 'visit', 'rental')),
  add column price_paise bigint check (price_paise between 1 and 10000000000000),
  add column locality text check (char_length(locality) between 1 and 80 and locality ~ '[^[:space:]]'),
  add column lat numeric(6, 3) check (lat between -90 and 90),
  add column lng numeric(6, 3) check (lng between -180 and 180),
  -- A place is both coordinates or neither; a price or a place only on a listing-type post.
  add constraint posts_place_complete check ((lat is null) = (lng is null)),
  add constraint posts_listing_fields check (listing_kind is not null or (price_paise is null and lat is null));

grant insert (listing_kind, price_paise, locality, lat, lng) on public.posts to authenticated;

-- The map's box search.
create index posts_place_idx on public.posts (lat, lng) where lat is not null and hidden_at is null;

-- Listing-type posts within radius_km (1 to 5) of a point, nearest first, 20 at a time by a (distance, id) cursor.
-- kind narrows to one listing kind; null means all. Visibility follows the posts rule (security invoker).
create function public.nearby_posts(
  from_lat double precision,
  from_lng double precision,
  radius_km double precision default 3,
  kind text default null,
  after_distance_m double precision default null,
  after_id uuid default null
)
returns table (post_id uuid, distance_m double precision)
language sql
stable
security invoker
set search_path = ''
as $$
  with box as (
    select least(greatest(radius_km, 1), 5) as r,
      least(greatest(radius_km, 1), 5) / 111.0 as dlat,
      least(greatest(radius_km, 1), 5) / (111.32 * greatest(cos(radians(from_lat)), 0.01)) as dlng
  ),
  near as (
    select p.id,
      -- Haversine distance in metres.
      2 * 6371000 * asin(sqrt(
        power(sin(radians(p.lat::double precision - from_lat) / 2), 2)
        + cos(radians(from_lat)) * cos(radians(p.lat::double precision))
          * power(sin(radians(p.lng::double precision - from_lng) / 2), 2)
      )) as distance_m
    from public.posts p, box
    where p.lat is not null and p.hidden_at is null
      and p.lat between from_lat - box.dlat and from_lat + box.dlat
      and p.lng between from_lng - box.dlng and from_lng + box.dlng
      and (kind is null or p.listing_kind = kind)
  )
  select near.id, near.distance_m from near, box
  where near.distance_m <= box.r * 1000
    and (after_distance_m is null or (near.distance_m, near.id) > (after_distance_m, after_id))
  order by near.distance_m, near.id
  limit 20;
$$;
revoke execute on function public.nearby_posts (double precision, double precision, double precision, text, double precision, uuid)
  from public, anon;
grant execute on function public.nearby_posts (double precision, double precision, double precision, text, double precision, uuid)
  to authenticated;
