-- =============================================================================
-- Bugs from docs/GRILL_REVIEW.md
--   B-1  approved driver documents could be overwritten in Storage
--   B-2  reserve offer could outlive the loading time
--   B-3  a confirmed truck could silently end up with 0 cars
--   B-4  clients could read money fields (rate per car, deposit, trip rate, notes) through the API:
--        the customer does not want clients to see prices / the company's markup
-- =============================================================================

-- -----------------------------------------------------------------------------
-- B-1: document files are immutable. A new version = a new file + driver_submit_document
-- (which resets the review status to "pending").
-- -----------------------------------------------------------------------------
drop policy if exists driver_docs_update on storage.objects;

-- -----------------------------------------------------------------------------
-- B-2: BR-16 (rev.) the offer expires at min(now + reserve_offer_hours, loading - 1 h);
-- with less than 1 h before loading nobody is offered the place, the dispatcher is told.
-- -----------------------------------------------------------------------------
create or replace function app.offer_reserve(p_order uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_order public.orders;
  v_free int;
  v_hours numeric := app.setting_num('reserve_offer_hours', 3);
  v_deadline timestamptz;
  r public.bookings;
begin
  select * into v_order from public.orders o where o.id = p_order for update;
  if v_order.id is null or v_order.status not in ('published', 'staffed', 'in_progress') or v_order.loading_at <= now() then
    perform app.refresh_order_status(p_order);
    return;
  end if;

  v_deadline := least(now() + make_interval(mins => (v_hours * 60)::int), v_order.loading_at - interval '1 hour');

  loop
    v_free := app.order_free_capacity(p_order);
    exit when v_free <= 0;

    select * into r from public.bookings b
     where b.order_id = p_order and b.status = 'reserve'
     order by b.reserve_sort, b.created_at limit 1
     for update;

    if r.id is null or v_deadline <= now() then
      perform app.notify_staff('slot_free', jsonb_build_object(
        'order_id', p_order, 'order_number', v_order.number, 'free', v_free));
      exit;
    end if;

    update public.bookings b
       set status = 'reserve_offered',
           offer_expires_at = v_deadline,
           capacity = coalesce((select t.capacity_cars from public.trucks t where t.id = r.truck_id), r.capacity)
     where b.id = r.id;

    perform app.notify(r.driver_id, 'reserve_offer', jsonb_build_object(
      'order_id', p_order, 'order_number', v_order.number, 'booking_id', r.id, 'expires_at', v_deadline));
  end loop;

  perform app.refresh_order_status(p_order);
end $$;

-- -----------------------------------------------------------------------------
-- B-3: tell the dispatcher about confirmed trucks that have no cars left
-- (after cars were deleted or moved). The dispatcher then removes the booking with a full refund.
-- -----------------------------------------------------------------------------
create or replace function app.check_empty_trips(p_order uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare r record;
begin
  for r in
    select t.id, tr.tractor_plate from public.trips t
    left join public.trucks tr on tr.id = t.truck_id
    where t.order_id = p_order and t.status in ('formed', 'to_loading', 'at_loading')
      and not exists (select 1 from public.cars c where c.trip_id = t.id)
  loop
    perform app.notify_staff('trip_without_cars', jsonb_build_object(
      'order_id', p_order, 'order_number', app.order_number(p_order), 'trip_id', r.id, 'plate', r.tractor_plate));
  end loop;
end $$;

create or replace function app.cars_after_change() returns trigger
language plpgsql security definer set search_path = '' as $$
declare r record;
begin
  if tg_op = 'INSERT' then
    for r in select distinct n.order_id from new_rows n loop
      perform app.capacity_changed(r.order_id);
    end loop;
  else
    for r in select distinct o.order_id from old_rows o loop
      perform app.capacity_changed(r.order_id);
      perform app.check_empty_trips(r.order_id);
    end loop;
  end if;
  return null;
end $$;

-- moving a car away can also leave a truck empty (manual distribution)
create or replace function app.after_car_move() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if old.trip_id is not null and new.trip_id is distinct from old.trip_id and new.pinned then
    perform app.check_empty_trips(new.order_id);
  end if;
  return null;
end $$;
create trigger cars_after_move after update of trip_id on public.cars
  for each row execute function app.after_car_move();

-- dashboard: + empty_trips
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
    'empty_trips', (select count(*) from public.trips t
                    where t.status in ('formed', 'to_loading', 'at_loading')
                      and not exists (select 1 from public.cars c where c.trip_id = t.id)),
    'open_orders', (select count(*) from public.orders where status in ('published', 'staffed', 'in_progress')));
end $$;

-- -----------------------------------------------------------------------------
-- B-4: money is never readable by clients.
-- All signed-in users share the Postgres role "authenticated", so the money columns are
-- removed from its table privileges and served through masking views / SECURITY DEFINER RPC.
-- -----------------------------------------------------------------------------
revoke select on public.orders from authenticated;
grant select (id, number, client_id, origin_id, destination_id, transit_countries, loading_at, currency, status,
              created_by, created_at, updated_at, published_at, cancelled_at, cancel_reason, rescheduled_at,
              manual_distribution)
  on public.orders to authenticated;   -- NOT: rate_per_car, deposit_amount, notes

revoke select on public.trips from authenticated;
grant select (id, order_id, booking_id, driver_id, truck_id, capacity, status, client_decision, client_comment,
              decided_at, decided_by, dispute_resolution, closed_at, closed_by, cancel_reason, loaded_at, unloaded_at,
              last_lat, last_lon, last_point_at, last_battery, created_at, updated_at)
  on public.trips to authenticated;    -- NOT: rate_override

-- orders are not streamed (nothing subscribes; avoids sending rows over Realtime)
do $$
begin
  if exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and tablename = 'orders') then
    alter publication supabase_realtime drop table public.orders;
  end if;
