-- =============================================================================
-- Public API: RPC functions (SECURITY DEFINER) + read views (security_invoker)
-- Error messages are codes (NOT_ALLOWED, NO_CAPACITY, ...) localized in the app.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- Read views (RLS of underlying tables applies)
-- -----------------------------------------------------------------------------
create view public.v_orders with (security_invoker = true) as
select o.*,
       lo.name as origin_name, lo.country_code as origin_country,
       ld.name as destination_name, ld.country_code as destination_country,
       c.company_name as client_name,
       app.order_cars_count(o.id) as cars_count,
       app.order_free_capacity(o.id) as free_capacity,
       (select count(*) from public.trips t where t.order_id = o.id and t.status <> 'cancelled')::int as trips_count,
       (select count(*) from public.trips t where t.order_id = o.id and t.status = 'closed')::int as trips_closed,
       (select count(*) from public.bookings b where b.order_id = o.id and b.status = 'on_review')::int as receipts_pending,
       (select count(*) from public.bookings b where b.order_id = o.id and b.status = 'reserve')::int as reserve_count
from public.orders o
join public.locations lo on lo.id = o.origin_id
join public.locations ld on ld.id = o.destination_id
left join public.clients c on c.id = o.client_id;

create view public.v_trips with (security_invoker = true) as
select t.*,
       o.number as order_number, o.client_id, o.loading_at, o.currency,
       o.origin_id, o.destination_id, o.transit_countries,
       lo.name as origin_name, ld.name as destination_name,
       p.full_name as driver_name, p.phone as driver_phone,
       tr.tractor_plate, tr.trailer_plate, tr.model as truck_model,
       (select count(*) from public.cars c where c.trip_id = t.id)::int as cars_count,
       -- the rate is the driver's pay: hidden from clients
       case when app.is_staff() or t.driver_id = auth.uid() then app.trip_rate(t.id) end as rate,
       app.queue_no(t.booking_id) as queue_no
from public.trips t
join public.orders o on o.id = t.order_id
join public.locations lo on lo.id = o.origin_id
join public.locations ld on ld.id = o.destination_id
left join public.profiles p on p.id = t.driver_id
left join public.trucks tr on tr.id = t.truck_id;

create view public.v_queue with (security_invoker = true) as
select b.*,
       app.order_number(b.order_id) as order_number,
       app.queue_no(b.id) as queue_no,
       app.reserve_no(b.id) as reserve_no,
       p.full_name as driver_name, p.phone as driver_phone,
       tr.tractor_plate, tr.trailer_plate,
       d.id as deposit_id, d.status as deposit_status, d.amount as deposit_amount,
       t.id as trip_id, t.status as trip_status,
       (select count(*) from public.cars c where c.trip_id = t.id)::int as cars_count
from public.bookings b
left join public.profiles p on p.id = b.driver_id
left join public.trucks tr on tr.id = b.truck_id
left join public.deposits d on d.booking_id = b.id
left join public.trips t on t.booking_id = b.id;

create view public.v_drivers with (security_invoker = true) as
select p.id, p.phone, p.full_name, p.status, p.blocked_reason, p.language, p.created_at,
       dp.citizenship, dp.extra_contact, dp.verification_status, dp.verified_at, dp.offer_accepted_at,
       tr.id as truck_id, tr.tractor_plate, tr.trailer_plate, tr.model as truck_model, tr.capacity_cars,
       (select count(*) from public.driver_documents d where d.driver_id = p.id and d.status = 'pending')::int as docs_pending
from public.profiles p
join public.driver_profiles dp on dp.driver_id = p.id
left join public.trucks tr on tr.driver_id = p.id
where p.role = 'driver';

create view public.v_deposits with (security_invoker = true) as
select d.*, o.number as order_number, o.loading_at, p.full_name as driver_name, p.phone as driver_phone,
       b.status as booking_status, b.cancel_reason
from public.deposits d
join public.orders o on o.id = d.order_id
join public.bookings b on b.id = d.booking_id
left join public.profiles p on p.id = d.driver_id;

create view public.v_payouts with (security_invoker = true) as
select py.*, t.order_id, o.number as order_number, p.full_name as driver_name, p.phone as driver_phone,
       tr.tractor_plate
from public.payouts py
join public.trips t on t.id = py.trip_id
join public.orders o on o.id = t.order_id
left join public.profiles p on p.id = py.driver_id
left join public.trucks tr on tr.id = t.truck_id;

grant select on public.v_orders, public.v_trips, public.v_queue, public.v_drivers, public.v_deposits, public.v_payouts
  to authenticated;
revoke all on public.v_orders, public.v_trips, public.v_queue, public.v_drivers, public.v_deposits, public.v_payouts
  from anon;

