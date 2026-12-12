-- backward_compatible: true
-- Security findings of the December 2026 review (docs/STATUS.md, «Ревизия»):
--   S-1  trip media: the file must really be in storage, in the folder of its kind, of a plausible size and type.
--        Old app builds upload the file before registering it (sync_service: file before status), so they pass.
--   S-7  GPS: points from a mock-location app or with impossible jumps mark the trip as suspect for the dispatcher.
--        The new point field "mck" is optional, old builds simply don't send it.
--   S-8  trip media uploads only while the trip status allows them, and at most N files per trip;
--        orphan files (uploaded, never registered) are listed for the nightly cleanup (infra/scripts/purge_orphans.mjs).
--   S-11 new functions in schema public are not executable by anon/PUBLIC by default; app.bootstrap_admin
--        is not callable by API roles at all.

insert into public.settings (key, value) values
  ('media_min_video_bytes', '20000'),
  ('media_min_photo_bytes', '2000'),
  ('trip_media_files_max', '40'),
  ('gps_max_speed_kmh', '200')
on conflict (key) do nothing;

-- =============================================================================
-- S-1. Trip media must exist in storage
-- =============================================================================
create or replace function public.driver_add_media(
  p_trip uuid, p_kind public.media_kind, p_path text, p_recorded_at timestamptz,
  p_lat double precision default null, p_lon double precision default null,
  p_duration numeric default null, p_size bigint default null
) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  v_t public.trips;
  v_id uuid;
  v_kind text := p_kind::text;
  v_obj storage.objects;
  v_size bigint;
  v_mime text;
  v_min numeric;
begin
  perform app.require_role('driver');
  select * into v_t from public.trips where id = p_trip and driver_id = auth.uid();
  if v_t.id is null then perform app.fail('NOT_FOUND'); end if;
  if v_kind not in ('loading_video', 'unloading_video', 'loading_waybill', 'unloading_waybill') then
    perform app.fail('VALIDATION', 'kind');
  end if;
  -- {trip}/{loading|unloading}/{file}: the folder matches the kind, no deeper paths
  if split_part(p_path, '/', 1) <> p_trip::text
     or split_part(p_path, '/', 2) <> split_part(v_kind, '_', 1)
     or split_part(p_path, '/', 3) = '' or split_part(p_path, '/', 4) <> '' then
    perform app.fail('INVALID_PATH');
  end if;
  if v_kind like '%video' and p_duration is not null and p_duration > 16 then perform app.fail('VIDEO_TOO_LONG'); end if;
  if v_kind like 'loading%' and v_t.status not in ('at_loading', 'in_transit', 'arrived', 'unloaded') then
    perform app.fail('INVALID_STATE', v_t.status::text);
  end if;
  if v_kind like 'unloading%' and v_t.status not in ('arrived', 'unloaded') then
    perform app.fail('INVALID_STATE', v_t.status::text);
  end if;

  select m.id into v_id from public.trip_media m where m.storage_path = p_path;
  if v_id is not null then
    return v_id;   -- offline retry
  end if;

  -- The file itself: uploaded, of the right type and not empty.
  select * into v_obj from storage.objects o where o.bucket_id = 'trip-media' and o.name = p_path;
  if v_obj.id is null then perform app.fail('FILE_NOT_UPLOADED'); end if;
  v_size := nullif(v_obj.metadata ->> 'size', '')::bigint;
  v_mime := coalesce(v_obj.metadata ->> 'mimetype', '');
  if (v_kind like '%video' and v_mime not like 'video/%') or (v_kind like '%waybill' and v_mime not like 'image/%') then
    perform app.fail('INVALID_FILE_TYPE');
  end if;
  v_min := case when v_kind like '%video' then app.setting_num('media_min_video_bytes', 20000)
                else app.setting_num('media_min_photo_bytes', 2000) end;
  if coalesce(v_size, 0) < v_min then perform app.fail('FILE_TOO_SMALL'); end if;

  if v_kind like '%waybill' and (select count(*) from public.trip_media m where m.trip_id = p_trip and m.kind = p_kind)
                                >= app.setting_num('waybill_photos_max', 4) then
    perform app.fail('TOO_MANY_PHOTOS');
  end if;

  insert into public.trip_media (trip_id, kind, storage_path, recorded_at, lat, lon, duration_s, size_bytes, uploaded_by)
  values (p_trip, p_kind, p_path, least(coalesce(p_recorded_at, now()), now()), p_lat, p_lon,
          case when v_kind like '%video' then p_duration end, v_size, auth.uid())
  on conflict (storage_path) do nothing
  returning id into v_id;

  if v_id is null then
    select m.id into v_id from public.trip_media m where m.storage_path = p_path;
  end if;
  return v_id;