end $$;

-- v_orders: owner's rights + explicit row filter; money only for staff and drivers, notes only for staff
drop view public.v_orders;
create view public.v_orders as
select o.id, o.number, o.client_id, o.origin_id, o.destination_id, o.transit_countries, o.loading_at,
       case when app.is_staff() or app.current_role() = 'driver' then o.rate_per_car end as rate_per_car,
       case when app.is_staff() or app.current_role() = 'driver' then o.deposit_amount end as deposit_amount,
       o.currency, o.status,
       case when app.is_staff() then o.notes end as notes,
       o.created_by, o.created_at, o.updated_at, o.published_at, o.cancelled_at, o.cancel_reason, o.rescheduled_at,
       o.manual_distribution,
       lo.name as origin_name, lo.country_code as origin_country,
       ld.name as destination_name, ld.country_code as destination_country,
       case when app.is_staff() or o.client_id = app.current_client_id() then c.company_name end as client_name,
       app.order_cars_count(o.id) as cars_count,
       app.order_free_capacity(o.id) as free_capacity,
       (select count(*) from public.trips t where t.order_id = o.id and t.status <> 'cancelled')::int as trips_count,
       (select count(*) from public.trips t where t.order_id = o.id and t.status = 'closed')::int as trips_closed,
       case when app.is_staff() then
         (select count(*) from public.bookings b where b.order_id = o.id and b.status = 'on_review')::int end as receipts_pending,
       (select count(*) from public.bookings b where b.order_id = o.id and b.status = 'reserve')::int as reserve_count
from public.orders o
join public.locations lo on lo.id = o.origin_id
join public.locations ld on ld.id = o.destination_id
left join public.clients c on c.id = o.client_id
where app.can_view_order(o.id);

-- v_trips without trips.rate_override (the effective rate is shown to staff and the trip's driver only)
drop view public.v_trips;
create view public.v_trips with (security_invoker = true) as
select t.id, t.order_id, t.booking_id, t.driver_id, t.truck_id, t.capacity, t.status, t.client_decision,
       t.client_comment, t.decided_at, t.decided_by, t.dispute_resolution, t.closed_at, t.closed_by, t.cancel_reason,
       t.loaded_at, t.unloaded_at, t.last_lat, t.last_lon, t.last_point_at, t.last_battery, t.created_at, t.updated_at,
       o.number as order_number, o.client_id, o.loading_at, o.currency,
       o.origin_id, o.destination_id, o.transit_countries,
       lo.name as origin_name, ld.name as destination_name,
       p.full_name as driver_name, p.phone as driver_phone,
       tr.tractor_plate, tr.trailer_plate, tr.model as truck_model,
       (select count(*) from public.cars c where c.trip_id = t.id)::int as cars_count,
       case when app.is_staff() or t.driver_id = auth.uid() then app.trip_rate(t.id) end as rate,
       app.queue_no(t.booking_id) as queue_no
from public.trips t
join public.orders o on o.id = t.order_id
join public.locations lo on lo.id = o.origin_id
join public.locations ld on ld.id = o.destination_id
left join public.profiles p on p.id = t.driver_id
left join public.trucks tr on tr.id = t.truck_id;

grant select on public.v_orders, public.v_trips to authenticated;
revoke all on public.v_orders, public.v_trips from anon;
