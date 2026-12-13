-- pgTAP helpers for local tests only (installed by scripts/test-db.sh, never in production).
create extension if not exists pgtap with schema extensions;
create schema if not exists tests;

-- A driver account as Edge Function driver-account creates it (12.2026: drivers no longer sign up by SMS):
-- a one-time token in driver_invites, then the auth user <phone>@drivers.kvin.invalid carrying that token.
create or replace function tests.new_user(p_phone text) returns uuid
language plpgsql security definer set search_path = '' as $$
declare v uuid := gen_random_uuid();
begin
  insert into public.driver_invites (phone, full_name, token_hash)
  values (p_phone, null, encode(extensions.digest('test-token-' || p_phone, 'sha256'), 'hex'));
  insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at, created_at, updated_at,
                          raw_app_meta_data, raw_user_meta_data)
  values (v, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
          p_phone || '@' || app.driver_login_domain(), now(), now(), now(),
          '{}', jsonb_build_object('kvin_invite', 'test-token-' || p_phone));
  return v;
end $$;

-- The old way: self sign-up by phone (SMS). Must be refused since 12.2026.
create or replace function tests.new_phone_user(p_phone text) returns uuid
language plpgsql security definer set search_path = '' as $$
declare v uuid := gen_random_uuid();
begin
  insert into auth.users (id, instance_id, aud, role, phone, phone_confirmed_at, created_at, updated_at,
                          raw_app_meta_data, raw_user_meta_data)
  values (v, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', p_phone, now(), now(), now(),
          '{}', '{}');
  return v;
end $$;

-- Switch the current transaction to an authenticated user (role + JWT claims).
create or replace function tests.as_user(p_uid uuid) returns void
language plpgsql as $$
begin
  perform set_config('request.jwt.claims', json_build_object('sub', p_uid, 'role', 'authenticated')::text, true);
  perform set_config('role', 'authenticated', true);
end $$;

create or replace function tests.new_email_user(p_email text) returns uuid
language plpgsql security definer set search_path = '' as $$
declare v uuid := gen_random_uuid();
begin
  insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at, created_at, updated_at,
                          raw_app_meta_data, raw_user_meta_data)
  values (v, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', p_email, now(), now(), now(),
          '{}', '{}');
  return v;
end $$;

-- Staff / client accounts are e-mail based and exist only by invitation (BR-35).
create or replace function tests.staff(p_key text, p_role public.user_role default 'dispatcher') returns uuid
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.invitations (email, role, full_name) values (p_key || '@test.local', p_role, 'Staff ' || p_key);
  return tests.new_email_user(p_key || '@test.local');
end $$;

create or replace function tests.client(p_key text, p_company text) returns uuid
language plpgsql security definer set search_path = '' as $$
declare v_client uuid;
begin
  insert into public.clients (company_name, phone, email) values (p_company, p_key, p_key || '@test.local')
  returning id into v_client;
  insert into public.invitations (email, role, full_name, client_id)
  values (p_key || '@test.local', 'client', 'Client ' || p_key, v_client);
  perform tests.new_email_user(p_key || '@test.local');
  return v_client;
end $$;

create or replace function tests.client_user(p_client uuid) returns uuid
language sql stable security definer set search_path = '' as $$
  select p.id from public.profiles p where p.client_id = p_client limit 1
$$;

create or replace function tests.verified_driver(p_phone text, p_capacity int default 8) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  v uuid := tests.new_user(p_phone);
  r record;
begin
  update public.profiles set full_name = 'Driver ' || p_phone where id = v;
  insert into public.trucks (driver_id, tractor_plate, trailer_plate, capacity_cars)
  values (v, 'T' || p_phone, 'P' || p_phone, p_capacity);
  -- only the documents of the truck body (car carrier by default)
  for r in select dt.id, dt.has_expiry from public.document_types dt
           where dt.active and dt.required and app.doc_applies(dt.body_type_ids, app.default_body_type()) loop
    insert into public.driver_documents (driver_id, type_id, files, expires_at, status)
    values (v, r.id, array[v::text || '/doc.jpg'], case when r.has_expiry then current_date + 365 end, 'approved');
  end loop;
  update public.driver_profiles set offer_accepted_at = now(), pd_consent_at = now() where driver_id = v;
  perform app.refresh_driver_verification(v);
  return v;
end $$;