end $$;

-- =============================================================================
-- S-8. Uploads only in the status window, and a cap per trip
-- =============================================================================
create or replace function app.can_upload_trip_media(p_name text) returns boolean
language plpgsql stable security definer set search_path = '' as $$
declare
  v_trip uuid := app.try_uuid(app.path_part(p_name, 1));
  v_folder text := app.path_part(p_name, 2);
  v_t public.trips;
begin
  if v_trip is null then return false; end if;
  select * into v_t from public.trips t where t.id = v_trip;
  if v_t.id is null then return false; end if;
  -- {trip}/{folder}/{file} only
  if split_part(p_name, '/', 3) = '' or split_part(p_name, '/', 4) <> '' then return false; end if;
  if (select count(*) from storage.objects o
      where o.bucket_id = 'trip-media' and o.name like v_trip::text || '/%') >= app.setting_num('trip_media_files_max', 40) then
    return false;
  end if;
  return case v_folder
    -- a queued video may arrive after the status moved on (offline), so the window runs to the end of the road
    when 'loading' then v_t.driver_id = auth.uid()
                        and v_t.status in ('to_loading', 'at_loading', 'in_transit', 'arrived', 'unloaded')
    when 'unloading' then v_t.driver_id = auth.uid() and v_t.status in ('in_transit', 'arrived', 'unloaded')
    when 'dispute' then v_t.status in ('unloaded', 'disputed')
                        and exists (select 1 from public.orders o
                                    where o.id = v_t.order_id and o.client_id = app.current_client_id())
    else false end;
end $$;
grant execute on function app.can_upload_trip_media(text) to authenticated;

-- Files uploaded to trip-media but never registered (an app that crashed, or someone filling the disk).
-- Called nightly by infra/scripts/purge_orphans.mjs with the service key, which removes them through the Storage API.
create or replace function public.service_orphan_trip_media(p_older_hours int default 48, p_limit int default 500)
returns setof text
language sql stable security definer set search_path = '' as $$
  select o.name from storage.objects o
  where o.bucket_id = 'trip-media'
    and o.created_at < now() - make_interval(hours => greatest(p_older_hours, 1))
    and not exists (select 1 from public.trip_media m where m.storage_path = o.name)
  order by o.created_at
  limit least(greatest(p_limit, 1), 1000)
$$;
revoke execute on function public.service_orphan_trip_media(int, int) from public, anon, authenticated;
grant execute on function public.service_orphan_trip_media(int, int) to service_role;

-- =============================================================================
-- S-7. Suspicious GPS
-- =============================================================================
alter table public.location_points add column mocked boolean;
alter table public.trips add column gps_suspect_at timestamptz, add column gps_suspect_reason text;

-- Great-circle distance in km.
create or replace function app.km_between(lat1 double precision, lon1 double precision,
                                          lat2 double precision, lon2 double precision) returns double precision
language sql immutable set search_path = '' as $$
  select 6371 * 2 * asin(sqrt(least(1,
    power(sin(radians(lat2 - lat1) / 2), 2)
    + cos(radians(lat1)) * cos(radians(lat2)) * power(sin(radians(lon2 - lon1) / 2), 2))))
$$;

create or replace function public.ingest_locations(p_trip uuid, p_points jsonb) returns int
language plpgsql security definer set search_path = '' as $$
declare
  v_t public.trips;
  v_count int;
  v_reason text;
  v_max numeric := app.setting_num('gps_max_speed_kmh', 200);
