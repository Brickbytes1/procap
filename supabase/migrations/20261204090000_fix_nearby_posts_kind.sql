-- Fix: in nearby_posts() the parameter `kind` was read as the posts table's own `kind` column (in SQL functions a
-- column wins over a parameter of the same name), so the search never found anything. The parameter is now named
-- with the function in front. Otherwise unchanged.
create or replace function public.nearby_posts(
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
      and (nearby_posts.kind is null or p.listing_kind = nearby_posts.kind)
  )
  select near.id, near.distance_m from near, box
  where near.distance_m <= box.r * 1000
    and (after_distance_m is null or (near.distance_m, near.id) > (after_distance_m, after_id))
  order by near.distance_m, near.id
  limit 20;
$$;
