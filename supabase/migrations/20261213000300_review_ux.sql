-- backward_compatible: true
-- Review of December 2026, conveniences that need the database (docs: KVIN «ревизия и план развития»):
--   P-1 «Входящие»: everything that waits for a dispatcher in one list (staff_inbox)
--   P-5 / C-4 alerts: no GPS for 2 h, standing for 6 h, not on the way 2 h before loading; client hears
--        that a truck was found and that the trip is standing
--   P-7 payouts marked as paid in one go (staff_mark_payouts)
--   P-8 short notes to a trip for staff (trip_notes)
--   C-2 approximate arrival time (trip_eta)
--   C-5 PDF report data for the client, without money (client_trip_report)
-- Only new tables, columns, functions and settings: old app builds keep working.

insert into public.settings (key, value) values
  ('alert_no_gps_hours', '2'),
  ('alert_standing_hours', '6'),
  ('alert_not_departed_hours', '2'),
  ('trip_eta_enabled', '0')  -- C-2 arrival time for the client: off until the customer decides (not in the TZ)
on conflict (key) do nothing;

-- Last sign of life of a trip: its last GPS point, otherwise its last event (status, border), otherwise its creation.
-- Not updated_at: writing an alert mark touches updated_at and would re-arm the alert every run.
create or replace function app.trip_last_sign(p_trip uuid) returns timestamptz
language sql stable security definer set search_path = '' as $$
  select coalesce(t.last_point_at, (select max(e.at) from public.trip_events e where e.trip_id = t.id), t.created_at)
  from public.trips t where t.id = p_trip
$$;

-- =============================================================================
-- P-1. Inbox: one list of what waits for staff, newest problems first
-- =============================================================================
create or replace function public.staff_inbox() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  v jsonb;
  v_no_gps interval := make_interval(mins => (app.setting_num('alert_no_gps_hours', 2) * 60)::int);
begin
  perform app.require_role('dispatcher', 'admin');
  with items as (
    -- deposit receipts to check (both order modes)
    select 'receipt' as kind, coalesce(b.receipt_uploaded_at, b.updated_at) as at,
           b.id as booking_id, b.order_id, null::uuid as trip_id, b.driver_id,
           o.number as order_number, p.full_name as name, null::text as plate, null::text as detail
    from public.bookings b join public.orders o on o.id = b.order_id join public.profiles p on p.id = b.driver_id
    where b.status = 'on_review'
    union all
    -- drivers whose documents wait for verification
    select 'driver_docs', dp.updated_at, null, null, null, dp.driver_id, null, p.full_name, null, null
    from public.driver_profiles dp join public.profiles p on p.id = dp.driver_id
    where dp.verification_status = 'pending' and p.status = 'active'
    union all
    -- drivers who refused after paying the deposit (last 3 days)
    select 'refused', d.updated_at, d.booking_id, d.order_id, null, d.driver_id, o.number, p.full_name, null, null
    from public.deposits d join public.orders o on o.id = d.order_id join public.profiles p on p.id = d.driver_id
    where d.status = 'forfeited' and d.updated_at > now() - interval '3 days'
    union all
    -- deposits to return to the driver
    select 'refund', d.updated_at, d.booking_id, d.order_id, null, d.driver_id, o.number, p.full_name, null, null
    from public.deposits d join public.orders o on o.id = d.order_id join public.profiles p on p.id = d.driver_id
    where d.status = 'to_refund'
    union all
    -- disputes opened by clients
    select 'dispute', t.decided_at, null, t.order_id, t.id, t.driver_id, o.number, p.full_name, app.trip_plate(t.id),
           t.client_comment
    from public.trips t join public.orders o on o.id = t.order_id join public.profiles p on p.id = t.driver_id
    where t.status = 'disputed'
    union all
    -- trips on the road without GPS
    select 'no_gps', app.trip_last_sign(t.id), null, t.order_id, t.id, t.driver_id, o.number,
           p.full_name, app.trip_plate(t.id), null
    from public.trips t join public.orders o on o.id = t.order_id join public.profiles p on p.id = t.driver_id
    where t.status in ('to_loading', 'at_loading', 'in_transit', 'arrived')
      and app.trip_last_sign(t.id) < now() - v_no_gps
    union all
    -- review S-7: suspicious GPS
    select 'gps_suspect', t.gps_suspect_at, null, t.order_id, t.id, t.driver_id, o.number, p.full_name,
           app.trip_plate(t.id), t.gps_suspect_reason
    from public.trips t join public.orders o on o.id = t.order_id join public.profiles p on p.id = t.driver_id
    where t.gps_suspect_at is not null and t.status not in ('closed', 'cancelled')
  )
  select coalesce(jsonb_agg(to_jsonb(i) order by i.at desc nulls last), '[]'::jsonb) into v from items i;
  return v;
