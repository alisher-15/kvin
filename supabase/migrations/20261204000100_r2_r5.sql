-- =============================================================================
-- GRILL_REVIEW R-2 … R-5
--   R-2  deduction when a dispute is closed (BR-21 / BR-32 rev.)
--   R-3  driver's phone reaches the client only from "Arrived" on (BR-33), enforced in the DB
--   R-4  one more booking while a trip is on the road (BR-14 rev.)
--   R-5  account deletion on request (BR-34, App Store 5.1.1(v))
-- Customer-dependent choices are settings:
--   driver_phone_from_status  trip status from which the client sees the phone ("arrived";
--                             "formed" = always, "never" = never)
-- =============================================================================

insert into public.settings (key, value) values
  ('driver_phone_from_status', '"arrived"')
on conflict (key) do nothing;

-- Order of trip statuses (for "from status X on" comparisons). Cancelled is outside the order.
create or replace function app.trip_status_rank(p public.trip_status) returns int
language sql immutable as $$
  select array_position(array['formed', 'to_loading', 'at_loading', 'in_transit', 'arrived', 'unloaded',
                               'disputed', 'closed']::public.trip_status[], p)
$$;

-- =============================================================================
-- R-3. Driver's phone for the client
-- =============================================================================
-- The client no longer reads driver profile rows at all (the whole row carried the phone).
-- Name and phone reach the client only through v_trips, computed by the functions below.
drop policy profiles_read on public.profiles;
create policy profiles_read on public.profiles for select to authenticated
  using (id = auth.uid() or app.is_staff());

create or replace function app.try_trip_status(p text) returns public.trip_status
language plpgsql immutable as $$
begin
  return p::public.trip_status;
exception when others then
  return null;
end $$;