begin
  perform app.require_role('driver');
  select * into v_t from public.trips where id = p_trip and driver_id = auth.uid();
  if v_t.id is null then perform app.fail('NOT_FOUND'); end if;
  if v_t.status in ('formed', 'cancelled') then perform app.fail('TRACKING_INACTIVE'); end if;
  if jsonb_typeof(p_points) <> 'array' or jsonb_array_length(p_points) > 5000 then
    perform app.fail('VALIDATION', 'points');
  end if;

  with pts as (
    select x.t, x.lat, x.lon, x.acc, x.spd, x.hdg, x.bat, x.mck
    from jsonb_to_recordset(p_points) as x(t timestamptz, lat double precision, lon double precision,
                                           acc real, spd real, hdg real, bat smallint, mck boolean)
  ), ins as (
    insert into public.location_points (trip_id, recorded_at, lat, lon, accuracy, speed, heading, battery, mocked)
    select p_trip, least(pts.t, now()), pts.lat, pts.lon, pts.acc, pts.spd, pts.hdg, pts.bat, pts.mck
    from pts
    where pts.t is not null and pts.lat between -90 and 90 and pts.lon between -180 and 180
      and (v_t.unloaded_at is null or pts.t <= v_t.unloaded_at + interval '5 minutes')
    on conflict (trip_id, recorded_at) do nothing
    returning 1
  )
  select count(*) into v_count from ins;

  -- A mock-location app, or a jump faster than a truck can go, between neighbouring points of this trip.
  if v_t.gps_suspect_at is null and v_count > 0 then
    if exists (select 1 from public.location_points lp
               where lp.trip_id = p_trip and lp.received_at = now() and lp.mocked) then
      v_reason := 'mocked';
    else
      select 'speed ' || round(max(s.kmh)) || ' km/h' into v_reason
      from (
        select app.km_between(l.prev_lat, l.prev_lon, l.lat, l.lon)
               / greatest(extract(epoch from l.recorded_at - l.prev_at) / 3600, 1.0 / 60) as kmh
        from (
          select lp.recorded_at, lp.received_at, lp.lat, lp.lon,
                 lag(lp.lat) over w as prev_lat, lag(lp.lon) over w as prev_lon, lag(lp.recorded_at) over w as prev_at
          from public.location_points lp
          where lp.trip_id = p_trip
            -- coarse network fixes (accuracy in km) jump around: they say nothing about speed
            and coalesce(lp.accuracy, 0) <= 500
            -- only this batch and the day before it, not the whole trip's track
            and lp.recorded_at >= (select min(n.recorded_at) - interval '1 day' from public.location_points n
                                    where n.trip_id = p_trip and n.received_at = now())
          window w as (order by lp.recorded_at)
        ) l
        where l.prev_at is not null
          and l.received_at = now()
          -- short hops are GPS noise, not driving
          and app.km_between(l.prev_lat, l.prev_lon, l.lat, l.lon) > 5
      ) s
      having max(s.kmh) > v_max;
    end if;
    if v_reason is not null then
      update public.trips set gps_suspect_at = now(), gps_suspect_reason = v_reason where id = p_trip;
      perform app.notify_staff('gps_suspect', jsonb_build_object(
        'trip_id', p_trip, 'order_id', v_t.order_id, 'order_number', app.order_number(v_t.order_id),
        'plate', app.trip_plate(p_trip)));
      perform app.audit('trip', p_trip::text, 'gps_suspect', jsonb_build_object('reason', v_reason));
    end if;
  end if;

  update public.trips tr
     set last_lat = lp.lat, last_lon = lp.lon, last_point_at = lp.recorded_at, last_battery = lp.battery
    from (select l.lat, l.lon, l.recorded_at, l.battery from public.location_points l
          where l.trip_id = p_trip order by l.recorded_at desc limit 1) lp
   where tr.id = p_trip and (tr.last_point_at is null or lp.recorded_at > tr.last_point_at);

  return v_count;
end $$;