end $$;

-- =============================================================================
-- P-5 / C-4. Trip alerts (pg_cron every 10 minutes); each alert once per episode
-- =============================================================================
alter table public.trips
  add column alert_no_gps_at timestamptz,
  add column alert_standing_at timestamptz,
  add column alert_not_departed_at timestamptz;

-- Standing: the last point is fresh, and every point of the last N hours is within 1 km of where the truck was
-- N hours ago. Border queues count too: staff decide whether to call.
create or replace function app.trip_standing(p_trip uuid, p_hours numeric) returns boolean
language sql stable security definer set search_path = '' as $$
  with ref as (
    select lp.recorded_at, lp.lat, lp.lon from public.location_points lp
    where lp.trip_id = p_trip and lp.recorded_at <= now() - make_interval(mins => (p_hours * 60)::int)
    order by lp.recorded_at desc limit 1
  )
  select exists (select 1 from ref)
     and exists (select 1 from public.location_points lp where lp.trip_id = p_trip and lp.recorded_at > now() - interval '1 hour')
     and not exists (
       select 1 from public.location_points lp, ref
       where lp.trip_id = p_trip and lp.recorded_at > ref.recorded_at
         and app.km_between(ref.lat, ref.lon, lp.lat, lp.lon) > 1)
$$;

create or replace function app.trip_alerts() returns void
language plpgsql security definer set search_path = '' as $$
declare
  r record;
  v_no_gps interval := make_interval(mins => (app.setting_num('alert_no_gps_hours', 2) * 60)::int);
  v_stand numeric := app.setting_num('alert_standing_hours', 6);
  v_depart interval := make_interval(mins => (app.setting_num('alert_not_departed_hours', 2) * 60)::int);
  v_params jsonb;
begin
  -- no GPS: alert once; the mark clears as soon as points come again
  update public.trips set alert_no_gps_at = null
   where alert_no_gps_at is not null and app.trip_last_sign(id) >= now() - v_no_gps;
  for r in
    update public.trips t set alert_no_gps_at = now()
     where t.status in ('to_loading', 'at_loading', 'in_transit', 'arrived') and t.alert_no_gps_at is null
       and app.trip_last_sign(t.id) < now() - v_no_gps
    returning t.id, t.order_id, t.last_point_at
  loop
    perform app.notify_owner(r.order_id, 'trip_no_gps', jsonb_build_object(
      'trip_id', r.id, 'order_id', r.order_id, 'order_number', app.order_number(r.order_id),
      'plate', app.trip_plate(r.id), 'hours', app.setting_num('alert_no_gps_hours', 2)));
  end loop;

  -- standing on the road: staff and the client hear once; again only after the truck moved
  for r in select t.id, t.order_id, t.alert_standing_at from public.trips t where t.status = 'in_transit' loop
    if app.trip_standing(r.id, v_stand) then
      if r.alert_standing_at is null then
        update public.trips set alert_standing_at = now() where id = r.id;
        v_params := jsonb_build_object('trip_id', r.id, 'order_id', r.order_id,
          'order_number', app.order_number(r.order_id), 'plate', app.trip_plate(r.id), 'hours', v_stand);
        perform app.notify_owner(r.order_id, 'trip_standing', v_params);
        perform app.notify_order_client(r.order_id, 'trip_standing', v_params);
      end if;
    elsif r.alert_standing_at is not null then
      update public.trips set alert_standing_at = null where id = r.id;
    end if;
  end loop;

  -- loading is close and the truck has not started the trip
  for r in
    update public.trips t set alert_not_departed_at = now()
      from public.orders o
     where o.id = t.order_id and t.status = 'formed' and t.alert_not_departed_at is null
       and o.loading_at between now() and now() + v_depart
    returning t.id, t.order_id, o.loading_at
  loop
    perform app.notify_owner(r.order_id, 'trip_not_departed', jsonb_build_object(
      'trip_id', r.id, 'order_id', r.order_id, 'order_number', app.order_number(r.order_id),
      'plate', app.trip_plate(r.id), 'loading_at', r.loading_at));
  end loop;
end $$;

select cron.schedule('avtovoz-alerts', '*/10 * * * *', 'select app.trip_alerts()');

-- C-4: the client hears that a truck took the order (the plate; driver contacts follow the existing rule)
create or replace function app.trip_found_notify() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  perform app.notify_order_client(new.order_id, 'trip_driver_found', jsonb_build_object(
    'trip_id', new.id, 'order_id', new.order_id, 'order_number', app.order_number(new.order_id),
    'plate', coalesce(app.trip_plate(new.id), '')));
  return new;