-- Draft order with N cars (VINs are valid: no I/O/Q).
create or replace function tests.order_with_cars(p_client uuid, p_cars int, p_loading_in interval default '5 days',
                                                 p_rate numeric default 50000) returns uuid
language plpgsql security definer set search_path = '' as $$
declare v uuid;
begin
  insert into public.orders (client_id, origin_id, destination_id, loading_at, rate_per_unit, deposit_amount)
  values (p_client,
          (select id from public.locations where name ->> 'en' = 'Khorgos'),
          (select id from public.locations where name ->> 'en' = 'Tehran'),
          now() + p_loading_in, p_rate, 5000)
  returning id into v;
  insert into public.cars (order_id, seq, vin, make, model)
  select v, g, 'LVVDB11B0RD' || lpad(g::text, 6, '0'), 'Chery', 'Tiggo 7' from generate_series(1, p_cars) g;
  return v;
end $$;

create or replace function tests.booking_of(p_order uuid, p_driver uuid) returns uuid
language sql stable security definer set search_path = '' as $$
  select b.id from public.bookings b where b.order_id = p_order and b.driver_id = p_driver
  order by (b.status in ('hold', 'on_review', 'confirmed', 'reserve', 'reserve_offered')) desc, b.created_at desc limit 1
$$;

create or replace function tests.booking_status(p_booking uuid) returns text
language sql stable security definer set search_path = '' as $$
  select b.status::text from public.bookings b where b.id = p_booking
$$;

create or replace function tests.deposit_status(p_booking uuid) returns text
language sql stable security definer set search_path = '' as $$
  select d.status::text from public.deposits d where d.booking_id = p_booking
$$;

create or replace function tests.trip_of(p_booking uuid) returns uuid
language sql stable security definer set search_path = '' as $$
  select t.id from public.trips t where t.booking_id = p_booking
$$;

create or replace function tests.trip_cars(p_trip uuid) returns int
language sql stable security definer set search_path = '' as $$
  select count(*)::int from public.cars c where c.trip_id = p_trip
$$;

create or replace function tests.order_status(p_order uuid) returns text
language sql stable security definer set search_path = '' as $$
  select o.status::text from public.orders o where o.id = p_order
$$;

create or replace function tests.notified(p_user uuid, p_type text) returns int
language sql stable security definer set search_path = '' as $$
  select count(*)::int from public.notifications n where n.user_id = p_user and n.type = p_type
$$;

-- Move loading time of a non-draft order (bypasses the guard, test only).
create or replace function tests.set_loading(p_order uuid, p_loading_in interval) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform app.mark_rpc();
  update public.orders set loading_at = now() + p_loading_in where id = p_order;
  perform app.unmark_rpc();
end $$;


-- Multicargo: verified driver with a truck of the given body type (docs of that body approved).
create or replace function tests.verified_body_driver(p_phone text, p_body text, p_payload numeric default null,
                                                      p_volume numeric default null, p_pallets int default null,
                                                      p_cars int default null, p_container_ft int default null) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  v uuid := tests.new_user(p_phone);
  v_body uuid := (select bt.id from public.body_types bt where bt.code = p_body);
  r record;
begin
  update public.profiles set full_name = 'Driver ' || p_phone where id = v;
  insert into public.trucks (driver_id, tractor_plate, trailer_plate, capacity_cars, body_type_id,
                             payload_t, volume_m3, pallets, container_ft)
  values (v, 'T' || p_phone, 'P' || p_phone, p_cars, v_body, p_payload, p_volume, p_pallets, p_container_ft);
  for r in select dt.id, dt.has_expiry from public.document_types dt
           where dt.active and dt.required and app.doc_applies(dt.body_type_ids, v_body) loop
    insert into public.driver_documents (driver_id, type_id, files, expires_at, status)
    values (v, r.id, array[v::text || '/doc.jpg'], case when r.has_expiry then current_date + 365 end, 'approved');
  end loop;
  update public.driver_profiles set offer_accepted_at = now(), pd_consent_at = now() where driver_id = v;
  perform app.refresh_driver_verification(v);
  return v;
end $$;

-- Approved ADR certificate for a driver.
create or replace function tests.give_adr(p_driver uuid) returns void
language sql security definer set search_path = '' as $$
  insert into public.driver_documents (driver_id, type_id, files, expires_at, status)
  select p_driver, dt.id, array[p_driver::text || '/adr.jpg'], current_date + 365, 'approved'
  from public.document_types dt where dt.code = 'adr_certificate';
