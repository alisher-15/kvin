-- =============================================================================
-- Internal business logic (schema app). Referenced BR-numbers are from docs/TZ.md.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- Errors: app maps the message code to a localized text.
-- -----------------------------------------------------------------------------
create or replace function app.fail(p_code text, p_detail text default null) returns void
language plpgsql as $$
begin
  raise exception using message = p_code, detail = coalesce(p_detail, ''), errcode = 'P0001';
end $$;

create or replace function app.require_role(variadic p_roles public.user_role[]) returns void
language plpgsql stable security definer set search_path = '' as $$
begin
  if auth.uid() is null or app.current_role() is null or not (app.current_role() = any (p_roles)) then
    perform app.fail('NOT_ALLOWED');
  end if;
end $$;

-- Guard bypass for trusted internal updates. Depth counter => safe nesting.
create or replace function app.rpc_depth() returns int
language sql stable as $$
  select coalesce(nullif(current_setting('app.rpc_depth', true), ''), '0')::int;
$$;

create or replace function app.mark_rpc() returns void
language sql as $$
  select set_config('app.rpc_depth', (app.rpc_depth() + 1)::text, true);
$$;

create or replace function app.unmark_rpc() returns void
language sql as $$
  select set_config('app.rpc_depth', greatest(app.rpc_depth() - 1, 0)::text, true);
$$;

create or replace function app.in_rpc() returns boolean
language sql stable as $$
  select app.rpc_depth() > 0;
$$;

-- -----------------------------------------------------------------------------
-- Notifications + audit
-- -----------------------------------------------------------------------------
create or replace function app.notify(p_user uuid, p_type text, p_params jsonb default '{}') returns void
language sql security definer set search_path = '' as $$
  insert into public.notifications (user_id, type, params) values (p_user, p_type, coalesce(p_params, '{}'));
$$;

create or replace function app.notify_staff(p_type text, p_params jsonb default '{}') returns void
language sql security definer set search_path = '' as $$
  insert into public.notifications (user_id, type, params)
  select p.id, p_type, coalesce(p_params, '{}') from public.profiles p
  where p.role in ('dispatcher', 'admin') and p.status = 'active';
$$;

create or replace function app.notify_order_client(p_order uuid, p_type text, p_params jsonb default '{}') returns void
language sql security definer set search_path = '' as $$
  insert into public.notifications (user_id, type, params)
  select p.id, p_type, coalesce(p_params, '{}') from public.profiles p
  join public.orders o on o.client_id = p.client_id
  where o.id = p_order and p.role = 'client' and p.status = 'active';
$$;

create or replace function app.audit(p_entity text, p_entity_id text, p_action text, p_details jsonb default '{}') returns void
language sql security definer set search_path = '' as $$
  insert into public.audit_log (actor_id, entity, entity_id, action, details)
  values (auth.uid(), p_entity, p_entity_id, p_action, coalesce(p_details, '{}'));
$$;

-- Generic row audit for direct staff edits of reference data.
create or replace function app.audit_row() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null or app.in_rpc() then
    return coalesce(new, old);
  end if;
  insert into public.audit_log (actor_id, entity, entity_id, action, details)
  values (auth.uid(), tg_table_name, coalesce(new.id, old.id)::text, lower(tg_op),
          case tg_op when 'UPDATE' then jsonb_build_object('old', to_jsonb(old), 'new', to_jsonb(new))
                     when 'INSERT' then to_jsonb(new) else to_jsonb(old) end);
  return coalesce(new, old);
end $$;