-- The dispatcher has looked at the trip and clears the mark.
create or replace function public.staff_clear_gps_suspect(p_trip uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare v_t public.trips;
begin
  perform app.require_role('dispatcher', 'admin');
  select * into v_t from public.trips where id = p_trip for update;
  if v_t.id is null then perform app.fail('NOT_FOUND'); end if;
  update public.trips set gps_suspect_at = null, gps_suspect_reason = null where id = p_trip;
  perform app.audit('trip', p_trip::text, 'gps_suspect_clear', jsonb_build_object('reason', v_t.gps_suspect_reason));
end $$;

-- Staff see the mark; drivers and clients don't (a driver must not learn which check fired).
-- The columns are not granted on trips, so the view reads them through these owner-rights helpers.
create or replace function app.trip_gps_suspect_at(p_trip uuid) returns timestamptz
language sql stable security definer set search_path = '' as $$
  select t.gps_suspect_at from public.trips t where t.id = p_trip and app.is_staff()
$$;
create or replace function app.trip_gps_suspect_reason(p_trip uuid) returns text
language sql stable security definer set search_path = '' as $$
  select t.gps_suspect_reason from public.trips t where t.id = p_trip and app.is_staff()
$$;
revoke execute on function app.trip_gps_suspect_at(uuid), app.trip_gps_suspect_reason(uuid) from public;
grant execute on function app.trip_gps_suspect_at(uuid), app.trip_gps_suspect_reason(uuid) to authenticated;

create or replace view public.v_trips with (security_invoker = true) as
select t.id, t.order_id, t.booking_id, t.driver_id, t.truck_id, trim_scale(t.capacity) as capacity, t.status,
       t.client_decision, t.client_comment, t.decided_at, t.decided_by, t.dispute_resolution, t.closed_at, t.closed_by,
       t.cancel_reason, t.loaded_at, t.unloaded_at, t.last_lat, t.last_lon, t.last_point_at, t.last_battery,
       t.created_at, t.updated_at,
       trim_scale(t.planned_qty) as planned_qty, trim_scale(t.loaded_qty) as loaded_qty, t.seal_no, t.waybill_required,
       o.number as order_number, o.client_id, o.loading_at, o.currency,
       o.origin_id, o.destination_id, o.transit_countries,
       o.cargo_kind, o.unit, o.cargo_name, o.dangerous, o.temp_min, o.temp_max,
       lo.name as origin_name, ld.name as destination_name,
       app.trip_driver_name(t.id) as driver_name, app.trip_driver_phone(t.id) as driver_phone,
       tr.tractor_plate, tr.trailer_plate, tr.model as truck_model,
       tr.body_type_id, bt.code as body_code, bt.name as body_name,
       (select count(*) from public.cars c where c.trip_id = t.id)::int as cars_count,
       case when app.is_staff() or t.driver_id = auth.uid() then app.trip_rate(t.id) end as rate,
       app.queue_no(t.booking_id) as queue_no,
       app.trip_gps_suspect_at(t.id) as gps_suspect_at,
       app.trip_gps_suspect_reason(t.id) as gps_suspect_reason
from public.trips t
join public.orders o on o.id = t.order_id
join public.locations lo on lo.id = o.origin_id
join public.locations ld on ld.id = o.destination_id
left join public.trucks tr on tr.id = t.truck_id
left join public.body_types bt on bt.id = tr.body_type_id;

revoke execute on function public.driver_add_media(uuid, public.media_kind, text, timestamptz, double precision,
  double precision, numeric, bigint), public.ingest_locations(uuid, jsonb), public.staff_clear_gps_suspect(uuid)
  from public, anon;
grant execute on function public.driver_add_media(uuid, public.media_kind, text, timestamptz, double precision,
  double precision, numeric, bigint), public.ingest_locations(uuid, jsonb), public.staff_clear_gps_suspect(uuid)
  to authenticated, service_role;
grant execute on function app.km_between(double precision, double precision, double precision, double precision)
  to authenticated, service_role;

-- =============================================================================
-- S-11. Default privileges: nothing new in public is callable by anon / PUBLIC
-- =============================================================================
-- Until now every migration revoked anon by hand; one forgotten revoke opened an RPC to the internet.
-- Supabase's own default grants anon EXECUTE on every new function in public: take that away.
-- Postgres still gives EXECUTE to PUBLIC (a global default that also covers temp and test functions), so each
-- migration keeps revoking PUBLIC by hand; the test 10_review_security fails CI if any public function is left
-- callable by anon.
alter default privileges for role postgres in schema public revoke execute on functions from anon;

-- Whatever was left callable by anon in public (none expected; the test 10_review_security checks it).
do $$
declare r record;
begin
  for r in select p.oid::regprocedure as f from pg_proc p join pg_namespace n on n.oid = p.pronamespace
           where n.nspname = 'public' and has_function_privilege('anon', p.oid, 'execute')
  loop
    if has_function_privilege('authenticated', r.f::oid, 'execute') then
      execute format('grant execute on function %s to authenticated, service_role', r.f);
    end if;
    execute format('revoke execute on function %s from public, anon', r.f);
  end loop;
end $$;

-- The first admin is made from the server console only (infra/README.md), never through the API.
revoke execute on function app.bootstrap_admin(text, text) from public, anon, authenticated;