end $$;
create trigger trip_found_notify after insert on public.trips
  for each row execute function app.trip_found_notify();

-- =============================================================================
-- P-7. Payouts in one go (works with money on and off)
-- =============================================================================
create or replace function public.staff_mark_payouts(p_payouts uuid[], p_comment text default null) returns int
language plpgsql security definer set search_path = '' as $$
declare
  v_id uuid;
  v_n int := 0;
begin
  perform app.require_role('dispatcher', 'admin');
  if p_payouts is null or cardinality(p_payouts) = 0 then perform app.fail('VALIDATION', 'payouts'); end if;
  if cardinality(p_payouts) > 200 then perform app.fail('VALIDATION', 'too_many'); end if;
  -- A stale list (another dispatcher already paid some): skip what is no longer to pay, count what was marked.
  -- Rows are locked first; one another dispatcher is paying right now is skipped, not waited for.
  foreach v_id in array (select coalesce(array_agg(s.id), '{}') from (
                           select p.id from public.payouts p
                            where p.id = any (p_payouts) and p.status = 'to_pay'
                            order by p.id for update skip locked) s) loop
    if app.prices_enabled() then
      perform public.staff_mark_payout_paid(v_id, p_comment);
    else
      perform public.staff_mark_payout_settled(v_id, p_comment);
    end if;
    v_n := v_n + 1;
  end loop;
  return v_n;
end $$;

-- =============================================================================
-- P-8. Notes to a trip (staff only: calls, agreements with the driver)
-- =============================================================================
create table public.trip_notes (
  id         uuid primary key default gen_random_uuid(),
  trip_id    uuid not null references public.trips (id) on delete cascade,
  author_id  uuid references public.profiles (id) on delete set null,
  body       text not null check (length(trim(body)) between 1 and 2000),
  created_at timestamptz not null default now()
);
create index trip_notes_trip_idx on public.trip_notes (trip_id, created_at);
alter table public.trip_notes enable row level security;
create policy trip_notes_staff_select on public.trip_notes for select to authenticated using (app.is_staff());
revoke all on public.trip_notes from anon, authenticated;
grant select on public.trip_notes to authenticated;  -- writes only through staff_add_trip_note

create or replace function public.staff_add_trip_note(p_trip uuid, p_body text) returns uuid
language plpgsql security definer set search_path = '' as $$
declare v_id uuid;
begin
  perform app.require_role('dispatcher', 'admin');
  if not exists (select 1 from public.trips where id = p_trip) then perform app.fail('NOT_FOUND'); end if;
  if length(trim(coalesce(p_body, ''))) not between 1 and 2000 then perform app.fail('VALIDATION', 'body'); end if;
  insert into public.trip_notes (trip_id, author_id, body) values (p_trip, auth.uid(), trim(p_body)) returning id into v_id;
  return v_id;
end $$;