create or replace function app.client_sees_phone(p_status public.trip_status) returns boolean
language sql stable security definer set search_path = '' as $$
  select case
           when p_status = 'cancelled' then false
           when s.v = 'never' then false
           else app.trip_status_rank(p_status) >= coalesce(app.trip_status_rank(app.try_trip_status(s.v)),
                                                           app.trip_status_rank('arrived'))
         end
  from (select coalesce((select st.value #>> '{}' from public.settings st where st.key = 'driver_phone_from_status'),
                        'arrived') as v) s
$$;

create or replace function app.trip_driver_name(p_trip uuid) returns text
language sql stable security definer set search_path = '' as $$
  select p.full_name from public.trips t join public.profiles p on p.id = t.driver_id
  where t.id = p_trip and app.can_view_trip(p_trip)
$$;

create or replace function app.trip_driver_phone(p_trip uuid) returns text
language sql stable security definer set search_path = '' as $$
  select p.phone from public.trips t join public.profiles p on p.id = t.driver_id
  where t.id = p_trip
    and (app.is_staff() or t.driver_id = auth.uid()
         or (app.can_view_trip(p_trip) and app.client_sees_phone(t.status)))
$$;

grant execute on function app.trip_status_rank(public.trip_status), app.try_trip_status(text),
  app.client_sees_phone(public.trip_status), app.trip_driver_name(uuid), app.trip_driver_phone(uuid)
  to authenticated, service_role;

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
       app.queue_no(t.booking_id) as queue_no
from public.trips t
join public.orders o on o.id = t.order_id
join public.locations lo on lo.id = o.origin_id
join public.locations ld on ld.id = o.destination_id
left join public.trucks tr on tr.id = t.truck_id
left join public.body_types bt on bt.id = tr.body_type_id;

-- =============================================================================
-- R-4. A booking whose trip is on the road leaves the "one engagement" limit
-- =============================================================================
alter table public.bookings add column on_trip boolean not null default false;

update public.bookings b set on_trip = true
  from public.trips t
 where t.booking_id = b.id and t.status in ('in_transit', 'arrived', 'unloaded', 'disputed', 'closed');

drop index public.bookings_one_active_per_driver;
create unique index bookings_one_active_per_driver on public.bookings (driver_id)
  where status in ('hold', 'on_review', 'confirmed', 'reserve', 'reserve_offered') and not on_trip;

-- Once on the road the booking stays out of the limit (closing it must not collide with the next booking).
create or replace function app.trips_after_status() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.status in ('in_transit', 'arrived', 'unloaded', 'disputed', 'closed') then
    update public.bookings set on_trip = true where id = new.booking_id and not on_trip;
  end if;
  return null;
end $$;
create trigger trips_after_status after update of status on public.trips
  for each row when (new.status is distinct from old.status) execute function app.trips_after_status();

-- The next trip starts ("to loading") only once the current one is unloaded: one truck, one road.
create or replace function app.trips_one_on_road() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.status in ('to_loading', 'at_loading', 'in_transit', 'arrived')
     and old.status not in ('to_loading', 'at_loading', 'in_transit', 'arrived')
     and exists (select 1 from public.trips o
                 where o.driver_id = new.driver_id and o.id <> new.id
                   and o.status in ('to_loading', 'at_loading', 'in_transit', 'arrived')) then
    perform app.fail('OTHER_TRIP_ACTIVE');
  end if;
  return new;
end $$;
create trigger trips_one_on_road before update of status on public.trips
  for each row when (new.status is distinct from old.status) execute function app.trips_one_on_road();

-- =============================================================================
-- R-2. Deduction when a dispute is closed
-- =============================================================================
drop view public.v_payouts;
alter table public.payouts drop column total;
alter table public.payouts
  add column deduction_amount numeric(14, 2) not null default 0 check (deduction_amount >= 0),
  add column deduction_reason text,
  add column total numeric(14, 2) generated always as (coalesce(rate_amount, 0) + deposit_amount - deduction_amount) stored,
  add constraint payout_deduction_le_amount check (deduction_amount <= coalesce(rate_amount, 0) + deposit_amount),
  add constraint payout_deduction_has_reason check (deduction_amount = 0 or length(trim(coalesce(deduction_reason, ''))) > 0);

create view public.v_payouts with (security_invoker = true) as
select py.*, t.order_id, o.number as order_number, p.full_name as driver_name, p.phone as driver_phone,
       tr.tractor_plate
from public.payouts py
join public.trips t on t.id = py.trip_id
join public.orders o on o.id = t.order_id
left join public.profiles p on p.id = py.driver_id
left join public.trucks tr on tr.id = t.truck_id;
grant select on public.v_payouts to authenticated;
revoke all on public.v_payouts from anon;

drop function app.close_trip(uuid, text);
create or replace function app.close_trip(p_trip uuid, p_resolution text, p_deduction numeric default 0,
                                          p_deduction_reason text default null) returns void
language plpgsql security definer set search_path = '' as $$
declare
  t public.trips;
  v_dep public.deposits;
  v_dep_amount numeric := 0;
  v_rate numeric;
  v_ded numeric := coalesce(p_deduction, 0);
begin
  select * into t from public.trips where id = p_trip for update;
  if t.status not in ('unloaded', 'disputed') then
    perform app.fail('INVALID_STATE', t.status::text);
  end if;

  v_rate := app.trip_rate(t.id);   -- null when sums are off (BR-43)
  select * into v_dep from public.deposits where booking_id = t.booking_id for update;
  if v_dep.id is not null and v_dep.status = 'confirmed' then
    v_dep_amount := v_dep.amount;
  end if;

  -- R-2: a deduction only when a dispute is closed, with a reason, never above rate + deposit
  if v_ded < 0 then perform app.fail('VALIDATION', 'deduction'); end if;
  if v_ded > 0 then
    if t.status <> 'disputed' then perform app.fail('DEDUCTION_ONLY_DISPUTE'); end if;
    if coalesce(trim(p_deduction_reason), '') = '' then perform app.fail('REASON_REQUIRED'); end if;
    if v_ded > coalesce(v_rate, 0) + v_dep_amount then perform app.fail('DEDUCTION_TOO_LARGE'); end if;
  end if;

  if v_dep.id is not null and v_dep.status = 'confirmed' then
    update public.deposits set status = 'settled' where id = v_dep.id;
  end if;

  update public.trips
     set status = 'closed', closed_at = now(), closed_by = auth.uid(),
         dispute_resolution = coalesce(p_resolution, dispute_resolution)
   where id = t.id;
  insert into public.trip_events (trip_id, type, status, at, by_user, note)
  values (t.id, 'status', 'closed', now(), auth.uid(), p_resolution);

  update public.bookings set status = 'completed' where id = t.booking_id;

  insert into public.payouts (trip_id, driver_id, rate_amount, deposit_amount, deduction_amount, deduction_reason)
  values (t.id, t.driver_id, v_rate, v_dep_amount, v_ded, case when v_ded > 0 then trim(p_deduction_reason) end)
  on conflict (trip_id) do nothing;

  perform app.notify(t.driver_id, 'trip_closed', jsonb_build_object(
    'trip_id', t.id, 'order_id', t.order_id, 'order_number', app.order_number(t.order_id),
    'amount', coalesce(v_rate, 0) + v_dep_amount - v_ded));
  if v_ded > 0 then
    perform app.notify(t.driver_id, 'payout_deduction', jsonb_build_object(
      'trip_id', t.id, 'order_id', t.order_id, 'order_number', app.order_number(t.order_id),
      'amount', v_ded, 'reason', trim(p_deduction_reason)));
  end if;
  perform app.notify_order_client(t.order_id, 'trip_closed', jsonb_build_object(
    'trip_id', t.id, 'order_id', t.order_id, 'order_number', app.order_number(t.order_id),
    'plate', app.trip_plate(t.id)));
  perform app.refresh_order_status(t.order_id);
end $$;

drop function public.staff_close_trip(uuid, text);
create or replace function public.staff_close_trip(p_trip uuid, p_resolution text default null,
                                                   p_deduction numeric default 0,
                                                   p_deduction_reason text default null) returns void
language plpgsql security definer set search_path = '' as $$
declare v_t public.trips;
begin
  perform app.require_role('dispatcher', 'admin');
  select * into v_t from public.trips where id = p_trip;
  if v_t.id is null then perform app.fail('NOT_FOUND'); end if;
  if v_t.status = 'disputed' and coalesce(trim(p_resolution), '') = '' then perform app.fail('REASON_REQUIRED'); end if;
  perform app.close_trip(p_trip, coalesce(nullif(trim(p_resolution), ''), 'closed_by_dispatcher'),
                         p_deduction, p_deduction_reason);
  if v_t.status = 'disputed' then
    perform app.notify_order_client(v_t.order_id, 'dispute_resolved', jsonb_build_object(
      'trip_id', p_trip, 'order_id', v_t.order_id, 'order_number', app.order_number(v_t.order_id),
      'resolution', trim(p_resolution)));
  end if;
  perform app.audit('trip', p_trip::text, 'close', jsonb_build_object(
    'resolution', p_resolution, 'deduction', coalesce(p_deduction, 0), 'deduction_reason', p_deduction_reason));
end $$;
revoke execute on function public.staff_close_trip(uuid, text, numeric, text) from public, anon;
grant execute on function public.staff_close_trip(uuid, text, numeric, text) to authenticated, service_role;
revoke execute on function app.close_trip(uuid, text, numeric, text) from public, anon, authenticated;

-- Max deduction for the close-dispute dialog
create or replace function public.staff_trip_settlement(p_trip uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  v_t public.trips;
  v_rate numeric;
  v_dep numeric;
begin
  perform app.require_role('dispatcher', 'admin');
  select * into v_t from public.trips where id = p_trip;
  if v_t.id is null then perform app.fail('NOT_FOUND'); end if;
  v_rate := app.trip_rate(p_trip);
  select coalesce(sum(d.amount), 0) into v_dep from public.deposits d
   where d.booking_id = v_t.booking_id and d.status = 'confirmed';
  return jsonb_build_object('rate', v_rate, 'deposit', v_dep, 'max_deduction', coalesce(v_rate, 0) + v_dep);
end $$;
revoke execute on function public.staff_trip_settlement(uuid) from public, anon;
grant execute on function public.staff_trip_settlement(uuid) to authenticated, service_role;

-- Driver sees the deduction and its reason in "My bookings"
drop function public.driver_my_bookings();
create function public.driver_my_bookings()
returns table (
  id uuid, order_id uuid, order_number bigint, origin_name jsonb, destination_name jsonb, loading_at timestamptz,
  status public.booking_status, capacity numeric, hold_expires_at timestamptz, offer_expires_at timestamptz,
  queue_no int, reserve_no int, reject_reason text, cancel_reason text,
  deposit_amount numeric, deposit_status public.deposit_status,
  trip_id uuid, trip_status public.trip_status, rate numeric, cars_count int,
  free_cancel_deadline timestamptz, refundable_now boolean, created_at timestamptz,
  payout_total numeric, payout_status public.payout_status,
  cargo_kind public.cargo_kind, unit public.cargo_unit, cargo_name text, planned_qty numeric, loaded_qty numeric,
  payout_settled_at timestamptz, payout_deduction numeric, payout_deduction_reason text
)
language plpgsql stable security definer set search_path = '' as $$
begin
  perform app.require_role('driver');
  return query
  select b.id, b.order_id, o.number, lo.name, ld.name, o.loading_at,
         b.status, trim_scale(b.capacity), b.hold_expires_at, b.offer_expires_at,
         app.queue_no(b.id), app.reserve_no(b.id), b.reject_reason, b.cancel_reason,
         coalesce(d.amount, o.deposit_amount), d.status,
         t.id, t.status, case when t.id is not null then app.trip_rate(t.id) end,
         (select count(*)::int from public.cars c where c.trip_id = t.id),
         app.free_cancel_deadline(b.order_id), app.deposit_refundable(b.id), b.created_at,
         py.total, py.status,
         o.cargo_kind, o.unit, o.cargo_name, trim_scale(t.planned_qty), trim_scale(t.loaded_qty),
         py.settled_at, nullif(py.deduction_amount, 0), py.deduction_reason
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
revoke execute on function public.driver_my_bookings() from public, anon;
grant execute on function public.driver_my_bookings() to authenticated, service_role;

-- =============================================================================
-- R-5. Account deletion on request (BR-34)
-- =============================================================================
alter table public.profiles
  add column deletion_requested_at timestamptz,
  add column deleted_at timestamptz;
alter table public.profiles drop constraint driver_has_phone;
alter table public.profiles add constraint driver_has_phone
  check (role <> 'driver' or phone is not null or deleted_at is not null);
create index profiles_deletion_idx on public.profiles (deletion_requested_at)
  where deletion_requested_at is not null and deleted_at is null;

-- What still keeps the account from being anonymised (empty array = ready)
create or replace function app.deletion_blockers(p_user uuid) returns text[]
language sql stable security definer set search_path = '' as $$
  select array_remove(array[
    case when exists (select 1 from public.bookings b where b.driver_id = p_user
                      and b.status in ('hold', 'on_review', 'confirmed', 'reserve', 'reserve_offered'))
         then 'ACTIVE_BOOKING' end,
    case when exists (select 1 from public.trips t where t.driver_id = p_user
                      and t.status not in ('closed', 'cancelled'))
         then 'ACTIVE_TRIP' end,
    case when exists (select 1 from public.deposits d where d.driver_id = p_user
                      and d.status in ('pending', 'confirmed', 'to_refund'))
         then 'DEPOSIT_OPEN' end,
    case when exists (select 1 from public.payouts py where py.driver_id = p_user and py.status = 'to_pay')
         then 'PAYOUT_OPEN' end
  ], null)
$$;

-- Driver or client: block the login at once, staff finish the settlements, then anonymise.
create or replace function public.request_account_deletion() returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_p public.profiles;
  r record;
begin
  perform app.require_role('driver', 'client');
  select * into v_p from public.profiles where id = auth.uid() for update;
  update public.profiles
     set deletion_requested_at = coalesce(deletion_requested_at, now()),
         status = 'blocked', blocked_reason = 'deletion_requested'
   where id = v_p.id;
  -- the login is closed at the auth level too (no new sessions, no token refresh)
  update auth.users set banned_until = 'infinity' where id = v_p.id;
  delete from auth.refresh_tokens where user_id::uuid = v_p.id;
  delete from public.device_tokens where user_id = v_p.id;
  -- a hold that would wait for a receipt, or a reserve place, is given back now
  for r in
    update public.bookings
       set status = case when status = 'hold' then 'expired'::public.booking_status
                         else 'reserve_left'::public.booking_status end,
           cancelled_at = now(), cancel_reason = 'account_deletion'
     where driver_id = v_p.id and status in ('hold', 'reserve', 'reserve_offered')
    returning order_id
  loop
    perform app.capacity_changed(r.order_id);
  end loop;
  perform app.notify_staff('account_deletion_requested', jsonb_build_object(
    'user_id', v_p.id, 'name', coalesce(v_p.full_name, v_p.phone, v_p.email), 'role', v_p.role));
  perform app.audit('profile', v_p.id::text, 'deletion_requested');
end $$;

-- Staff: deletion requests with what still blocks them
create or replace function public.staff_deletion_requests()
returns table (id uuid, role public.user_role, full_name text, phone text, email text, client_name text,
               requested_at timestamptz, deleted_at timestamptz, blockers text[])
language plpgsql stable security definer set search_path = '' as $$
begin
  perform app.require_role('dispatcher', 'admin');
  return query
  select p.id, p.role, p.full_name, p.phone, p.email, c.company_name, p.deletion_requested_at, p.deleted_at,
         app.deletion_blockers(p.id)
  from public.profiles p left join public.clients c on c.id = p.client_id
  where p.deletion_requested_at is not null
  order by p.deleted_at nulls first, p.deletion_requested_at;
end $$;

-- Staff: anonymise. Personal data and document rows go; bookings, deposits, payouts, trips stay
-- (without a name). Returns the storage folder whose files the Edge Function "delete-account" removes.
create or replace function public.staff_anonymize_user(p_user uuid) returns text
language plpgsql security definer set search_path = '' as $$
declare
  v_p public.profiles;
  v_blockers text[];
begin
  perform app.require_role('dispatcher', 'admin');
  select * into v_p from public.profiles where id = p_user for update;
  if v_p.id is null then perform app.fail('NOT_FOUND'); end if;
  if v_p.deletion_requested_at is null then perform app.fail('NO_DELETION_REQUEST'); end if;
  if v_p.deleted_at is not null then return v_p.id::text; end if;   -- repeat: only the files again
  v_blockers := app.deletion_blockers(p_user);
  if cardinality(v_blockers) > 0 then perform app.fail('DELETION_BLOCKED', array_to_string(v_blockers, ',')); end if;

  delete from public.driver_documents where driver_id = p_user;
  update public.driver_profiles set citizenship = null, extra_contact = null where driver_id = p_user;
  update public.profiles
     set full_name = 'Удалён #' || left(p_user::text, 8), phone = null, email = null,
         deleted_at = now(), status = 'blocked', blocked_reason = 'deleted'
   where id = p_user;
  delete from public.invitations where accepted_by = p_user;
  delete from public.notifications where user_id = p_user;
  delete from public.device_tokens where user_id = p_user;
  update auth.users
     set email = null, phone = null, raw_user_meta_data = '{}', banned_until = 'infinity',
         encrypted_password = null
   where id = p_user;
  delete from auth.identities where user_id = p_user;
  delete from auth.sessions where user_id = p_user;
  delete from auth.refresh_tokens where user_id::uuid = p_user;
  perform app.audit('profile', p_user::text, 'anonymized');
  return p_user::text;
end $$;

revoke execute on function public.request_account_deletion(), public.staff_deletion_requests(),
  public.staff_anonymize_user(uuid) from public, anon;
grant execute on function public.request_account_deletion(), public.staff_deletion_requests(),
  public.staff_anonymize_user(uuid) to authenticated, service_role;
grant execute on function app.deletion_blockers(uuid) to service_role;

-- Staff list of drivers shows a pending request
create or replace view public.v_drivers with (security_invoker = true) as
select p.id, p.phone, p.full_name, p.status, p.blocked_reason, p.language, p.created_at,
       dp.citizenship, dp.extra_contact, dp.verification_status, dp.verified_at, dp.offer_accepted_at,
       tr.id as truck_id, tr.tractor_plate, tr.trailer_plate, tr.model as truck_model, tr.capacity_cars,
       tr.body_type_id, bt.code as body_code, bt.name as body_name,
       tr.payload_t, tr.volume_m3, tr.pallets, tr.container_ft,
       (select count(*) from public.driver_documents d where d.driver_id = p.id and d.status = 'pending')::int as docs_pending,
       app.driver_has_adr(p.id) as has_adr,
       p.deletion_requested_at, p.deleted_at
from public.profiles p
join public.driver_profiles dp on dp.driver_id = p.id
left join public.trucks tr on tr.driver_id = p.id
left join public.body_types bt on bt.id = tr.body_type_id
where p.role = 'driver';