do $$
declare t text;
begin
  foreach t in array array['orders', 'cars', 'clients', 'locations', 'document_types', 'car_documents']
  loop
    execute format('create trigger audit_row after insert or update or delete on public.%I
                    for each row execute function app.audit_row()', t);
  end loop;
end $$;

create or replace function app.audit_settings() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is not null then
    insert into public.audit_log (actor_id, entity, entity_id, action, details)
    values (auth.uid(), 'settings', coalesce(new.key, old.key), lower(tg_op),
            jsonb_build_object('old', old.value, 'new', new.value));
  end if;
  return coalesce(new, old);
end $$;
create trigger audit_settings after insert or update or delete on public.settings
  for each row execute function app.audit_settings();

-- -----------------------------------------------------------------------------
-- Display helpers
-- -----------------------------------------------------------------------------
create or replace function app.order_number(p_order uuid) returns bigint
language sql stable security definer set search_path = '' as $$
  select o.number from public.orders o where o.id = p_order
$$;

create or replace function app.trip_plate(p_trip uuid) returns text
language sql stable security definer set search_path = '' as $$
  select tr.tractor_plate from public.trips t left join public.trucks tr on tr.id = t.truck_id where t.id = p_trip
$$;

-- -----------------------------------------------------------------------------
-- Driver verification (BR-1..BR-5)
-- -----------------------------------------------------------------------------
create or replace function app.refresh_driver_verification(p_driver uuid) returns public.verification_status
language plpgsql security definer set search_path = '' as $$
declare
  v_old public.verification_status;
  v_new public.verification_status;
  v_missing int; v_rejected int; v_pending int; v_expired int;
  v_has_truck boolean;
begin
  select dp.verification_status into v_old from public.driver_profiles dp where dp.driver_id = p_driver for update;
  if not found then
    return null;
  end if;

  v_has_truck := exists (select 1 from public.trucks t where t.driver_id = p_driver);

  select count(*) filter (where d.id is null),
         count(*) filter (where d.status = 'rejected'),
         count(*) filter (where d.status = 'pending'),
         count(*) filter (where d.status = 'approved' and dt.has_expiry and d.expires_at < current_date)
    into v_missing, v_rejected, v_pending, v_expired
  from public.document_types dt
  left join public.driver_documents d on d.type_id = dt.id and d.driver_id = p_driver
  where dt.active and dt.required;

  v_new := case
    when v_rejected > 0 then 'rejected'
    when v_missing > 0 or not v_has_truck then 'incomplete'
    when v_pending > 0 then 'pending'
    when v_expired > 0 then 'expired'
    else 'verified' end;

  if v_new is distinct from v_old then
    update public.driver_profiles
       set verification_status = v_new,
           verified_at = case when v_new = 'verified' then now() else verified_at end
     where driver_id = p_driver;
    if v_new = 'verified' then
      perform app.notify(p_driver, 'driver_verified');
    elsif v_new = 'pending' then
      perform app.notify_staff('driver_review', jsonb_build_object(
        'driver_id', p_driver,
        'driver_name', (select p.full_name from public.profiles p where p.id = p_driver)));
    end if;
  end if;
  return v_new;
end $$;

-- Driver may book / join reserve (BR-1, BR-4, BR-5, offer accepted).
create or replace function app.driver_eligible(p_driver uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.profiles p
    join public.driver_profiles dp on dp.driver_id = p.id
    join public.trucks t on t.driver_id = p.id
    where p.id = p_driver and p.role = 'driver' and p.status = 'active'
      and dp.verification_status = 'verified' and dp.offer_accepted_at is not null)
  and not exists (
    select 1 from public.driver_documents d join public.document_types dt on dt.id = d.type_id
    where d.driver_id = p_driver and dt.active and dt.required and dt.has_expiry
      and d.expires_at < current_date)
$$;

-- -----------------------------------------------------------------------------
-- Capacity (BR-13) and queue numbers (BR-11)
-- -----------------------------------------------------------------------------
create or replace function app.order_cars_count(p_order uuid) returns int
language sql stable security definer set search_path = '' as $$
  select count(*)::int from public.cars c where c.order_id = p_order
$$;

create or replace function app.order_used_capacity(p_order uuid) returns int
language sql stable security definer set search_path = '' as $$
  select coalesce(sum(b.capacity), 0)::int from public.bookings b
  where b.order_id = p_order and b.status in ('hold', 'on_review', 'confirmed', 'completed', 'reserve_offered')
$$;

create or replace function app.order_free_capacity(p_order uuid) returns int
language sql stable security definer set search_path = '' as $$
  select greatest(0, app.order_cars_count(p_order) - app.order_used_capacity(p_order))
$$;

create or replace function app.queue_no(p_booking uuid) returns int
language sql stable security definer set search_path = '' as $$
  select x.n::int from (
    select b.id, row_number() over (order by b.queue_sort, b.created_at) as n
    from public.bookings b
    where b.order_id = (select b2.order_id from public.bookings b2 where b2.id = p_booking)
      and b.status in ('on_review', 'confirmed', 'completed')
  ) x where x.id = p_booking
$$;

create or replace function app.reserve_no(p_booking uuid) returns int
language sql stable security definer set search_path = '' as $$
  select x.n::int from (
    select b.id, row_number() over (order by b.reserve_sort, b.created_at) as n
    from public.bookings b
    where b.order_id = (select b2.order_id from public.bookings b2 where b2.id = p_booking)
      and b.status = 'reserve'
  ) x where x.id = p_booking
$$;

grant execute on function app.order_cars_count(uuid), app.order_used_capacity(uuid), app.order_free_capacity(uuid),
  app.queue_no(uuid), app.reserve_no(uuid), app.order_number(uuid), app.trip_plate(uuid)
  to authenticated, service_role;

-- -----------------------------------------------------------------------------
-- Order status refresh (published <-> staffed -> in_progress -> completed)
-- -----------------------------------------------------------------------------
create or replace function app.refresh_order_status(p_order uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_status public.order_status;
  v_new public.order_status;
begin
  select o.status into v_status from public.orders o where o.id = p_order for update;
  if v_status is null or v_status in ('draft', 'completed', 'cancelled') then
    return;
  end if;

  if exists (select 1 from public.trips t where t.order_id = p_order and t.status not in ('formed', 'cancelled')) then
    v_new := 'in_progress';
    if not exists (select 1 from public.trips t where t.order_id = p_order and t.status not in ('closed', 'cancelled'))
       and not exists (select 1 from public.bookings b where b.order_id = p_order
                       and b.status in ('hold', 'on_review', 'confirmed', 'reserve_offered'))
       and not exists (select 1 from public.cars c where c.order_id = p_order and c.trip_id is null) then
      v_new := 'completed';
    end if;
  elsif app.order_cars_count(p_order) > 0 and app.order_free_capacity(p_order) = 0 then
    v_new := 'staffed';
  else
    v_new := 'published';
  end if;

  if v_new is distinct from v_status then
    perform app.mark_rpc();
    update public.orders set status = v_new where id = p_order;
    perform app.unmark_rpc();
    if v_new = 'completed' then
      update public.bookings set status = 'reserve_left', cancel_reason = 'order_completed', cancelled_at = now()
       where order_id = p_order and status = 'reserve';
    end if;
  end if;
end $$;

-- -----------------------------------------------------------------------------
-- Car distribution (BR-23, BR-24)
-- Modifiable trips: formed / to_loading / at_loading. Pinned cars stay put.
-- Auto mode: cars are re-dealt in queue order. Manual mode: only free cars are dealt.
-- -----------------------------------------------------------------------------
create or replace function app.redistribute(p_order uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  r record;
  v_need int;
  v_manual boolean := coalesce((select o.manual_distribution from public.orders o where o.id = p_order), false);
begin
  perform app.mark_rpc();

  update public.cars c set trip_id = null, pinned = false
    from public.trips t
   where c.trip_id = t.id and c.order_id = p_order and t.status = 'cancelled';

  if not v_manual then
    update public.cars c set trip_id = null
      from public.trips t
     where c.trip_id = t.id and c.order_id = p_order and not c.pinned
       and t.status in ('formed', 'to_loading', 'at_loading');
  end if;

  for r in
    select t.id, t.capacity from public.trips t join public.bookings b on b.id = t.booking_id
    where t.order_id = p_order and t.status in ('formed', 'to_loading', 'at_loading')
    order by b.queue_sort, b.created_at
  loop
    select r.capacity - count(*) into v_need from public.cars c where c.trip_id = r.id;
    if v_need > 0 then
      update public.cars set trip_id = r.id
       where id in (select c.id from public.cars c
                    where c.order_id = p_order and c.trip_id is null
                    order by c.seq, c.created_at limit v_need);
    end if;
  end loop;
  perform app.unmark_rpc();
end $$;

-- -----------------------------------------------------------------------------
-- Reserve offers (BR-15..BR-17)
-- -----------------------------------------------------------------------------
create or replace function app.offer_reserve(p_order uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_order public.orders;
  v_free int;
  v_hours numeric := app.setting_num('reserve_offer_hours', 3);
  r public.bookings;
begin
  select * into v_order from public.orders o where o.id = p_order for update;
  if v_order.id is null or v_order.status not in ('published', 'staffed', 'in_progress') or v_order.loading_at <= now() then
    perform app.refresh_order_status(p_order);
    return;
  end if;

  loop
    v_free := app.order_free_capacity(p_order);
    exit when v_free <= 0;

    select * into r from public.bookings b
     where b.order_id = p_order and b.status = 'reserve'
     order by b.reserve_sort, b.created_at limit 1
     for update;

    if r.id is null then
      perform app.notify_staff('slot_free', jsonb_build_object(
        'order_id', p_order, 'order_number', v_order.number, 'free', v_free));
      exit;
    end if;

    update public.bookings b
       set status = 'reserve_offered',
           offer_expires_at = now() + make_interval(mins => (v_hours * 60)::int),
           capacity = coalesce((select t.capacity_cars from public.trucks t where t.id = r.truck_id), r.capacity)
     where b.id = r.id;

    perform app.notify(r.driver_id, 'reserve_offer', jsonb_build_object(
      'order_id', p_order, 'order_number', v_order.number, 'booking_id', r.id,
      'expires_at', now() + make_interval(mins => (v_hours * 60)::int)));
  end loop;

  perform app.refresh_order_status(p_order);
end $$;

-- Called whenever capacity may have been released.
create or replace function app.capacity_changed(p_order uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform app.redistribute(p_order);
  perform app.offer_reserve(p_order);
  perform app.refresh_order_status(p_order);
end $$;

-- -----------------------------------------------------------------------------
-- Deposit outcome on cancellation (BR-18..BR-20)
-- -----------------------------------------------------------------------------
create or replace function app.free_cancel_deadline(p_order uuid) returns timestamptz
language sql stable security definer set search_path = '' as $$
  select o.loading_at - make_interval(hours => app.setting_num('free_cancel_hours', 72)::int)
  from public.orders o where o.id = p_order
$$;
grant execute on function app.free_cancel_deadline(uuid) to authenticated, service_role;

create or replace function app.deposit_refundable(p_booking uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select b.free_cancel or now() <= app.free_cancel_deadline(b.order_id)
  from public.bookings b where b.id = p_booking
$$;

-- Cancels a booking (and its trip), resolves deposit, frees capacity.
-- p_kind: 'driver' | 'company' | 'no_show'
create or replace function app.cancel_booking(p_booking uuid, p_kind text, p_reason text) returns public.deposit_status
language plpgsql security definer set search_path = '' as $$
declare
  b public.bookings;
  v_trip public.trips;
  v_dep public.deposits;
  v_dep_status public.deposit_status;
  v_new_status public.booking_status;
begin
  select * into b from public.bookings where id = p_booking for update;
  if b.id is null then
    perform app.fail('NOT_FOUND');
  end if;
  if b.status not in ('hold', 'on_review', 'confirmed', 'reserve', 'reserve_offered') then
    perform app.fail('INVALID_STATE', b.status::text);
  end if;

  select * into v_trip from public.trips where booking_id = b.id for update;
  if v_trip.id is not null and v_trip.status not in ('formed', 'to_loading', 'at_loading') and p_kind <> 'company_force' then
    perform app.fail('TRIP_IN_PROGRESS');
  end if;

  v_new_status := case p_kind
    when 'driver' then 'cancelled_by_driver'::public.booking_status
    when 'no_show' then 'no_show'::public.booking_status
    else 'cancelled_by_company'::public.booking_status end;
  if b.status in ('reserve', 'reserve_offered') then
    v_new_status := case when p_kind = 'driver' then 'reserve_left'::public.booking_status
                         else 'cancelled_by_company'::public.booking_status end;
  end if;

  update public.bookings
     set status = v_new_status, cancelled_at = now(), cancel_reason = p_reason
   where id = b.id;

  if v_trip.id is not null then
    update public.trips set status = 'cancelled', cancel_reason = coalesce(p_reason, p_kind) where id = v_trip.id;
    insert into public.trip_events (trip_id, type, status, at, by_user, note)
    values (v_trip.id, 'status', 'cancelled', now(), auth.uid(), p_kind);
  end if;

  select * into v_dep from public.deposits where booking_id = b.id for update;
  if v_dep.id is not null and v_dep.status in ('pending', 'confirmed') then
    v_dep_status := case
      when p_kind = 'no_show' then 'forfeited'::public.deposit_status
      when p_kind in ('company', 'company_force') then 'to_refund'::public.deposit_status
      when app.deposit_refundable(b.id) then 'to_refund'::public.deposit_status
      else 'forfeited'::public.deposit_status end;
    update public.deposits set status = v_dep_status where id = v_dep.id;
  end if;

  if b.status in ('hold', 'on_review', 'confirmed', 'reserve_offered') then
    perform app.capacity_changed(b.order_id);
  end if;
  return v_dep_status;
end $$;

-- -----------------------------------------------------------------------------
-- Trip rate (BR-7) and closing (BR-21, BR-32)
-- -----------------------------------------------------------------------------
create or replace function app.trip_rate(p_trip uuid) returns numeric
language sql stable security definer set search_path = '' as $$
  select coalesce(t.rate_override, o.rate_per_car * (select count(*) from public.cars c where c.trip_id = t.id))
  from public.trips t join public.orders o on o.id = t.order_id where t.id = p_trip
$$;
grant execute on function app.trip_rate(uuid) to authenticated, service_role;

create or replace function app.close_trip(p_trip uuid, p_resolution text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  t public.trips;
  v_dep public.deposits;
  v_dep_amount numeric := 0;
  v_rate numeric;
begin
  select * into t from public.trips where id = p_trip for update;
  if t.status not in ('unloaded', 'disputed') then
    perform app.fail('INVALID_STATE', t.status::text);
  end if;

  v_rate := app.trip_rate(t.id);
  select * into v_dep from public.deposits where booking_id = t.booking_id for update;
  if v_dep.id is not null and v_dep.status = 'confirmed' then
    v_dep_amount := v_dep.amount;
    update public.deposits set status = 'settled' where id = v_dep.id;
  end if;

  update public.trips
     set status = 'closed', closed_at = now(), closed_by = auth.uid(),
         dispute_resolution = coalesce(p_resolution, dispute_resolution)
   where id = t.id;
  insert into public.trip_events (trip_id, type, status, at, by_user, note)
  values (t.id, 'status', 'closed', now(), auth.uid(), p_resolution);

  update public.bookings set status = 'completed' where id = t.booking_id;

  insert into public.payouts (trip_id, driver_id, rate_amount, deposit_amount)
  values (t.id, t.driver_id, v_rate, v_dep_amount)
  on conflict (trip_id) do nothing;

  perform app.notify(t.driver_id, 'trip_closed', jsonb_build_object(
    'trip_id', t.id, 'order_id', t.order_id, 'order_number', app.order_number(t.order_id),
    'amount', v_rate + v_dep_amount));
  perform app.notify_order_client(t.order_id, 'trip_closed', jsonb_build_object(
    'trip_id', t.id, 'order_id', t.order_id, 'order_number', app.order_number(t.order_id),
    'plate', app.trip_plate(t.id)));
  perform app.refresh_order_status(t.order_id);
end $$;

-- -----------------------------------------------------------------------------
-- Trip status transitions (shared by driver and staff paths)
-- -----------------------------------------------------------------------------
create or replace function app.apply_trip_status(
  p_trip uuid, p_status public.trip_status, p_at timestamptz, p_lat double precision, p_lon double precision,
  p_manual boolean, p_note text default null
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  t public.trips;
  v_at timestamptz := least(coalesce(p_at, now()), now());
  v_params jsonb;
begin
  select * into t from public.trips where id = p_trip for update;

  update public.trips
     set status = p_status,
         loaded_at = case when p_status = 'in_transit' then coalesce(loaded_at, v_at) else loaded_at end,
         unloaded_at = case when p_status = 'unloaded' then v_at else unloaded_at end
   where id = p_trip;

  insert into public.trip_events (trip_id, type, status, at, lat, lon, by_user, note)
  values (p_trip, case when p_manual then 'manual' else 'status' end, p_status, v_at, p_lat, p_lon, auth.uid(), p_note)
  on conflict do nothing;

  v_params := jsonb_build_object('trip_id', p_trip, 'order_id', t.order_id,
                                 'order_number', app.order_number(t.order_id), 'plate', app.trip_plate(p_trip));
  case p_status
    when 'in_transit' then perform app.notify_order_client(t.order_id, 'trip_loaded', v_params);
    when 'arrived' then perform app.notify_order_client(t.order_id, 'trip_arrived', v_params);
    when 'unloaded' then perform app.notify_order_client(t.order_id, 'trip_unloaded', v_params);
    else null;
  end case;

  perform app.refresh_order_status(t.order_id);
end $$;

-- -----------------------------------------------------------------------------
-- Guards for direct staff edits
-- -----------------------------------------------------------------------------
create or replace function app.orders_guard() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if app.in_rpc() then
    return new;
  end if;
  if tg_op = 'INSERT' then
    if new.status <> 'draft' then
      perform app.fail('USE_RPC');
    end if;
    new.created_by := coalesce(new.created_by, auth.uid());
    return new;
  end if;
  -- UPDATE
  if new.status is distinct from old.status then
    perform app.fail('USE_RPC');
  end if;
  if old.status in ('completed', 'cancelled') then
    perform app.fail('ORDER_CLOSED');
  end if;
  if old.status <> 'draft' and (new.loading_at is distinct from old.loading_at
                                or new.client_id is distinct from old.client_id
                                or new.deposit_amount is distinct from old.deposit_amount) then
    perform app.fail('ORDER_LOCKED_FIELDS');
  end if;
  return new;
end $$;
create trigger orders_guard before insert or update on public.orders
  for each row execute function app.orders_guard();

create or replace function app.cars_guard() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  v_order_status public.order_status;
  v_trip_status public.trip_status;
begin
  if app.in_rpc() then
    return coalesce(new, old);
  end if;
  select o.status into v_order_status from public.orders o where o.id = coalesce(new.order_id, old.order_id);
  if v_order_status in ('completed', 'cancelled') then
    perform app.fail('ORDER_CLOSED');
  end if;
  if tg_op in ('UPDATE', 'DELETE') and old.trip_id is not null then
    select t.status into v_trip_status from public.trips t where t.id = old.trip_id;
    if v_trip_status not in ('formed', 'to_loading', 'at_loading', 'cancelled') then
      perform app.fail('CAR_LOCKED');
    end if;
  end if;
  if tg_op = 'UPDATE' and (new.trip_id is distinct from old.trip_id or new.pinned is distinct from old.pinned
                           or new.order_id is distinct from old.order_id) then
    perform app.fail('USE_RPC');
  end if;
  if tg_op = 'INSERT' then
    new.trip_id := null;
    new.pinned := false;
    if new.seq is null then
      select coalesce(max(c.seq), 0) + 1 into new.seq from public.cars c where c.order_id = new.order_id;
    end if;
  end if;
  return coalesce(new, old);
end $$;
create trigger cars_guard before insert or update or delete on public.cars
  for each row execute function app.cars_guard();

-- After cars are added/removed: redistribute and offer reserve if capacity appeared.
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
    end loop;
  end if;
  return null;
end $$;
create trigger cars_after_insert after insert on public.cars
  referencing new table as new_rows for each statement execute function app.cars_after_change();
create trigger cars_after_delete after delete on public.cars
  referencing old table as old_rows for each statement execute function app.cars_after_change();

-- -----------------------------------------------------------------------------
-- New auth user -> profile (invitation decides role, otherwise driver)
-- -----------------------------------------------------------------------------
create or replace function app.handle_new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  v_phone text := regexp_replace(coalesce(new.phone, ''), '\D', '', 'g');
  v_inv public.invitations;
  v_lang text;
begin
  if v_phone = '' then
    return new;
  end if;
  select * into v_inv from public.invitations i
   where i.phone = v_phone and i.accepted_at is null
   order by i.created_at desc limit 1;

  if v_inv.id is not null then
    select c.language into v_lang from public.clients c where c.id = v_inv.client_id;
    insert into public.profiles (id, role, phone, full_name, client_id, language)
    values (new.id, v_inv.role, v_phone, v_inv.full_name, v_inv.client_id, coalesce(v_lang, 'ru'));
    update public.invitations set accepted_at = now(), accepted_by = new.id where id = v_inv.id;
  else
    insert into public.profiles (id, role, phone) values (new.id, 'driver', v_phone);
    insert into public.driver_profiles (driver_id) values (new.id);
  end if;
  return new;
end $$;

create trigger on_auth_user_created after insert on auth.users
  for each row execute function app.handle_new_user();

-- Deployment helper: `select app.bootstrap_admin('77001234567', 'Имя');`
create or replace function app.bootstrap_admin(p_phone text, p_full_name text default null) returns void
language plpgsql security definer set search_path = '' as $$
declare v_phone text := regexp_replace(p_phone, '\D', '', 'g');
begin
  if exists (select 1 from public.profiles p where p.phone = v_phone) then
    update public.profiles set role = 'admin', full_name = coalesce(p_full_name, full_name) where phone = v_phone;
  else
    insert into public.invitations (phone, role, full_name) values (v_phone, 'admin', p_full_name)
    on conflict do nothing;
  end if;
end $$;

-- -----------------------------------------------------------------------------
-- Dev SMS hook: stores OTP codes instead of sending (production uses Edge Function)
-- -----------------------------------------------------------------------------
create or replace function public.hook_send_sms_dev(event jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.dev_sms_outbox (phone, otp)
  values (event -> 'user' ->> 'phone', event -> 'sms' ->> 'otp');
  return '{}'::jsonb;
end $$;
revoke execute on function public.hook_send_sms_dev(jsonb) from public, anon, authenticated;
grant execute on function public.hook_send_sms_dev(jsonb) to supabase_auth_admin;

-- -----------------------------------------------------------------------------
-- Timers (pg_cron): holds, reserve offers, stale reserve, document expiry
-- -----------------------------------------------------------------------------
create or replace function app.tick() returns void
language plpgsql security definer set search_path = '' as $$
declare r record;
begin
  -- BR-10: hold without receipt expires
  for r in
    update public.bookings set status = 'expired'
     where status = 'hold' and hold_expires_at < now()
    returning id, order_id, driver_id
  loop
    perform app.notify(r.driver_id, 'hold_expired', jsonb_build_object(
      'order_id', r.order_id, 'order_number', app.order_number(r.order_id)));
    perform app.capacity_changed(r.order_id);
  end loop;

  -- BR-16: reserve offer not answered in time -> next in reserve
  for r in
    update public.bookings set status = 'offer_expired'
     where status = 'reserve_offered' and offer_expires_at < now()
    returning id, order_id, driver_id
  loop
    perform app.notify(r.driver_id, 'reserve_offer_expired', jsonb_build_object(
      'order_id', r.order_id, 'order_number', app.order_number(r.order_id)));
    perform app.capacity_changed(r.order_id);
  end loop;

  -- Reserve entries of orders whose loading time has passed are released.
  update public.bookings b set status = 'reserve_left', cancel_reason = 'loading_passed', cancelled_at = now()
    from public.orders o
   where o.id = b.order_id and b.status = 'reserve' and o.loading_at < now();
end $$;

create or replace function app.daily_tick() returns void
language plpgsql security definer set search_path = '' as $$
declare r record;
begin
  -- BR-4: warn 30 days before expiry (once)
  for r in
    update public.driver_documents d set expiry_notified_at = now()
      from public.document_types dt
     where dt.id = d.type_id and dt.has_expiry and d.status = 'approved'
       and d.expires_at is not null and d.expires_at <= current_date + 30 and d.expires_at >= current_date
       and d.expiry_notified_at is null
    returning d.driver_id, d.expires_at, dt.name
  loop
    perform app.notify(r.driver_id, 'doc_expiring', jsonb_build_object('doc_name', r.name, 'expires_at', r.expires_at));
  end loop;

  -- Re-evaluate drivers with expired documents
  for r in
    select distinct d.driver_id from public.driver_documents d
    join public.document_types dt on dt.id = d.type_id
    where dt.has_expiry and d.expires_at < current_date
  loop
    perform app.refresh_driver_verification(r.driver_id);
  end loop;
end $$;

select cron.schedule('avtovoz-tick', '* * * * *', 'select app.tick()');
select cron.schedule('avtovoz-daily', '15 3 * * *', 'select app.daily_tick()');

-- -----------------------------------------------------------------------------
-- Push: every new notification is POSTed to the push Edge Function (if configured)
-- app.config keys: push_webhook_url, push_webhook_secret
-- -----------------------------------------------------------------------------
create or replace function app.notification_push() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  v_url text := (select c.value from app.config c where c.key = 'push_webhook_url');
  v_secret text := (select c.value from app.config c where c.key = 'push_webhook_secret');
begin
  if v_url is null or v_url = '' then
    return new;
  end if;
  perform net.http_post(
    url := v_url,
    body := jsonb_build_object('notification_id', new.id),
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-webhook-secret', coalesce(v_secret, ''))
  );
  return new;
end $$;
create trigger notification_push after insert on public.notifications
  for each row execute function app.notification_push();