-- =============================================================================
-- C-2. Approximate arrival: straight line to the destination × 1.25, at the truck's speed of the last 12 hours
-- (25…70 km/h, 50 when unknown). Shown with the word «примерно».
-- =============================================================================
create or replace function public.trip_eta(p_trip uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  v_t public.trips;
  v_dest public.locations;
  v_km numeric;
  v_hours numeric;
  v_kmh numeric;
  v_from timestamptz;
begin
  if not app.can_view_trip(p_trip) then perform app.fail('NOT_FOUND'); end if;
  select * into v_t from public.trips where id = p_trip;
  if app.setting_num('trip_eta_enabled', 0) = 0 or v_t.status <> 'in_transit' or v_t.last_lat is null then return null; end if;
  select l.* into v_dest from public.orders o join public.locations l on l.id = o.destination_id where o.id = v_t.order_id;
  v_km := round((app.km_between(v_t.last_lat, v_t.last_lon, v_dest.lat, v_dest.lon) * 1.25)::numeric);

  with pts as (
    select lp.recorded_at, lp.lat, lp.lon,
           lag(lp.lat) over w as plat, lag(lp.lon) over w as plon
    from public.location_points lp
    where lp.trip_id = p_trip and lp.recorded_at > coalesce(v_t.last_point_at, now()) - interval '12 hours'
    window w as (order by lp.recorded_at)
  )
  select sum(app.km_between(plat, plon, lat, lon)), min(recorded_at)
    into v_hours, v_from from pts where plat is not null;   -- v_hours holds km here
  if v_from is not null and v_t.last_point_at > v_from + interval '1 hour' then
    v_kmh := v_hours / (extract(epoch from v_t.last_point_at - v_from) / 3600);
  end if;
  v_kmh := least(70, greatest(25, coalesce(v_kmh, 50)));
  return jsonb_build_object(
    'eta', coalesce(v_t.last_point_at, now()) + make_interval(mins => (v_km / v_kmh * 60)::int),
    'km_left', v_km, 'kmh', round(v_kmh));
end $$;

-- =============================================================================
-- C-5. Trip report for the client: track, statuses, borders, photos and videos; no money, no queue,
-- driver contacts only when the client may already see them (app.trip_driver_phone)
-- =============================================================================
create or replace function public.client_trip_report(p_trip uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  v_t public.trips;
  v jsonb;
begin
  perform app.require_role('client');
  select t.* into v_t from public.trips t join public.orders o on o.id = t.order_id
   where t.id = p_trip and o.client_id = app.current_client_id();
  if v_t.id is null then perform app.fail('NOT_FOUND'); end if;

  select jsonb_build_object(
    'prices_enabled', false,
    'for_client', true,
    'trip', jsonb_build_object('id', v_t.id, 'status', v_t.status, 'planned_qty', v_t.planned_qty,
              'loaded_qty', v_t.loaded_qty, 'seal_no', v_t.seal_no, 'client_decision', v_t.client_decision,
              'client_comment', v_t.client_comment, 'dispute_resolution', v_t.dispute_resolution,
              'loaded_at', v_t.loaded_at, 'unloaded_at', v_t.unloaded_at),
    'order', (select jsonb_build_object('id', o.id, 'number', o.number, 'loading_at', o.loading_at,
                       'cargo_kind', o.cargo_kind, 'unit', o.unit, 'cargo_name', o.cargo_name, 'quantity', o.quantity,
                       'dangerous', o.dangerous, 'temp_min', o.temp_min, 'temp_max', o.temp_max,
                       'origin_name', lo.name, 'destination_name', ld.name)
              from public.orders o join public.locations lo on lo.id = o.origin_id
              join public.locations ld on ld.id = o.destination_id where o.id = v_t.order_id),
    'client', (select jsonb_build_object('company_name', c.company_name, 'contact_name', c.contact_name, 'phone', c.phone)
               from public.orders o join public.clients c on c.id = o.client_id where o.id = v_t.order_id),
    'driver', jsonb_build_object('full_name', app.trip_driver_name(v_t.id), 'phone', app.trip_driver_phone(v_t.id)),
    'truck', (select jsonb_build_object('tractor_plate', tr.tractor_plate, 'trailer_plate', tr.trailer_plate,
                       'body_name', bt.name)
              from public.trucks tr left join public.body_types bt on bt.id = tr.body_type_id where tr.id = v_t.truck_id),
    'cars', coalesce((select jsonb_agg(jsonb_build_object('seq', c.seq, 'vin', c.vin, 'make', c.make, 'model', c.model,
                                                          'year', c.year, 'color', c.color) order by c.seq)
                      from public.cars c where c.trip_id = v_t.id), '[]'::jsonb),
    'events', coalesce((select jsonb_agg(jsonb_build_object('type', e.type, 'status', e.status, 'country', e.country_code,
                                                            'at', e.at, 'lat', e.lat, 'lon', e.lon) order by e.at, e.id)
                        from public.trip_events e where e.trip_id = v_t.id), '[]'::jsonb),
    'media', coalesce((select jsonb_agg(jsonb_build_object('kind', m.kind, 'path', m.storage_path, 'recorded_at', m.recorded_at,
                                                           'lat', m.lat, 'lon', m.lon) order by m.recorded_at)
                       from public.trip_media m where m.trip_id = v_t.id), '[]'::jsonb),
    'track', public.trip_track(v_t.id, 300)
  ) into v;
  return v;
end $$;

-- grants: signed-in users call the RPCs (each checks the role); helpers stay internal
revoke execute on function public.staff_inbox(), public.staff_mark_payouts(uuid[], text),
  public.staff_add_trip_note(uuid, text), public.trip_eta(uuid), public.client_trip_report(uuid) from public, anon;
grant execute on function public.staff_inbox(), public.staff_mark_payouts(uuid[], text),
  public.staff_add_trip_note(uuid, text), public.trip_eta(uuid), public.client_trip_report(uuid)
  to authenticated, service_role;
revoke execute on function app.trip_last_sign(uuid) from public, anon, authenticated;
revoke execute on function app.trip_alerts(), app.trip_found_notify(), app.trip_standing(uuid, numeric)
  from public, anon, authenticated;