$$;

-- Draft order of general cargo.
create or replace function tests.general_order(p_client uuid, p_qty numeric, p_unit public.cargo_unit, p_name text,
                                               p_bodies text[] default '{}', p_dangerous boolean default false,
                                               p_temp_min numeric default null, p_temp_max numeric default null,
                                               p_rate numeric default 10000) returns uuid
language plpgsql security definer set search_path = '' as $$
declare v uuid;
begin
  insert into public.orders (client_id, origin_id, destination_id, loading_at, rate_per_unit, deposit_amount,
                             cargo_kind, unit, quantity, cargo_name, dangerous, temp_min, temp_max, body_type_ids)
  values (p_client,
          (select id from public.locations where name ->> 'en' = 'Almaty'),
          (select id from public.locations where name ->> 'en' = 'Tashkent'),
          now() + interval '5 days', p_rate, 5000, 'general', p_unit, p_qty, p_name, p_dangerous, p_temp_min, p_temp_max,
          coalesce((select array_agg(bt.id) from public.body_types bt where bt.code = any (p_bodies)), '{}'))
  returning id into v;
  return v;
end $$;

create or replace function tests.set_setting(p_key text, p_value jsonb) returns void
language sql security definer set search_path = '' as $$
  insert into public.settings (key, value) values (p_key, p_value)
  on conflict (key) do update set value = excluded.value, updated_at = now();
$$;

-- Tracking (docs/TRACKING_DESIGN.md) ------------------------------------------------------
-- Move a trip to a status at a given (past) time, skipping the driver's media checks (test only).
-- A backdated 'in_transit' sets loaded_at, so GPS points after it count for border auto-detection.
create or replace function tests.trip_status_at(p_trip uuid, p_status public.trip_status, p_at timestamptz default null)
returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform app.apply_trip_status(p_trip, p_status, coalesce(p_at, now()), null, null, false);
end $$;

create or replace function tests.checkpoint(p_code text) returns uuid
language sql stable security definer set search_path = '' as $$
  select c.id from public.checkpoints c where c.code = p_code
$$;

-- A GPS point p_km north (negative: south) of a checkpoint, as ingest_locations takes it.
create or replace function tests.cp_point(p_code text, p_km_north double precision, p_at timestamptz) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('t', p_at, 'lat', c.lat + p_km_north / 111.2, 'lon', c.lon, 'acc', 10, 'spd', 50, 'bat', 80)
  from public.checkpoints c where c.code = p_code
$$;

-- Notifications of a type about one trip (params.trip_id).
create or replace function tests.notified_about(p_user uuid, p_type text, p_trip uuid) returns int
language sql stable security definer set search_path = '' as $$
  select count(*)::int from public.notifications n
  where n.user_id = p_user and n.type = p_type and n.params ->> 'trip_id' = p_trip::text
$$;

-- Switch the current transaction to the anonymous web visitor (public tracking page).
create or replace function tests.as_anon() returns void
language plpgsql as $$
begin
  perform set_config('request.jwt.claims', json_build_object('role', 'anon')::text, true);
  perform set_config('role', 'anon', true);
end $$;

-- A GPS point at an arbitrary place, as ingest_locations takes it.
create or replace function tests.point(p_lat double precision, p_lon double precision, p_at timestamptz) returns jsonb
language sql immutable as $$
  select jsonb_build_object('t', p_at, 'lat', p_lat, 'lon', p_lon, 'acc', 10, 'spd', 50, 'bat', 80)
$$;

grant usage on schema tests to authenticated, anon;
grant execute on all functions in schema tests to authenticated, anon;

-- S-1: driver_add_media needs the file in storage. Puts a fake object with the size and type a phone would upload.
create or replace function tests.put_media(p_path text, p_size bigint default null) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_meta jsonb := jsonb_build_object(
    'mimetype', case when p_path like '%.mp4' then 'video/mp4' else 'image/jpeg' end,
    'size', coalesce(p_size, case when p_path like '%.mp4' then 5000000 else 300000 end));
begin
  update storage.objects set metadata = v_meta where bucket_id = 'trip-media' and name = p_path;
  if not found then
    insert into storage.objects (bucket_id, name, metadata) values ('trip-media', p_path, v_meta);
  end if;
end $$;