-- =============================================================================
-- Common
-- =============================================================================
create or replace function public.set_my_language(p_language text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then perform app.fail('NOT_ALLOWED'); end if;
  if p_language not in ('ru', 'kk', 'en', 'fa') then perform app.fail('VALIDATION', 'language'); end if;
  update public.profiles set language = p_language where id = auth.uid();
end $$;

create or replace function public.mark_notifications_read(p_ids uuid[] default null) returns void
language sql security definer set search_path = '' as $$
  update public.notifications set read_at = now()
   where user_id = auth.uid() and read_at is null and (p_ids is null or id = any (p_ids));
$$;

create or replace function public.register_device_token(p_token text, p_platform text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then perform app.fail('NOT_ALLOWED'); end if;
  insert into public.device_tokens (token, user_id, platform) values (p_token, auth.uid(), p_platform)
  on conflict (token) do update set user_id = excluded.user_id, platform = excluded.platform, updated_at = now();
end $$;

-- Simplified GPS track for map/report (decimation to <= p_max_points).
create or replace function public.trip_track(p_trip uuid, p_max_points int default 1000) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare v jsonb;
begin
  if not app.can_view_trip(p_trip) then perform app.fail('NOT_FOUND'); end if;
  with pts as (
    select lp.recorded_at, lp.lat, lp.lon,
           row_number() over (order by lp.recorded_at) as rn,
           count(*) over () as cnt
    from public.location_points lp where lp.trip_id = p_trip
  )
  select coalesce(jsonb_agg(jsonb_build_array(pts.lat, pts.lon, pts.recorded_at) order by pts.recorded_at), '[]'::jsonb)
    into v
  from pts
  where pts.cnt <= p_max_points
     or (pts.rn - 1) % ceil(pts.cnt::numeric / p_max_points)::int = 0
     or pts.rn = pts.cnt;
  return v;
end $$;

-- =============================================================================
-- Driver
-- =============================================================================
create or replace function public.driver_save_profile(
  p_full_name text, p_citizenship text, p_extra_contact text, p_accept_terms boolean
) returns void
language plpgsql security definer set search_path = '' as $$
declare v_accepted timestamptz;
begin
  perform app.require_role('driver');
  if coalesce(trim(p_full_name), '') = '' then perform app.fail('VALIDATION', 'full_name'); end if;
  select dp.offer_accepted_at into v_accepted from public.driver_profiles dp where dp.driver_id = auth.uid();
  if v_accepted is null and not coalesce(p_accept_terms, false) then
    perform app.fail('TERMS_REQUIRED');
  end if;
  update public.profiles set full_name = trim(p_full_name) where id = auth.uid();
  update public.driver_profiles
     set citizenship = nullif(trim(p_citizenship), ''),
         extra_contact = nullif(trim(p_extra_contact), ''),
         offer_accepted_at = coalesce(offer_accepted_at, now()),
         pd_consent_at = coalesce(pd_consent_at, now())
   where driver_id = auth.uid();
  perform app.refresh_driver_verification(auth.uid());
end $$;

create or replace function public.driver_save_truck(
  p_tractor_plate text, p_trailer_plate text, p_model text, p_capacity int
) returns uuid
language plpgsql security definer set search_path = '' as $$
declare v_id uuid;
begin
  perform app.require_role('driver');
  if p_capacity is null or p_capacity not between 1 and 12 then perform app.fail('VALIDATION', 'capacity'); end if;
  if coalesce(trim(p_tractor_plate), '') = '' or coalesce(trim(p_trailer_plate), '') = '' then
    perform app.fail('VALIDATION', 'plate');
  end if;
  insert into public.trucks (driver_id, tractor_plate, trailer_plate, model, capacity_cars)
  values (auth.uid(), upper(trim(p_tractor_plate)), upper(trim(p_trailer_plate)), nullif(trim(p_model), ''), p_capacity)
  on conflict (driver_id) do update
    set tractor_plate = excluded.tractor_plate, trailer_plate = excluded.trailer_plate,
        model = excluded.model, capacity_cars = excluded.capacity_cars
  returning id into v_id;
  perform app.refresh_driver_verification(auth.uid());
  return v_id;
end $$;

create or replace function public.driver_submit_document(p_type_id uuid, p_files text[], p_expires_at date)
returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  v_type public.document_types;
  v_id uuid;
  f text;
begin
  perform app.require_role('driver');
  select * into v_type from public.document_types where id = p_type_id and active;
  if v_type.id is null then perform app.fail('NOT_FOUND'); end if;
  if p_files is null or cardinality(p_files) = 0 then perform app.fail('VALIDATION', 'files'); end if;
  foreach f in array p_files loop
    if split_part(f, '/', 1) <> auth.uid()::text then perform app.fail('INVALID_PATH'); end if;
  end loop;
  if v_type.has_expiry and p_expires_at is null then perform app.fail('VALIDATION', 'expires_at'); end if;
  if p_expires_at is not null and p_expires_at < current_date then perform app.fail('DOC_EXPIRED'); end if;

  insert into public.driver_documents (driver_id, type_id, files, expires_at)
  values (auth.uid(), p_type_id, p_files, case when v_type.has_expiry then p_expires_at end)
  on conflict (driver_id, type_id) do update
    set files = excluded.files, expires_at = excluded.expires_at, status = 'pending',
        reject_reason = null, reviewed_by = null, reviewed_at = null, expiry_notified_at = null
  returning id into v_id;

  perform app.refresh_driver_verification(auth.uid());
  return v_id;
end $$;

-- Orders visible to drivers (D-5)
create or replace function public.orders_feed()
returns table (
  id uuid, number bigint, status public.order_status,
  origin_name jsonb, origin_country text, destination_name jsonb, destination_country text,
  transit_countries text[], loading_at timestamptz, rate_per_car numeric, deposit_amount numeric, currency text,
  cars_count int, free_capacity int, reserve_count int, my_booking_id uuid, my_booking_status public.booking_status
)
language plpgsql stable security definer set search_path = '' as $$
begin
  perform app.require_role('driver');
  return query
  select o.id, o.number, o.status,
         lo.name, lo.country_code::text, ld.name, ld.country_code::text,
         o.transit_countries, o.loading_at, o.rate_per_car, o.deposit_amount, o.currency,
         app.order_cars_count(o.id), app.order_free_capacity(o.id),
         (select count(*)::int from public.bookings b where b.order_id = o.id and b.status = 'reserve'),
         mb.id, mb.status
  from public.orders o
  join public.locations lo on lo.id = o.origin_id
  join public.locations ld on ld.id = o.destination_id
  left join lateral (
    select b.id, b.status from public.bookings b
    where b.order_id = o.id and b.driver_id = auth.uid()
    order by b.created_at desc limit 1
  ) mb on true
  where o.status in ('published', 'staffed', 'in_progress') and o.loading_at > now()
  order by o.loading_at;
end $$;

-- My bookings with queue position, deposit and trip (D-6..D-9, D-13)
create or replace function public.driver_my_bookings()
returns table (
  id uuid, order_id uuid, order_number bigint, origin_name jsonb, destination_name jsonb, loading_at timestamptz,
  status public.booking_status, capacity smallint, hold_expires_at timestamptz, offer_expires_at timestamptz,
  queue_no int, reserve_no int, reject_reason text, cancel_reason text,
  deposit_amount numeric, deposit_status public.deposit_status,
  trip_id uuid, trip_status public.trip_status, rate numeric, cars_count int,
  free_cancel_deadline timestamptz, refundable_now boolean, created_at timestamptz,
  payout_total numeric, payout_status public.payout_status
)
language plpgsql stable security definer set search_path = '' as $$
begin
  perform app.require_role('driver');
  return query
  select b.id, b.order_id, o.number, lo.name, ld.name, o.loading_at,
         b.status, b.capacity, b.hold_expires_at, b.offer_expires_at,
         app.queue_no(b.id), app.reserve_no(b.id), b.reject_reason, b.cancel_reason,
         coalesce(d.amount, o.deposit_amount), d.status,
         t.id, t.status, case when t.id is not null then app.trip_rate(t.id) end,
         (select count(*)::int from public.cars c where c.trip_id = t.id),
         app.free_cancel_deadline(b.order_id), app.deposit_refundable(b.id), b.created_at,
         py.total, py.status
  from public.bookings b
  join public.orders o on o.id = b.order_id
  join public.locations lo on lo.id = o.origin_id
  join public.locations ld on ld.id = o.destination_id
  left join public.deposits d on d.booking_id = b.id
  left join public.trips t on t.booking_id = b.id
  left join public.payouts py on py.trip_id = t.id
  where b.driver_id = auth.uid()
  order by b.created_at desc;
end $$;

-- BR-9: booking = 30-minute hold
create or replace function public.driver_book(p_order uuid) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  v_uid uuid := auth.uid();
  v_order public.orders;
  v_truck public.trucks;
  v_id uuid;
begin
  perform app.require_role('driver');
  if not app.driver_eligible(v_uid) then perform app.fail('NOT_ELIGIBLE'); end if;
  select * into v_order from public.orders where id = p_order for update;
  if v_order.id is null then perform app.fail('NOT_FOUND'); end if;
  if v_order.status not in ('published', 'staffed', 'in_progress') then perform app.fail('ORDER_NOT_OPEN'); end if;
  if v_order.loading_at <= now() then perform app.fail('LOADING_PASSED'); end if;
  if app.order_free_capacity(p_order) <= 0 then perform app.fail('NO_CAPACITY'); end if;

  select * into v_truck from public.trucks where driver_id = v_uid;
  begin
    insert into public.bookings (order_id, driver_id, truck_id, capacity, status, hold_expires_at)
    values (p_order, v_uid, v_truck.id, v_truck.capacity_cars, 'hold',
            now() + make_interval(mins => app.setting_num('hold_minutes', 30)::int))
    returning id into v_id;
  exception when unique_violation then
    perform app.fail('ALREADY_ENGAGED');
  end;

  perform app.refresh_order_status(p_order);
  return v_id;
end $$;

-- BR-9, BR-11: receipt fixes the queue position
create or replace function public.driver_submit_receipt(p_booking uuid, p_path text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_b public.bookings;
  v_order public.orders;
begin
  perform app.require_role('driver');
  select * into v_b from public.bookings where id = p_booking and driver_id = auth.uid() for update;
  if v_b.id is null then perform app.fail('NOT_FOUND'); end if;
  if p_path is null or split_part(p_path, '/', 1) <> auth.uid()::text then perform app.fail('INVALID_PATH'); end if;

  if v_b.status = 'on_review' then
    update public.bookings set receipt_path = p_path where id = v_b.id;   -- replace a wrong screenshot
    return;
  end if;
  if not ((v_b.status = 'hold' and v_b.hold_expires_at > now())
          or (v_b.status = 'reserve_offered' and v_b.offer_expires_at > now())) then
    perform app.fail('BOOKING_EXPIRED');
  end if;

  select * into v_order from public.orders where id = v_b.order_id;
  update public.bookings
     set status = 'on_review', receipt_path = p_path,
         receipt_uploaded_at = clock_timestamp(),
         queue_sort = extract(epoch from clock_timestamp())
   where id = v_b.id;

  insert into public.deposits (booking_id, order_id, driver_id, amount)
  values (v_b.id, v_b.order_id, v_b.driver_id, v_order.deposit_amount)
  on conflict (booking_id) do update set status = 'pending', amount = excluded.amount;

  perform app.notify_staff('receipt_review', jsonb_build_object(
    'order_id', v_order.id, 'order_number', v_order.number, 'booking_id', v_b.id,
    'driver_name', (select p.full_name from public.profiles p where p.id = v_b.driver_id)));
end $$;

-- BR-15: free reserve when the order is staffed
create or replace function public.driver_join_reserve(p_order uuid) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  v_uid uuid := auth.uid();
  v_order public.orders;
  v_truck public.trucks;
  v_id uuid;
begin
  perform app.require_role('driver');
  if not app.driver_eligible(v_uid) then perform app.fail('NOT_ELIGIBLE'); end if;
  select * into v_order from public.orders where id = p_order for update;
  if v_order.id is null then perform app.fail('NOT_FOUND'); end if;
  if v_order.status not in ('published', 'staffed', 'in_progress') then perform app.fail('ORDER_NOT_OPEN'); end if;
  if v_order.loading_at <= now() then perform app.fail('LOADING_PASSED'); end if;
  if app.order_free_capacity(p_order) > 0 then perform app.fail('HAS_CAPACITY'); end if;

  select * into v_truck from public.trucks where driver_id = v_uid;
  begin
    insert into public.bookings (order_id, driver_id, truck_id, capacity, status, reserve_sort)
    values (p_order, v_uid, v_truck.id, v_truck.capacity_cars, 'reserve', clock_timestamp())
    returning id into v_id;
  exception when unique_violation then
    perform app.fail('ALREADY_ENGAGED');
  end;
  return v_id;
end $$;

-- D-8: what happens to the deposit if I cancel now?
create or replace function public.driver_cancel_preview(p_booking uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  v_b public.bookings;
  v_has_deposit boolean;
begin
  perform app.require_role('driver');
  select * into v_b from public.bookings where id = p_booking and driver_id = auth.uid();
  if v_b.id is null then perform app.fail('NOT_FOUND'); end if;
  v_has_deposit := exists (select 1 from public.deposits d where d.booking_id = v_b.id and d.status in ('pending', 'confirmed'));
  return jsonb_build_object(
    'status', v_b.status,
    'has_deposit', v_has_deposit,
    'refundable', case when v_has_deposit then app.deposit_refundable(v_b.id) end,
    'deadline', app.free_cancel_deadline(v_b.order_id),
    'free_cancel', v_b.free_cancel);
end $$;

-- BR-18, BR-19
create or replace function public.driver_cancel_booking(p_booking uuid, p_reason text default null) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  v_b public.bookings;
  v_dep public.deposit_status;
begin
  perform app.require_role('driver');
  select * into v_b from public.bookings where id = p_booking and driver_id = auth.uid();
  if v_b.id is null then perform app.fail('NOT_FOUND'); end if;

  v_dep := app.cancel_booking(p_booking, 'driver', p_reason);

  if v_b.status in ('on_review', 'confirmed', 'hold', 'reserve_offered') then
    perform app.notify_staff('booking_cancelled', jsonb_build_object(
      'order_id', v_b.order_id, 'order_number', app.order_number(v_b.order_id), 'booking_id', v_b.id,
      'driver_name', (select p.full_name from public.profiles p where p.id = v_b.driver_id),
      'deposit_status', v_dep));
  end if;
  return jsonb_build_object('deposit_status', v_dep);
end $$;

-- D-10: strictly sequential statuses; idempotent for offline retries
create or replace function public.driver_set_trip_status(
  p_trip uuid, p_status public.trip_status, p_at timestamptz default null,
  p_lat double precision default null, p_lon double precision default null
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_t public.trips;
  v_order public.trip_status[] := array['formed', 'to_loading', 'at_loading', 'in_transit', 'arrived', 'unloaded',
                                        'disputed', 'closed']::public.trip_status[];
  v_cur int;
  v_new int;
begin
  perform app.require_role('driver');
  select * into v_t from public.trips where id = p_trip and driver_id = auth.uid() for update;
  if v_t.id is null then perform app.fail('NOT_FOUND'); end if;
  if v_t.status = 'cancelled' then perform app.fail('TRIP_CANCELLED'); end if;
  if p_status not in ('to_loading', 'at_loading', 'in_transit', 'arrived', 'unloaded') then
    perform app.fail('INVALID_TRANSITION');
  end if;

  v_cur := array_position(v_order, v_t.status);
  v_new := array_position(v_order, p_status);
  if v_new <= v_cur then
    return;  -- already there (offline retry)
  end if;
  if v_new <> v_cur + 1 then
    perform app.fail('INVALID_TRANSITION');
  end if;

  if p_status = 'to_loading' and not exists (select 1 from public.cars c where c.trip_id = p_trip) then
    perform app.fail('NO_CARS');
  end if;
  if p_status = 'in_transit' and not exists (
       select 1 from public.trip_media m where m.trip_id = p_trip and m.kind = 'loading_video') then
    perform app.fail('VIDEO_REQUIRED');
  end if;
  if p_status = 'unloaded' and not exists (
       select 1 from public.trip_media m where m.trip_id = p_trip and m.kind = 'unloading_video') then
    perform app.fail('VIDEO_REQUIRED');
  end if;

  perform app.apply_trip_status(p_trip, p_status, p_at, p_lat, p_lon, false);
end $$;

create or replace function public.driver_log_border(
  p_trip uuid, p_country text, p_at timestamptz default null,
  p_lat double precision default null, p_lon double precision default null
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_t public.trips;
  v_inserted int;
begin
  perform app.require_role('driver');
  select * into v_t from public.trips where id = p_trip and driver_id = auth.uid();
  if v_t.id is null then perform app.fail('NOT_FOUND'); end if;
  if v_t.status not in ('in_transit', 'arrived') then perform app.fail('INVALID_STATE', v_t.status::text); end if;
  if p_country !~ '^[A-Za-z]{2}$' then perform app.fail('VALIDATION', 'country'); end if;

  insert into public.trip_events (trip_id, type, country_code, at, lat, lon, by_user)
  values (p_trip, 'border', upper(p_country), least(coalesce(p_at, now()), now()), p_lat, p_lon, auth.uid())
  on conflict do nothing;
  get diagnostics v_inserted = row_count;

  if v_inserted > 0 then
    perform app.notify_order_client(v_t.order_id, 'trip_border', jsonb_build_object(
      'trip_id', p_trip, 'order_id', v_t.order_id, 'order_number', app.order_number(v_t.order_id),
      'plate', app.trip_plate(p_trip), 'country', upper(p_country)));
  end if;
end $$;

-- BR-26: register an uploaded video (file is uploaded to bucket trip-media first)
create or replace function public.driver_add_media(
  p_trip uuid, p_kind public.media_kind, p_path text, p_recorded_at timestamptz,
  p_lat double precision default null, p_lon double precision default null,
  p_duration numeric default null, p_size bigint default null
) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  v_t public.trips;
  v_id uuid;
begin
  perform app.require_role('driver');
  select * into v_t from public.trips where id = p_trip and driver_id = auth.uid();
  if v_t.id is null then perform app.fail('NOT_FOUND'); end if;
  if p_kind not in ('loading_video', 'unloading_video') then perform app.fail('VALIDATION', 'kind'); end if;
  if split_part(p_path, '/', 1) <> p_trip::text then perform app.fail('INVALID_PATH'); end if;
  if p_duration is not null and p_duration > 16 then perform app.fail('VIDEO_TOO_LONG'); end if;
  if p_kind = 'loading_video' and v_t.status not in ('at_loading', 'in_transit', 'arrived', 'unloaded') then
    perform app.fail('INVALID_STATE', v_t.status::text);
  end if;
  if p_kind = 'unloading_video' and v_t.status not in ('arrived', 'unloaded') then
    perform app.fail('INVALID_STATE', v_t.status::text);
  end if;

  insert into public.trip_media (trip_id, kind, storage_path, recorded_at, lat, lon, duration_s, size_bytes, uploaded_by)
  values (p_trip, p_kind, p_path, least(coalesce(p_recorded_at, now()), now()), p_lat, p_lon, p_duration, p_size, auth.uid())
  on conflict (storage_path) do nothing
  returning id into v_id;

  if v_id is null then
    select m.id into v_id from public.trip_media m where m.storage_path = p_path;
  end if;
  return v_id;
end $$;

-- BR-27, BR-28: batched GPS points from the offline buffer
-- p_points: [{"t": "...", "lat": 43.2, "lon": 76.9, "acc": 10, "spd": 20, "hdg": 90, "bat": 77}, ...]
create or replace function public.ingest_locations(p_trip uuid, p_points jsonb) returns int
language plpgsql security definer set search_path = '' as $$
declare
  v_t public.trips;
  v_count int;
begin
  perform app.require_role('driver');
  select * into v_t from public.trips where id = p_trip and driver_id = auth.uid();
  if v_t.id is null then perform app.fail('NOT_FOUND'); end if;
  if v_t.status in ('formed', 'cancelled') then perform app.fail('TRACKING_INACTIVE'); end if;
  if jsonb_typeof(p_points) <> 'array' or jsonb_array_length(p_points) > 5000 then
    perform app.fail('VALIDATION', 'points');
  end if;

  with pts as (
    select x.t, x.lat, x.lon, x.acc, x.spd, x.hdg, x.bat
    from jsonb_to_recordset(p_points) as x(t timestamptz, lat double precision, lon double precision,
                                           acc real, spd real, hdg real, bat smallint)
  ), ins as (
    insert into public.location_points (trip_id, recorded_at, lat, lon, accuracy, speed, heading, battery)
    select p_trip, least(pts.t, now()), pts.lat, pts.lon, pts.acc, pts.spd, pts.hdg, pts.bat
    from pts
    where pts.t is not null and pts.lat between -90 and 90 and pts.lon between -180 and 180
      and (v_t.unloaded_at is null or pts.t <= v_t.unloaded_at + interval '5 minutes')
    on conflict (trip_id, recorded_at) do nothing
    returning 1
  )
  select count(*) into v_count from ins;

  update public.trips tr
     set last_lat = lp.lat, last_lon = lp.lon, last_point_at = lp.recorded_at, last_battery = lp.battery
    from (select l.lat, l.lon, l.recorded_at, l.battery from public.location_points l
          where l.trip_id = p_trip order by l.recorded_at desc limit 1) lp
   where tr.id = p_trip and (tr.last_point_at is null or lp.recorded_at > tr.last_point_at);

  return v_count;
end $$;

-- =============================================================================
-- Client
-- =============================================================================
-- BR-29, BR-30: accept the whole trip, or reject with a comment (=> dispute)
create or replace function public.client_decide_trip(
  p_trip uuid, p_accept boolean, p_comment text default null, p_photos text[] default null
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_t public.trips;
begin
  perform app.require_role('client');
  select t.* into v_t from public.trips t join public.orders o on o.id = t.order_id
   where t.id = p_trip and o.client_id = app.current_client_id()
   for update of t;
  if v_t.id is null then perform app.fail('NOT_FOUND'); end if;
  if v_t.status <> 'unloaded' then perform app.fail('INVALID_STATE', v_t.status::text); end if;
  if not p_accept and coalesce(trim(p_comment), '') = '' then perform app.fail('COMMENT_REQUIRED'); end if;

  update public.trips
     set client_decision = case when p_accept then 'accepted' else 'rejected' end,
         client_comment = nullif(trim(p_comment), ''), decided_at = now(), decided_by = auth.uid()
   where id = p_trip;

  insert into public.trip_media (trip_id, kind, storage_path, recorded_at, uploaded_by)
  select p_trip, 'dispute_photo', x, now(), auth.uid()
  from unnest(coalesce(p_photos, '{}'::text[])) as x
  where split_part(x, '/', 1) = p_trip::text
  on conflict (storage_path) do nothing;

  if p_accept then
    perform app.close_trip(p_trip, null);
  else
    update public.trips set status = 'disputed' where id = p_trip;
    insert into public.trip_events (trip_id, type, status, at, by_user, note)
    values (p_trip, 'status', 'disputed', now(), auth.uid(), p_comment);
    perform app.notify_staff('dispute_opened', jsonb_build_object(
      'trip_id', p_trip, 'order_id', v_t.order_id, 'order_number', app.order_number(v_t.order_id),
      'plate', app.trip_plate(p_trip)));
    perform app.notify(v_t.driver_id, 'trip_disputed', jsonb_build_object(
      'trip_id', p_trip, 'order_id', v_t.order_id, 'order_number', app.order_number(v_t.order_id)));
  end if;
end $$;

-- =============================================================================
-- Staff (dispatcher + admin)
-- =============================================================================
create or replace function public.staff_dashboard() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  perform app.require_role('dispatcher', 'admin');
  return jsonb_build_object(
    'drivers_pending', (select count(*) from public.driver_profiles where verification_status = 'pending'),
    'receipts_pending', (select count(*) from public.bookings where status = 'on_review'),
    'disputes', (select count(*) from public.trips where status = 'disputed'),
    'awaiting_acceptance', (select count(*) from public.trips where status = 'unloaded'),
    'deposits_to_refund', (select count(*) from public.deposits where status = 'to_refund'),
    'payouts_to_pay', (select count(*) from public.payouts where status = 'to_pay'),
    'active_trips', (select count(*) from public.trips where status in ('to_loading', 'at_loading', 'in_transit', 'arrived')),
    'stale_trips', (select count(*) from public.trips
                    where status in ('to_loading', 'at_loading', 'in_transit', 'arrived')
                      and coalesce(last_point_at, updated_at) < now() - interval '2 hours'),
    'open_orders', (select count(*) from public.orders where status in ('published', 'staffed', 'in_progress')));
end $$;

create or replace function public.staff_review_document(p_doc uuid, p_approve boolean, p_reason text default null)
returns void
language plpgsql security definer set search_path = '' as $$
declare v_doc public.driver_documents;
begin
  perform app.require_role('dispatcher', 'admin');
  select * into v_doc from public.driver_documents where id = p_doc for update;
  if v_doc.id is null then perform app.fail('NOT_FOUND'); end if;
  if not p_approve and coalesce(trim(p_reason), '') = '' then perform app.fail('REASON_REQUIRED'); end if;

  update public.driver_documents
     set status = case when p_approve then 'approved'::public.doc_status else 'rejected'::public.doc_status end,
         reject_reason = case when p_approve then null else trim(p_reason) end,
         reviewed_by = auth.uid(), reviewed_at = now()
   where id = p_doc;

  perform app.audit('driver_document', p_doc::text, case when p_approve then 'approve' else 'reject' end,
                    jsonb_build_object('driver_id', v_doc.driver_id, 'reason', p_reason));
  if not p_approve then
    perform app.notify(v_doc.driver_id, 'doc_rejected', jsonb_build_object(
      'doc_name', (select dt.name from public.document_types dt where dt.id = v_doc.type_id), 'reason', trim(p_reason)));
  end if;
  perform app.refresh_driver_verification(v_doc.driver_id);
end $$;

create or replace function public.staff_set_user_block(p_user uuid, p_blocked boolean, p_reason text default null)
returns void
language plpgsql security definer set search_path = '' as $$
declare v_target public.profiles;
begin
  perform app.require_role('dispatcher', 'admin');
  select * into v_target from public.profiles where id = p_user for update;
  if v_target.id is null then perform app.fail('NOT_FOUND'); end if;
  if v_target.id = auth.uid() then perform app.fail('NOT_ALLOWED'); end if;
  if v_target.role in ('dispatcher', 'admin') and not app.is_admin() then perform app.fail('NOT_ALLOWED'); end if;
  if p_blocked and coalesce(trim(p_reason), '') = '' then perform app.fail('REASON_REQUIRED'); end if;
  update public.profiles
     set status = case when p_blocked then 'blocked'::public.user_status else 'active'::public.user_status end,
         blocked_reason = case when p_blocked then trim(p_reason) end
   where id = p_user;
  perform app.audit('profile', p_user::text, case when p_blocked then 'block' else 'unblock' end,
                    jsonb_build_object('reason', p_reason));
end $$;

create or replace function public.staff_create_client(
  p_company text, p_contact_name text, p_phone text, p_language text default 'ru', p_notes text default null
) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  v_phone text := regexp_replace(coalesce(p_phone, ''), '\D', '', 'g');
  v_id uuid;
begin
  perform app.require_role('dispatcher', 'admin');
  if v_phone !~ '^[0-9]{10,15}$' then perform app.fail('INVALID_PHONE'); end if;
  if coalesce(trim(p_company), '') = '' then perform app.fail('VALIDATION', 'company'); end if;
  if exists (select 1 from public.profiles p where p.phone = v_phone)
     or exists (select 1 from public.invitations i where i.phone = v_phone and i.accepted_at is null) then
    perform app.fail('PHONE_TAKEN');
  end if;

  insert into public.clients (company_name, contact_name, phone, language, notes, created_by)
  values (trim(p_company), nullif(trim(p_contact_name), ''), v_phone, coalesce(p_language, 'ru'), p_notes, auth.uid())
  returning id into v_id;
  insert into public.invitations (phone, role, full_name, client_id, created_by)
  values (v_phone, 'client', nullif(trim(p_contact_name), ''), v_id, auth.uid());

  perform app.audit('client', v_id::text, 'create', jsonb_build_object('company', p_company, 'phone', v_phone));
  return v_id;
end $$;

create or replace function public.staff_add_client_user(p_client uuid, p_phone text, p_full_name text default null)
returns void
language plpgsql security definer set search_path = '' as $$
declare v_phone text := regexp_replace(coalesce(p_phone, ''), '\D', '', 'g');
begin
  perform app.require_role('dispatcher', 'admin');
  if v_phone !~ '^[0-9]{10,15}$' then perform app.fail('INVALID_PHONE'); end if;
  if not exists (select 1 from public.clients c where c.id = p_client) then perform app.fail('NOT_FOUND'); end if;
  if exists (select 1 from public.profiles p where p.phone = v_phone)
     or exists (select 1 from public.invitations i where i.phone = v_phone and i.accepted_at is null) then
    perform app.fail('PHONE_TAKEN');
  end if;
  insert into public.invitations (phone, role, full_name, client_id, created_by)
  values (v_phone, 'client', nullif(trim(p_full_name), ''), p_client, auth.uid());
  perform app.audit('client', p_client::text, 'add_user', jsonb_build_object('phone', v_phone));
end $$;

create or replace function public.admin_invite_staff(p_phone text, p_full_name text, p_role public.user_role)
returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_phone text := regexp_replace(coalesce(p_phone, ''), '\D', '', 'g');
  v_existing public.profiles;
begin
  perform app.require_role('admin');
  if p_role not in ('dispatcher', 'admin') then perform app.fail('VALIDATION', 'role'); end if;
  if v_phone !~ '^[0-9]{10,15}$' then perform app.fail('INVALID_PHONE'); end if;
  select * into v_existing from public.profiles where phone = v_phone;
  if v_existing.id is not null then
    if v_existing.role not in ('dispatcher', 'admin') then perform app.fail('PHONE_TAKEN'); end if;
    update public.profiles set role = p_role, full_name = coalesce(nullif(trim(p_full_name), ''), full_name)
     where id = v_existing.id;
  else
    delete from public.invitations where phone = v_phone and accepted_at is null;
    insert into public.invitations (phone, role, full_name, created_by)
    values (v_phone, p_role, nullif(trim(p_full_name), ''), auth.uid());
  end if;
  perform app.audit('staff', v_phone, 'invite', jsonb_build_object('role', p_role));
end $$;

-- A-7: publish / unpublish / cancel / reschedule
create or replace function public.staff_publish_order(p_order uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare v_o public.orders;
begin
  perform app.require_role('dispatcher', 'admin');
  select * into v_o from public.orders where id = p_order for update;
  if v_o.id is null then perform app.fail('NOT_FOUND'); end if;
  if v_o.status <> 'draft' then perform app.fail('INVALID_STATE', v_o.status::text); end if;
  if app.order_cars_count(p_order) = 0 then perform app.fail('NO_CARS'); end if;
  if v_o.loading_at <= now() then perform app.fail('LOADING_PASSED'); end if;

  perform app.mark_rpc();
  update public.orders set status = 'published', published_at = now() where id = p_order;
  perform app.unmark_rpc();
  perform app.refresh_order_status(p_order);

  insert into public.notifications (user_id, type, params)
  select dp.driver_id, 'order_published', jsonb_build_object(
           'order_id', v_o.id, 'order_number', v_o.number, 'loading_at', v_o.loading_at,
           'origin', (select l.name from public.locations l where l.id = v_o.origin_id),
           'destination', (select l.name from public.locations l where l.id = v_o.destination_id))
  from public.driver_profiles dp join public.profiles p on p.id = dp.driver_id
  where dp.verification_status = 'verified' and p.status = 'active';

  perform app.audit('order', p_order::text, 'publish');
end $$;

create or replace function public.staff_unpublish_order(p_order uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare v_o public.orders;
begin
  perform app.require_role('dispatcher', 'admin');
  select * into v_o from public.orders where id = p_order for update;
  if v_o.id is null then perform app.fail('NOT_FOUND'); end if;
  if v_o.status not in ('published', 'staffed') then perform app.fail('INVALID_STATE', v_o.status::text); end if;
  if exists (select 1 from public.bookings b where b.order_id = p_order
             and b.status in ('hold', 'on_review', 'confirmed', 'reserve', 'reserve_offered')) then
    perform app.fail('HAS_BOOKINGS');
  end if;
  perform app.mark_rpc();
  update public.orders set status = 'draft' where id = p_order;
  perform app.unmark_rpc();
  perform app.audit('order', p_order::text, 'unpublish');
end $$;

-- BR-20: company cancels => every deposit "to_refund"
create or replace function public.staff_cancel_order(p_order uuid, p_reason text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_o public.orders;
  r record;
begin
  perform app.require_role('dispatcher', 'admin');
  if coalesce(trim(p_reason), '') = '' then perform app.fail('REASON_REQUIRED'); end if;
  select * into v_o from public.orders where id = p_order for update;
  if v_o.id is null then perform app.fail('NOT_FOUND'); end if;
  if v_o.status in ('completed', 'cancelled') then perform app.fail('INVALID_STATE', v_o.status::text); end if;
  if exists (select 1 from public.trips t where t.order_id = p_order
             and t.status not in ('formed', 'to_loading', 'at_loading', 'cancelled')) then
    perform app.fail('TRIP_IN_PROGRESS');
  end if;

  perform app.mark_rpc();
  update public.orders set status = 'cancelled', cancelled_at = now(), cancel_reason = trim(p_reason) where id = p_order;
  perform app.unmark_rpc();

  for r in select b.id, b.driver_id from public.bookings b where b.order_id = p_order
           and b.status in ('hold', 'on_review', 'confirmed', 'reserve', 'reserve_offered')
  loop
    perform app.cancel_booking(r.id, 'company', trim(p_reason));
    perform app.notify(r.driver_id, 'order_cancelled', jsonb_build_object(
      'order_id', p_order, 'order_number', v_o.number, 'reason', trim(p_reason)));
  end loop;
  perform app.notify_order_client(p_order, 'order_cancelled', jsonb_build_object(
    'order_id', p_order, 'order_number', v_o.number, 'reason', trim(p_reason)));
  perform app.audit('order', p_order::text, 'cancel', jsonb_build_object('reason', p_reason));
end $$;

create or replace function public.staff_reschedule_order(p_order uuid, p_loading_at timestamptz) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_o public.orders;
  r record;
begin
  perform app.require_role('dispatcher', 'admin');
  select * into v_o from public.orders where id = p_order for update;
  if v_o.id is null then perform app.fail('NOT_FOUND'); end if;
  if v_o.status in ('completed', 'cancelled') then perform app.fail('INVALID_STATE', v_o.status::text); end if;
  if p_loading_at is null or p_loading_at <= now() then perform app.fail('VALIDATION', 'loading_at'); end if;
  if exists (select 1 from public.trips t where t.order_id = p_order and t.status not in ('formed', 'cancelled')) then
    perform app.fail('TRIP_IN_PROGRESS');
  end if;

  perform app.mark_rpc();
  update public.orders set loading_at = p_loading_at, rescheduled_at = now() where id = p_order;
  perform app.unmark_rpc();

  -- BR-20: drivers who booked before the change may cancel with a full refund
  update public.bookings set free_cancel = true
   where order_id = p_order and status in ('hold', 'on_review', 'confirmed', 'reserve_offered');

  for r in select distinct b.driver_id from public.bookings b where b.order_id = p_order
           and b.status in ('hold', 'on_review', 'confirmed', 'reserve', 'reserve_offered')
  loop
    perform app.notify(r.driver_id, 'order_rescheduled', jsonb_build_object(
      'order_id', p_order, 'order_number', v_o.number, 'loading_at', p_loading_at));
  end loop;
  perform app.notify_order_client(p_order, 'order_rescheduled', jsonb_build_object(
    'order_id', p_order, 'order_number', v_o.number, 'loading_at', p_loading_at));
  perform app.audit('order', p_order::text, 'reschedule',
                    jsonb_build_object('from', v_o.loading_at, 'to', p_loading_at));
end $$;

-- A-5: Excel import (all-or-nothing). p_cars: [{"vin": "...", "make": "...", "model": "...", "year": 2024, "color": "...", "notes": "..."}]
create or replace function public.staff_import_cars(p_order uuid, p_cars jsonb, p_dry_run boolean default false)
returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  v_o public.orders;
  v_errors jsonb := '[]'::jsonb;
  v_vins text[] := '{}';
  v_seq int;
  v_n int := 0;
  r record;
  v_year text;
begin
  perform app.require_role('dispatcher', 'admin');
  select * into v_o from public.orders where id = p_order;
  if v_o.id is null then perform app.fail('NOT_FOUND'); end if;
  if v_o.status in ('completed', 'cancelled') then perform app.fail('ORDER_CLOSED'); end if;
  if jsonb_typeof(p_cars) <> 'array' then perform app.fail('VALIDATION', 'cars'); end if;

  for r in
    select x.idx, x.e, upper(regexp_replace(coalesce(x.e ->> 'vin', ''), '\s', '', 'g')) as vin
    from jsonb_array_elements(p_cars) with ordinality as x(e, idx)
  loop
    v_n := v_n + 1;
    v_year := nullif(trim(coalesce(r.e ->> 'year', '')), '');
    if r.vin !~ '^[A-HJ-NPR-Z0-9]{17}$' then
      v_errors := v_errors || jsonb_build_object('row', r.idx, 'vin', r.vin, 'error', 'INVALID_VIN');
    elsif r.vin = any (v_vins) then
      v_errors := v_errors || jsonb_build_object('row', r.idx, 'vin', r.vin, 'error', 'DUPLICATE_IN_FILE');
    elsif exists (select 1 from public.cars c where c.order_id = p_order and c.vin = r.vin) then
      v_errors := v_errors || jsonb_build_object('row', r.idx, 'vin', r.vin, 'error', 'DUPLICATE_IN_ORDER');
    elsif v_year is not null and (v_year !~ '^\d{4}$' or v_year::int not between 1950 and 2100) then
      v_errors := v_errors || jsonb_build_object('row', r.idx, 'vin', r.vin, 'error', 'INVALID_YEAR');
    end if;
    v_vins := v_vins || r.vin;
  end loop;

  if jsonb_array_length(v_errors) > 0 or p_dry_run then
    return jsonb_build_object('ok', jsonb_array_length(v_errors) = 0, 'count', v_n, 'errors', v_errors, 'inserted', 0);
  end if;

  select coalesce(max(c.seq), 0) into v_seq from public.cars c where c.order_id = p_order;
  insert into public.cars (order_id, seq, vin, make, model, year, color, notes)
  select p_order, v_seq + x.idx::int,
         upper(regexp_replace(x.e ->> 'vin', '\s', '', 'g')),
         nullif(trim(x.e ->> 'make'), ''), nullif(trim(x.e ->> 'model'), ''),
         nullif(trim(coalesce(x.e ->> 'year', '')), '')::smallint,
         nullif(trim(x.e ->> 'color'), ''), nullif(trim(x.e ->> 'notes'), '')
  from jsonb_array_elements(p_cars) with ordinality as x(e, idx);

  perform app.audit('order', p_order::text, 'import_cars', jsonb_build_object('count', v_n));
  return jsonb_build_object('ok', true, 'count', v_n, 'errors', '[]'::jsonb, 'inserted', v_n);
end $$;

-- BR-12: confirm or reject the deposit receipt
create or replace function public.staff_review_receipt(p_booking uuid, p_approve boolean, p_reason text default null)
returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_b public.bookings;
  v_trip uuid;
begin
  perform app.require_role('dispatcher', 'admin');
  select * into v_b from public.bookings where id = p_booking for update;
  if v_b.id is null then perform app.fail('NOT_FOUND'); end if;
  if v_b.status <> 'on_review' then perform app.fail('INVALID_STATE', v_b.status::text); end if;

  if p_approve then
    update public.bookings set status = 'confirmed', reviewed_by = auth.uid(), reviewed_at = now() where id = v_b.id;
    update public.deposits set status = 'confirmed' where booking_id = v_b.id;
    insert into public.trips (order_id, booking_id, driver_id, truck_id, capacity)
    values (v_b.order_id, v_b.id, v_b.driver_id, v_b.truck_id, v_b.capacity)
    returning id into v_trip;
    insert into public.trip_events (trip_id, type, status, at, by_user)
    values (v_trip, 'status', 'formed', now(), auth.uid());
    perform app.redistribute(v_b.order_id);
    perform app.refresh_order_status(v_b.order_id);
    perform app.notify(v_b.driver_id, 'booking_confirmed', jsonb_build_object(
      'order_id', v_b.order_id, 'order_number', app.order_number(v_b.order_id), 'booking_id', v_b.id,
      'trip_id', v_trip, 'queue_no', app.queue_no(v_b.id),
      'cars', (select count(*) from public.cars c where c.trip_id = v_trip)));
  else
    if coalesce(trim(p_reason), '') = '' then perform app.fail('REASON_REQUIRED'); end if;
    update public.bookings
       set status = 'rejected', reject_reason = trim(p_reason), reviewed_by = auth.uid(), reviewed_at = now()
     where id = v_b.id;
    update public.deposits set status = 'rejected', comment = trim(p_reason) where booking_id = v_b.id;
    perform app.notify(v_b.driver_id, 'booking_rejected', jsonb_build_object(
      'order_id', v_b.order_id, 'order_number', app.order_number(v_b.order_id), 'reason', trim(p_reason)));
    perform app.capacity_changed(v_b.order_id);
  end if;
  perform app.audit('booking', p_booking::text, case when p_approve then 'confirm' else 'reject' end,
                    jsonb_build_object('reason', p_reason));
end $$;

-- BR-24: manual queue order
create or replace function public.staff_reorder_queue(p_order uuid, p_booking_ids uuid[]) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_base double precision;
begin
  perform app.require_role('dispatcher', 'admin');
  if (select array_agg(b.id order by b.id) from public.bookings b
       where b.order_id = p_order and b.status in ('on_review', 'confirmed'))
     is distinct from (select array_agg(x order by x) from unnest(p_booking_ids) x) then
    perform app.fail('INVALID_LIST');
  end if;
  select min(b.queue_sort) into v_base from public.bookings b where b.id = any (p_booking_ids);
  update public.bookings b set queue_sort = v_base + (x.idx - 1) * 0.001
    from unnest(p_booking_ids) with ordinality as x(id, idx)
   where b.id = x.id;
  perform app.redistribute(p_order);
  perform app.audit('order', p_order::text, 'reorder_queue', jsonb_build_object('bookings', p_booking_ids));
end $$;

-- BR-24: move a car to another truck. Switches the order to manual distribution.
create or replace function public.staff_move_car(p_car uuid, p_trip uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_car public.cars;
  v_cur public.trip_status;
  v_target public.trips;
begin
  perform app.require_role('dispatcher', 'admin');
  select * into v_car from public.cars where id = p_car for update;
  if v_car.id is null then perform app.fail('NOT_FOUND'); end if;
  if v_car.trip_id is not null then
    select t.status into v_cur from public.trips t where t.id = v_car.trip_id;
    if v_cur not in ('formed', 'to_loading', 'at_loading', 'cancelled') then perform app.fail('CAR_LOCKED'); end if;
  end if;

  if p_trip is null then perform app.fail('INVALID_TRIP'); end if;
  select * into v_target from public.trips where id = p_trip for update;
  if v_target.id is null or v_target.order_id <> v_car.order_id
     or v_target.status not in ('formed', 'to_loading', 'at_loading') then
    perform app.fail('INVALID_TRIP');
  end if;
  if (select count(*) from public.cars c where c.trip_id = p_trip and c.id <> p_car) >= v_target.capacity then
    perform app.fail('CAPACITY_EXCEEDED');
  end if;

  perform app.mark_rpc();
  update public.cars set trip_id = p_trip, pinned = true where id = p_car;
  update public.orders set manual_distribution = true where id = v_car.order_id;
  perform app.unmark_rpc();

  perform app.redistribute(v_car.order_id);
  perform app.audit('car', p_car::text, 'move', jsonb_build_object('from', v_car.trip_id, 'to', p_trip));
end $$;

-- Back to automatic distribution in queue order (clears manual moves of not-yet-loaded trucks).
create or replace function public.staff_reset_distribution(p_order uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform app.require_role('dispatcher', 'admin');
  if not exists (select 1 from public.orders o where o.id = p_order) then perform app.fail('NOT_FOUND'); end if;
  perform app.mark_rpc();
  update public.orders set manual_distribution = false where id = p_order;
  update public.cars c set pinned = false
    from public.trips t
   where c.trip_id = t.id and c.order_id = p_order and t.status in ('formed', 'to_loading', 'at_loading');
  perform app.unmark_rpc();
  perform app.redistribute(p_order);
  perform app.audit('order', p_order::text, 'reset_distribution');
end $$;

create or replace function public.staff_remove_booking(p_booking uuid, p_reason text) returns void
language plpgsql security definer set search_path = '' as $$
declare v_b public.bookings;
begin
  perform app.require_role('dispatcher', 'admin');
  if coalesce(trim(p_reason), '') = '' then perform app.fail('REASON_REQUIRED'); end if;
  select * into v_b from public.bookings where id = p_booking;
  if v_b.id is null then perform app.fail('NOT_FOUND'); end if;
  perform app.cancel_booking(p_booking, 'company', trim(p_reason));
  perform app.notify(v_b.driver_id, 'booking_removed', jsonb_build_object(
    'order_id', v_b.order_id, 'order_number', app.order_number(v_b.order_id), 'reason', trim(p_reason)));
  perform app.audit('booking', p_booking::text, 'remove', jsonb_build_object('reason', p_reason));
end $$;

-- BR-19: no-show => deposit forfeited
create or replace function public.staff_mark_no_show(p_trip uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare v_t public.trips;
begin
  perform app.require_role('dispatcher', 'admin');
  select * into v_t from public.trips where id = p_trip;
  if v_t.id is null then perform app.fail('NOT_FOUND'); end if;
  if v_t.status not in ('formed', 'to_loading', 'at_loading') then perform app.fail('INVALID_STATE', v_t.status::text); end if;
  perform app.cancel_booking(v_t.booking_id, 'no_show', 'no_show');
  perform app.notify(v_t.driver_id, 'no_show', jsonb_build_object(
    'order_id', v_t.order_id, 'order_number', app.order_number(v_t.order_id)));
  perform app.audit('trip', p_trip::text, 'no_show');
end $$;

-- A-11: manual status (driver's phone is broken etc.). Skips the video requirement, logged.
create or replace function public.staff_set_trip_status(p_trip uuid, p_status public.trip_status, p_note text)
returns void
language plpgsql security definer set search_path = '' as $$
declare v_t public.trips;
begin
  perform app.require_role('dispatcher', 'admin');
  if coalesce(trim(p_note), '') = '' then perform app.fail('REASON_REQUIRED'); end if;
  if p_status not in ('formed', 'to_loading', 'at_loading', 'in_transit', 'arrived', 'unloaded') then
    perform app.fail('INVALID_TRANSITION');
  end if;
  select * into v_t from public.trips where id = p_trip;
  if v_t.id is null then perform app.fail('NOT_FOUND'); end if;
  if v_t.status in ('closed', 'cancelled', 'disputed') then perform app.fail('INVALID_STATE', v_t.status::text); end if;
  perform app.apply_trip_status(p_trip, p_status, now(), null, null, true, trim(p_note));
  perform app.audit('trip', p_trip::text, 'manual_status',
                    jsonb_build_object('from', v_t.status, 'to', p_status, 'note', p_note));
end $$;

-- BR-30, BR-31
create or replace function public.staff_close_trip(p_trip uuid, p_resolution text default null) returns void
language plpgsql security definer set search_path = '' as $$
declare v_t public.trips;
begin
  perform app.require_role('dispatcher', 'admin');
  select * into v_t from public.trips where id = p_trip;
  if v_t.id is null then perform app.fail('NOT_FOUND'); end if;
  if v_t.status = 'disputed' and coalesce(trim(p_resolution), '') = '' then perform app.fail('REASON_REQUIRED'); end if;
  perform app.close_trip(p_trip, coalesce(nullif(trim(p_resolution), ''), 'closed_by_dispatcher'));
  if v_t.status = 'disputed' then
    perform app.notify_order_client(v_t.order_id, 'dispute_resolved', jsonb_build_object(
      'trip_id', p_trip, 'order_id', v_t.order_id, 'order_number', app.order_number(v_t.order_id),
      'resolution', trim(p_resolution)));
  end if;
  perform app.audit('trip', p_trip::text, 'close', jsonb_build_object('resolution', p_resolution));
end $$;

create or replace function public.staff_set_trip_rate(p_trip uuid, p_amount numeric) returns void
language plpgsql security definer set search_path = '' as $$
declare v_t public.trips;
begin
  perform app.require_role('dispatcher', 'admin');
  select * into v_t from public.trips where id = p_trip;
  if v_t.id is null then perform app.fail('NOT_FOUND'); end if;
  if v_t.status in ('closed', 'cancelled') then perform app.fail('INVALID_STATE', v_t.status::text); end if;
  if p_amount is not null and p_amount < 0 then perform app.fail('VALIDATION', 'amount'); end if;
  update public.trips set rate_override = p_amount where id = p_trip;
  perform app.audit('trip', p_trip::text, 'set_rate', jsonb_build_object('from', v_t.rate_override, 'to', p_amount));
end $$;

create or replace function public.staff_mark_deposit_refunded(p_deposit uuid, p_comment text default null)
returns void
language plpgsql security definer set search_path = '' as $$
declare v_d public.deposits;
begin
  perform app.require_role('dispatcher', 'admin');
  select * into v_d from public.deposits where id = p_deposit for update;
  if v_d.id is null then perform app.fail('NOT_FOUND'); end if;
  if v_d.status <> 'to_refund' then perform app.fail('INVALID_STATE', v_d.status::text); end if;
  update public.deposits
     set status = 'refunded', refunded_at = now(), refunded_by = auth.uid(), comment = nullif(trim(p_comment), '')
   where id = p_deposit;
  perform app.notify(v_d.driver_id, 'deposit_refunded', jsonb_build_object(
    'order_id', v_d.order_id, 'order_number', app.order_number(v_d.order_id), 'amount', v_d.amount));
  perform app.audit('deposit', p_deposit::text, 'refunded', jsonb_build_object('comment', p_comment));
end $$;

create or replace function public.staff_mark_payout_paid(p_payout uuid, p_comment text default null) returns void
language plpgsql security definer set search_path = '' as $$
declare v_p public.payouts;
begin
  perform app.require_role('dispatcher', 'admin');
  select * into v_p from public.payouts where id = p_payout for update;
  if v_p.id is null then perform app.fail('NOT_FOUND'); end if;
  if v_p.status <> 'to_pay' then perform app.fail('INVALID_STATE', v_p.status::text); end if;
  update public.payouts set status = 'paid', paid_at = now(), paid_by = auth.uid(), comment = nullif(trim(p_comment), '')
   where id = p_payout;
  perform app.notify(v_p.driver_id, 'payout_paid', jsonb_build_object(
    'trip_id', v_p.trip_id, 'order_number',
    (select o.number from public.trips t join public.orders o on o.id = t.order_id where t.id = v_p.trip_id),
    'amount', v_p.total));
  perform app.audit('payout', p_payout::text, 'paid', jsonb_build_object('comment', p_comment));
end $$;

-- A-15 / section 6.5: data for the PDF report
create or replace function public.staff_trip_report(p_trip uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  v_t public.trips;
  v jsonb;
begin
  perform app.require_role('dispatcher', 'admin');
  select * into v_t from public.trips where id = p_trip;
  if v_t.id is null then perform app.fail('NOT_FOUND'); end if;

  select jsonb_build_object(
    'trip', to_jsonb(v_t) || jsonb_build_object('rate', app.trip_rate(v_t.id), 'queue_no', app.queue_no(v_t.booking_id)),
    'order', (select to_jsonb(o) || jsonb_build_object('origin_name', lo.name, 'destination_name', ld.name,
                                                       'origin_country', lo.country_code, 'destination_country', ld.country_code)
              from public.orders o join public.locations lo on lo.id = o.origin_id
              join public.locations ld on ld.id = o.destination_id where o.id = v_t.order_id),
    'client', (select jsonb_build_object('company_name', c.company_name, 'contact_name', c.contact_name, 'phone', c.phone)
               from public.orders o join public.clients c on c.id = o.client_id where o.id = v_t.order_id),
    'driver', (select jsonb_build_object('full_name', p.full_name, 'phone', p.phone, 'citizenship', dp.citizenship)
               from public.profiles p left join public.driver_profiles dp on dp.driver_id = p.id where p.id = v_t.driver_id),
    'truck', (select to_jsonb(tr) from public.trucks tr where tr.id = v_t.truck_id),
    'cars', coalesce((select jsonb_agg(jsonb_build_object('seq', c.seq, 'vin', c.vin, 'make', c.make, 'model', c.model,
                                                          'year', c.year, 'color', c.color) order by c.seq)
                      from public.cars c where c.trip_id = v_t.id), '[]'::jsonb),
    'events', coalesce((select jsonb_agg(jsonb_build_object('type', e.type, 'status', e.status, 'country', e.country_code,
                                                            'at', e.at, 'lat', e.lat, 'lon', e.lon, 'note', e.note) order by e.at, e.id)
                        from public.trip_events e where e.trip_id = v_t.id), '[]'::jsonb),
    'media', coalesce((select jsonb_agg(jsonb_build_object('kind', m.kind, 'path', m.storage_path, 'recorded_at', m.recorded_at,
                                                           'lat', m.lat, 'lon', m.lon, 'duration_s', m.duration_s) order by m.recorded_at)
                       from public.trip_media m where m.trip_id = v_t.id), '[]'::jsonb),
    'deposit', (select to_jsonb(d) from public.deposits d where d.booking_id = v_t.booking_id),
    'payout', (select to_jsonb(py) from public.payouts py where py.trip_id = v_t.id),
    'track', public.trip_track(v_t.id, 300)
  ) into v;
  return v;
end $$;

create or replace function public.staff_order_report(p_order uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare v jsonb;
begin
  perform app.require_role('dispatcher', 'admin');
  if not exists (select 1 from public.orders o where o.id = p_order) then perform app.fail('NOT_FOUND'); end if;
  select jsonb_build_object(
    'order', (select to_jsonb(o) || jsonb_build_object('origin_name', lo.name, 'destination_name', ld.name,
                                                       'cars_count', app.order_cars_count(o.id))
              from public.orders o join public.locations lo on lo.id = o.origin_id
              join public.locations ld on ld.id = o.destination_id where o.id = p_order),
    'client', (select jsonb_build_object('company_name', c.company_name, 'contact_name', c.contact_name, 'phone', c.phone)
               from public.orders o join public.clients c on c.id = o.client_id where o.id = p_order),
    'trips', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', t.id, 'queue_no', app.queue_no(t.booking_id), 'status', t.status,
               'driver_name', p.full_name, 'driver_phone', p.phone, 'plate', tr.tractor_plate,
               'cars', (select count(*) from public.cars c where c.trip_id = t.id),
               'loaded_at', t.loaded_at, 'unloaded_at', t.unloaded_at, 'client_decision', t.client_decision,
               'rate', app.trip_rate(t.id),
               'payout_status', (select py.status from public.payouts py where py.trip_id = t.id))
             order by app.queue_no(t.booking_id))
      from public.trips t left join public.profiles p on p.id = t.driver_id
      left join public.trucks tr on tr.id = t.truck_id
      where t.order_id = p_order and t.status <> 'cancelled'), '[]'::jsonb),
    'unassigned_cars', (select count(*) from public.cars c where c.order_id = p_order and c.trip_id is null)
  ) into v;
  return v;
end $$;

-- -----------------------------------------------------------------------------
-- Function privileges: nothing for anon; RPC for authenticated
-- -----------------------------------------------------------------------------
revoke execute on all functions in schema public from public, anon;
grant execute on all functions in schema public to authenticated, service_role;
revoke execute on function public.hook_send_sms_dev(jsonb) from authenticated, service_role;
grant execute on function public.hook_send_sms_dev(jsonb) to supabase_auth_admin;
