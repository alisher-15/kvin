-- =============================================================================
-- Any cargo, not only cars (docs/MULTICARGO_DESIGN.md, BR-37..BR-44, BR-13/23/24/26 rev.)
--   * body types dictionary; the truck profile has a body type and capacities per unit
--   * an order is either "cars" (VIN list, as before) or "general" (one cargo line: name, unit, quantity)
--   * the feed and driver_book show / accept only orders the truck fits (body, capacity, temperature, ADR)
--   * general orders: trips get a planned quantity (min(capacity, rest) in queue order), editable by staff
--   * "Loaded" / "Unloaded" need a 15 s video AND 1..4 photos of the waybill (new trips only)
--   * settings.prices_enabled = false: no rates anywhere (input rejected, API returns null), payouts are
--     marked "settled" without an amount; the deposit works as before and is never shown to clients
-- =============================================================================

-- -----------------------------------------------------------------------------
-- Enums
-- -----------------------------------------------------------------------------
create type public.cargo_kind as enum ('cars', 'general');
create type public.cargo_unit as enum ('car', 't', 'm3', 'pallet', 'truck');
alter type public.media_kind add value if not exists 'loading_waybill';
alter type public.media_kind add value if not exists 'unloading_waybill';

-- -----------------------------------------------------------------------------
-- Settings
-- -----------------------------------------------------------------------------
insert into public.settings (key, value) values
  ('prices_enabled', 'true'),
  ('waybill_photos_max', '4')
on conflict (key) do nothing;

create or replace function app.prices_enabled() returns boolean
language sql stable security definer set search_path = '' as $$
  select coalesce((select (s.value #>> '{}')::boolean from public.settings s where s.key = 'prices_enabled'), true)
$$;
grant execute on function app.prices_enabled() to authenticated, service_role;

-- -----------------------------------------------------------------------------
-- BR-37: body types
-- units = capacities a truck of this type must fill in ('truck' needs no field: every truck = 1)
-- -----------------------------------------------------------------------------
create table public.body_types (
  id          uuid primary key default gen_random_uuid(),
  code        text not null unique check (code ~ '^[a-z0-9_]+$'),
  name        jsonb not null check (name ? 'ru'),
  units       public.cargo_unit[] not null default '{}',
  temperature boolean not null default false,
  sort        int not null default 100,
  active      boolean not null default true,
  created_at  timestamptz not null default now()
);
alter table public.body_types enable row level security;
revoke all on public.body_types from anon;
create policy body_types_read on public.body_types for select to authenticated using (true);
create policy body_types_admin_write on public.body_types for all to authenticated
  using (app.is_admin()) with check (app.is_admin());
create trigger audit_row after insert or update or delete on public.body_types
  for each row execute function app.audit_row();

insert into public.body_types (code, name, units, temperature, sort) values
  ('car_carrier', '{"ru":"Автовоз","kk":"Автовоз","en":"Car carrier","fa":"خودروبر"}', '{car}', false, 10),
  ('tent', '{"ru":"Тент","kk":"Тент","en":"Curtain-sider","fa":"چادری"}', '{t,m3,pallet}', false, 20),
  ('reefer', '{"ru":"Рефрижератор","kk":"Рефрижератор","en":"Reefer","fa":"یخچال‌دار"}', '{t,m3,pallet}', true, 30),
  ('isotherm', '{"ru":"Изотерм","kk":"Изотерм","en":"Insulated van","fa":"ایزوترمال"}', '{t,m3,pallet}', false, 40),
  ('container', '{"ru":"Контейнеровоз","kk":"Контейнер тасығыш","en":"Container carrier","fa":"کانتینربر"}', '{t}', false, 50),
  ('flatbed', '{"ru":"Бортовой / площадка","kk":"Борттық / алаң","en":"Flatbed","fa":"کفی"}', '{t}', false, 60)
on conflict (code) do nothing;

create or replace function app.default_body_type() returns uuid
language sql stable security definer set search_path = '' as $$
  select bt.id from public.body_types bt where bt.code = 'car_carrier'
$$;
grant execute on function app.default_body_type() to authenticated, service_role;

-- -----------------------------------------------------------------------------
-- Views are rebuilt at the end (column types change underneath them)
-- -----------------------------------------------------------------------------
drop view if exists public.v_orders, public.v_trips, public.v_queue, public.v_drivers, public.v_payouts;
drop function if exists public.orders_feed();
drop function if exists public.driver_my_bookings();

-- -----------------------------------------------------------------------------
-- BR-38: truck profile
-- -----------------------------------------------------------------------------
alter table public.trucks
  add column body_type_id uuid references public.body_types (id),
  add column payload_t    numeric(6, 2) check (payload_t > 0),
  add column volume_m3    numeric(6, 1) check (volume_m3 > 0),
  add column pallets      smallint check (pallets between 1 and 99),
  add column container_ft smallint check (container_ft in (20, 40));
alter table public.trucks alter column capacity_cars drop not null;
update public.trucks set body_type_id = app.default_body_type() where body_type_id is null;
alter table public.trucks alter column body_type_id set default app.default_body_type();
alter table public.trucks alter column body_type_id set not null;

create or replace function app.trucks_check() returns trigger
language plpgsql security definer set search_path = '' as $$
declare bt public.body_types;
begin
  select * into bt from public.body_types where id = new.body_type_id;
  if bt.id is null then perform app.fail('VALIDATION', 'body_type'); end if;
  if 'car' = any (bt.units) and new.capacity_cars is null then perform app.fail('VALIDATION', 'capacity'); end if;
  if 't' = any (bt.units) and new.payload_t is null then perform app.fail('VALIDATION', 'payload_t'); end if;
  if 'm3' = any (bt.units) and new.volume_m3 is null then perform app.fail('VALIDATION', 'volume_m3'); end if;
  if 'pallet' = any (bt.units) and new.pallets is null then perform app.fail('VALIDATION', 'pallets'); end if;
  if bt.code = 'container' and new.container_ft is null then perform app.fail('VALIDATION', 'container_ft'); end if;
  return new;
end $$;
create trigger trucks_check before insert or update on public.trucks
  for each row execute function app.trucks_check();

-- BR-41: capacity of a truck in the unit of an order
create or replace function app.truck_capacity(p_truck uuid, p_unit public.cargo_unit) returns numeric
language sql stable security definer set search_path = '' as $$
  select coalesce((select case p_unit
                            when 'car' then t.capacity_cars::numeric
                            when 't' then t.payload_t
                            when 'm3' then t.volume_m3
                            when 'pallet' then t.pallets::numeric
                            when 'truck' then 1::numeric end
                   from public.trucks t where t.id = p_truck), 0)
$$;
grant execute on function app.truck_capacity(uuid, public.cargo_unit) to authenticated, service_role;

-- -----------------------------------------------------------------------------
-- BR-39: orders
-- -----------------------------------------------------------------------------
alter table public.orders rename column rate_per_car to rate_per_unit;
alter table public.orders
  add column cargo_kind      public.cargo_kind not null default 'cars',
  add column unit            public.cargo_unit not null default 'car',
  add column quantity        numeric(12, 2) check (quantity > 0),
  add column cargo_name      text,
  add column cargo_weight_t  numeric(10, 2) check (cargo_weight_t > 0),
  add column cargo_volume_m3 numeric(10, 1) check (cargo_volume_m3 > 0),
  add column dangerous       boolean not null default false,
  add column temp_min        numeric(4, 1),
  add column temp_max        numeric(4, 1),
  add column body_type_ids   uuid[] not null default '{}',
  add constraint cargo_shape check (
    (cargo_kind = 'cars' and unit = 'car')
    or (cargo_kind = 'general' and unit <> 'car' and quantity is not null
        and length(trim(coalesce(cargo_name, ''))) > 0)),
  add constraint temp_range check (temp_min is null or temp_max is null or temp_min <= temp_max);

-- B-4 column rights: cargo fields are readable, money is not (rate_per_unit, deposit_amount, notes)
grant select (cargo_kind, unit, quantity, cargo_name, cargo_weight_t, cargo_volume_m3, dangerous,
              temp_min, temp_max, body_type_ids)
  on public.orders to authenticated;

-- -----------------------------------------------------------------------------
-- Bookings, trips: capacity in the order unit; plan / fact / seal
-- -----------------------------------------------------------------------------
alter table public.bookings drop constraint if exists bookings_capacity_check;
alter table public.bookings alter column capacity type numeric(12, 2);
alter table public.bookings add constraint bookings_capacity_check check (capacity > 0);

alter table public.trips alter column capacity type numeric(12, 2);
alter table public.trips add constraint trips_capacity_check check (capacity > 0);
alter table public.trips
  add column planned_qty numeric(12, 2) check (planned_qty >= 0),
  add column loaded_qty  numeric(12, 2) check (loaded_qty > 0),
  add column seal_no     text,
  -- trips formed before this migration keep the old rule (video only)
  add column waybill_required boolean not null default true;
update public.trips set waybill_required = false;
grant select (planned_qty, loaded_qty, seal_no, waybill_required) on public.trips to authenticated;

-- -----------------------------------------------------------------------------
-- Documents by body type, ADR
-- -----------------------------------------------------------------------------
alter table public.document_types
  add column body_type_ids uuid[] not null default '{}',
  add column for_dangerous boolean not null default false;

update public.document_types set body_type_ids = array[app.default_body_type()]
 where code = 'trailer_registration' and body_type_ids = '{}';
insert into public.document_types (code, name, applies_to, required, has_expiry, pages, sort, body_type_ids, for_dangerous)
select 'semitrailer_registration',
       '{"ru":"Техпаспорт полуприцепа","kk":"Жартылай тіркеменің техпаспорты","en":"Semi-trailer registration","fa":"سند نیمه‌تریلر"}',
       'truck', true, false, 2, 41,
       (select array_agg(bt.id order by bt.sort) from public.body_types bt where bt.code <> 'car_carrier'), false
on conflict (code) do nothing;
insert into public.document_types (code, name, applies_to, required, has_expiry, pages, sort, for_dangerous) values
  ('adr_certificate',
   '{"ru":"Свидетельство ДОПОГ (ADR)","kk":"ДОПОГ (ADR) куәлігі","en":"ADR certificate (dangerous goods)","fa":"گواهی ADR (کالای خطرناک)"}',
   'driver', false, true, 1, 70, true)
on conflict (code) do nothing;

-- Does a document type apply to a truck body?
create or replace function app.doc_applies(p_doc_bodies uuid[], p_body uuid) returns boolean
language sql immutable as $$
  select cardinality(p_doc_bodies) = 0 or p_body = any (p_doc_bodies)
$$;
grant execute on function app.doc_applies(uuid[], uuid) to authenticated, service_role;

create or replace function app.driver_body(p_driver uuid) returns uuid
language sql stable security definer set search_path = '' as $$
  select t.body_type_id from public.trucks t where t.driver_id = p_driver
$$;

create or replace function app.driver_has_adr(p_driver uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.driver_documents d join public.document_types dt on dt.id = d.type_id
                 where d.driver_id = p_driver and dt.for_dangerous and dt.active and d.status = 'approved'
                   and (not dt.has_expiry or d.expires_at is null or d.expires_at >= current_date))
$$;

-- -----------------------------------------------------------------------------
-- Media: waybill photos; payouts: amount optional, "settled" mark
-- -----------------------------------------------------------------------------
alter table public.payouts alter column rate_amount drop not null;
alter table public.payouts drop column total;
alter table public.payouts
  add column total numeric(14, 2) generated always as (coalesce(rate_amount, 0) + deposit_amount) stored,
  add column settled_at timestamptz,
  add column settled_by uuid references public.profiles (id);

-- =============================================================================
-- Logic
-- =============================================================================

-- Verification: only documents of the driver's body type count (BR-38)
create or replace function app.refresh_driver_verification(p_driver uuid) returns public.verification_status
language plpgsql security definer set search_path = '' as $$
declare
  v_old public.verification_status;
  v_new public.verification_status;
  v_missing int; v_rejected int; v_pending int; v_expired int;
  v_has_truck boolean;
  v_body uuid := app.driver_body(p_driver);
begin
  select dp.verification_status into v_old from public.driver_profiles dp where dp.driver_id = p_driver for update;
  if not found then
    return null;
  end if;

  v_has_truck := v_body is not null;

  select count(*) filter (where d.id is null),
         count(*) filter (where d.status = 'rejected'),
         count(*) filter (where d.status = 'pending'),
         count(*) filter (where d.status = 'approved' and dt.has_expiry and d.expires_at < current_date)
    into v_missing, v_rejected, v_pending, v_expired
  from public.document_types dt
  left join public.driver_documents d on d.type_id = dt.id and d.driver_id = p_driver
  where dt.active and dt.required and app.doc_applies(dt.body_type_ids, v_body);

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
      and app.doc_applies(dt.body_type_ids, app.driver_body(p_driver))
      and d.expires_at < current_date)
$$;

-- BR-40: why a truck does not fit an order (null = fits)
create or replace function app.truck_fit_error(p_truck uuid, p_order uuid) returns text
language plpgsql stable security definer set search_path = '' as $$
declare
  tr public.trucks;
  o public.orders;
  bt public.body_types;
begin
  select * into tr from public.trucks where id = p_truck;
  select * into o from public.orders where id = p_order;
  if tr.id is null or o.id is null then
    return 'BODY_NOT_ALLOWED';
  end if;
  select * into bt from public.body_types where id = tr.body_type_id;
  if cardinality(o.body_type_ids) > 0 and not (tr.body_type_id = any (o.body_type_ids)) then
    return 'BODY_NOT_ALLOWED';
  end if;
  if app.truck_capacity(tr.id, o.unit) <= 0 then
    return 'BODY_NOT_ALLOWED';
  end if;
  if (o.temp_min is not null or o.temp_max is not null) and not coalesce(bt.temperature, false) then
    return 'BODY_NOT_ALLOWED';
  end if;
  if o.dangerous and not app.driver_has_adr(tr.driver_id) then
    return 'ADR_REQUIRED';
  end if;
  return null;
end $$;

create or replace function app.truck_fits_order(p_truck uuid, p_order uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select app.truck_fit_error(p_truck, p_order) is null
$$;
grant execute on function app.truck_fit_error(uuid, uuid), app.truck_fits_order(uuid, uuid) to authenticated, service_role;

-- -----------------------------------------------------------------------------
-- BR-13 (rev.): quantity of an order and free capacity in its unit
-- -----------------------------------------------------------------------------
create or replace function app.order_quantity(p_order uuid) returns numeric
language sql stable security definer set search_path = '' as $$
  select case when o.cargo_kind = 'cars'
              then (select count(*) from public.cars c where c.order_id = o.id)::numeric
              else coalesce(o.quantity, 0) end
  from public.orders o where o.id = p_order
$$;

-- kept as an alias for old callers: number of VINs (0 for general cargo)
create or replace function app.order_cars_count(p_order uuid) returns int
language sql stable security definer set search_path = '' as $$
  select count(*)::int from public.cars c where c.order_id = p_order
$$;

drop function if exists app.order_free_capacity(uuid);
drop function if exists app.order_used_capacity(uuid);
create function app.order_used_capacity(p_order uuid) returns numeric
language sql stable security definer set search_path = '' as $$
  select trim_scale(coalesce(sum(b.capacity), 0)) from public.bookings b
  where b.order_id = p_order and b.status in ('hold', 'on_review', 'confirmed', 'completed', 'reserve_offered')
$$;

create function app.order_free_capacity(p_order uuid) returns numeric
language sql stable security definer set search_path = '' as $$
  select trim_scale(greatest(0, app.order_quantity(p_order) - app.order_used_capacity(p_order)))
$$;

-- Quantity on trucks that have left (client progress, BR-23)
create or replace function app.order_qty_moving(p_order uuid) returns numeric
language sql stable security definer set search_path = '' as $$
  select trim_scale(coalesce(sum(case when o.cargo_kind = 'cars'
                                      then (select count(*) from public.cars c where c.trip_id = t.id)
                                      else coalesce(t.loaded_qty, t.planned_qty, 0) end), 0))
  from public.trips t join public.orders o on o.id = t.order_id
  where t.order_id = p_order and t.status in ('in_transit', 'arrived', 'unloaded', 'disputed', 'closed')
$$;

grant execute on function app.order_quantity(uuid), app.order_cars_count(uuid), app.order_used_capacity(uuid),
  app.order_free_capacity(uuid), app.order_qty_moving(uuid)
  to authenticated, service_role;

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
  elsif app.order_quantity(p_order) > 0 and app.order_free_capacity(p_order) = 0 then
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
-- BR-23 / BR-24 (rev.): distribution. Cars: as before. General cargo: planned_qty per trip.
--   auto mode   — modifiable trips get min(capacity, rest) in queue order (100 t: 22/22/20/25/11)
--   manual mode — plans set by the dispatcher stay; trips without a plan get min(capacity, rest)
-- Loaded / later trips count with their fact (loaded_qty) or plan.
-- -----------------------------------------------------------------------------
create or replace function app.redistribute(p_order uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  r record;
  v_need int;
  v_o public.orders;
  v_manual boolean;
  v_left numeric;
  v_plan numeric;
begin
  select * into v_o from public.orders o where o.id = p_order;
  if v_o.id is null then
    return;
  end if;
  v_manual := v_o.manual_distribution;
  perform app.mark_rpc();

  if v_o.cargo_kind = 'general' then
    update public.trips set planned_qty = null where order_id = p_order and status = 'cancelled' and planned_qty is not null;
    if not v_manual then
      update public.trips set planned_qty = null
       where order_id = p_order and status in ('formed', 'to_loading', 'at_loading');
    end if;

    select coalesce(v_o.quantity, 0) - coalesce(sum(coalesce(t.loaded_qty, t.planned_qty, 0)), 0) into v_left
      from public.trips t
     where t.order_id = p_order and t.status <> 'cancelled' and t.planned_qty is not null;

    for r in
      select t.id, t.capacity from public.trips t join public.bookings b on b.id = t.booking_id
      where t.order_id = p_order and t.status in ('formed', 'to_loading', 'at_loading') and t.planned_qty is null
      order by b.queue_sort, b.created_at
    loop
      v_plan := least(r.capacity, greatest(v_left, 0));
      update public.trips set planned_qty = v_plan where id = r.id;
      v_left := v_left - v_plan;
    end loop;

    perform app.unmark_rpc();
    return;
  end if;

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
    select r.capacity::int - count(*) into v_need from public.cars c where c.trip_id = r.id;
    if v_need > 0 then
      update public.cars set trip_id = r.id
       where id in (select c.id from public.cars c
                    where c.order_id = p_order and c.trip_id is null
                    order by c.seq, c.created_at limit v_need);
    end if;
  end loop;
  perform app.unmark_rpc();
end $$;

-- Reserve offers (B-2 rule kept); the offered capacity is the truck's capacity in the order unit
create or replace function app.offer_reserve(p_order uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_order public.orders;
  v_free numeric;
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
           capacity = coalesce(nullif(app.truck_capacity(r.truck_id, v_order.unit), 0), r.capacity)
     where b.id = r.id;

    perform app.notify(r.driver_id, 'reserve_offer', jsonb_build_object(
      'order_id', p_order, 'order_number', v_order.number, 'booking_id', r.id, 'expires_at', v_deadline));
  end loop;

  perform app.refresh_order_status(p_order);
end $$;

-- -----------------------------------------------------------------------------
-- Rate (BR-7, BR-43): rate per unit x (cars | fact | plan); null when sums are off
-- -----------------------------------------------------------------------------
create or replace function app.trip_rate(p_trip uuid) returns numeric
language sql stable security definer set search_path = '' as $$
  select case when app.prices_enabled() then
           coalesce(t.rate_override,
                    o.rate_per_unit * case when o.cargo_kind = 'cars'
                                           then (select count(*) from public.cars c where c.trip_id = t.id)
                                           else coalesce(t.loaded_qty, t.planned_qty, 0) end)
         end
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

  v_rate := app.trip_rate(t.id);   -- null when sums are off (BR-43)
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
    'amount', coalesce(v_rate, 0) + v_dep_amount));
  perform app.notify_order_client(t.order_id, 'trip_closed', jsonb_build_object(
    'trip_id', t.id, 'order_id', t.order_id, 'order_number', app.order_number(t.order_id),
    'plate', app.trip_plate(t.id)));
  perform app.refresh_order_status(t.order_id);
end $$;

-- -----------------------------------------------------------------------------
-- Guards
-- -----------------------------------------------------------------------------
create or replace function app.orders_guard() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if app.in_rpc() then
    return new;
  end if;
  -- BR-43: with sums off a rate cannot be entered
  if not app.prices_enabled() and coalesce(new.rate_per_unit, 0) <> 0
     and (tg_op = 'INSERT' or new.rate_per_unit is distinct from old.rate_per_unit) then
    perform app.fail('PRICES_DISABLED');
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
                                or new.deposit_amount is distinct from old.deposit_amount
                                or new.cargo_kind is distinct from old.cargo_kind
                                or new.unit is distinct from old.unit) then
    perform app.fail('ORDER_LOCKED_FIELDS');
  end if;
  return new;
end $$;

-- general cargo: a new quantity re-plans the trips and may free / take capacity
create or replace function app.orders_after_quantity() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.status not in ('draft', 'completed', 'cancelled') then
    perform app.capacity_changed(new.id);
  end if;
  return null;
end $$;
create trigger orders_after_quantity after update of quantity on public.orders
  for each row when (old.quantity is distinct from new.quantity)
  execute function app.orders_after_quantity();

create or replace function app.cars_guard() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  v_order_status public.order_status;
  v_kind public.cargo_kind;
  v_trip_status public.trip_status;
begin
  if tg_op = 'INSERT' then
    select o.cargo_kind into v_kind from public.orders o where o.id = new.order_id;
    if v_kind = 'general' then
      perform app.fail('NOT_CARS_ORDER');
    end if;
  end if;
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

-- =============================================================================
-- RPC
-- =============================================================================

-- BR-38: truck profile with body type and capacities (old 4-argument calls keep working: car carrier)
drop function if exists public.driver_save_truck(text, text, text, int);
create or replace function public.driver_save_truck(
  p_tractor_plate text, p_trailer_plate text, p_model text, p_capacity int default null,
  p_body_type uuid default null, p_payload_t numeric default null, p_volume_m3 numeric default null,
  p_pallets int default null, p_container_ft int default null
) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  v_id uuid;
  v_body public.body_types;
begin
  perform app.require_role('driver');
  select * into v_body from public.body_types bt
   where bt.id = coalesce(p_body_type, app.driver_body(auth.uid()), app.default_body_type()) and bt.active;
  if v_body.id is null then perform app.fail('VALIDATION', 'body_type'); end if;
  if ('car' = any (v_body.units) or p_capacity is not null) and (p_capacity is null or p_capacity not between 1 and 12) then
    perform app.fail('VALIDATION', 'capacity');
  end if;
  if coalesce(trim(p_tractor_plate), '') = '' or coalesce(trim(p_trailer_plate), '') = '' then
    perform app.fail('VALIDATION', 'plate');
  end if;
  if (p_payload_t is not null and p_payload_t not between 0.1 and 100)
     or (p_volume_m3 is not null and p_volume_m3 not between 0.1 and 500)
     or (p_pallets is not null and p_pallets not between 1 and 99) then
    perform app.fail('VALIDATION', 'capacity');
  end if;
  if p_container_ft is not null and p_container_ft not in (20, 40) then
    perform app.fail('VALIDATION', 'container_ft');
  end if;

  insert into public.trucks (driver_id, tractor_plate, trailer_plate, model, capacity_cars, body_type_id,
                             payload_t, volume_m3, pallets, container_ft)
  values (auth.uid(), upper(trim(p_tractor_plate)), upper(trim(p_trailer_plate)), nullif(trim(p_model), ''),
          p_capacity, v_body.id, p_payload_t, p_volume_m3, p_pallets, p_container_ft)
  on conflict (driver_id) do update
    set tractor_plate = excluded.tractor_plate, trailer_plate = excluded.trailer_plate,
        model = excluded.model, capacity_cars = excluded.capacity_cars, body_type_id = excluded.body_type_id,
        payload_t = excluded.payload_t, volume_m3 = excluded.volume_m3, pallets = excluded.pallets,
        container_ft = excluded.container_ft
  returning id into v_id;
  perform app.refresh_driver_verification(auth.uid());
  return v_id;
end $$;

-- Feed (D-5 + BR-40): only orders the driver's truck fits; my capacity in the order unit
create function public.orders_feed()
returns table (
  id uuid, number bigint, status public.order_status,
  origin_name jsonb, origin_country text, destination_name jsonb, destination_country text,
  transit_countries text[], loading_at timestamptz,
  rate_per_car numeric, rate_per_unit numeric, deposit_amount numeric, currency text,
  cars_count int, free_capacity numeric, reserve_count int, my_booking_id uuid, my_booking_status public.booking_status,
  cargo_kind public.cargo_kind, unit public.cargo_unit, quantity numeric, cargo_name text,
  cargo_weight_t numeric, cargo_volume_m3 numeric, dangerous boolean, temp_min numeric, temp_max numeric,
  body_type_ids uuid[], my_capacity numeric
)
language plpgsql stable security definer set search_path = '' as $$
declare
  v_truck uuid := (select t.id from public.trucks t where t.driver_id = auth.uid());
  v_prices boolean := app.prices_enabled();
begin
  perform app.require_role('driver');
  return query
  select o.id, o.number, o.status,
         lo.name, lo.country_code::text, ld.name, ld.country_code::text,
         o.transit_countries, o.loading_at,
         case when v_prices then o.rate_per_unit end, case when v_prices then o.rate_per_unit end,
         o.deposit_amount, o.currency,
         app.order_cars_count(o.id), app.order_free_capacity(o.id),
         (select count(*)::int from public.bookings b where b.order_id = o.id and b.status = 'reserve'),
         mb.id, mb.status,
         o.cargo_kind, o.unit, case when o.cargo_kind = 'cars' then app.order_cars_count(o.id)::numeric else o.quantity end,
         o.cargo_name, o.cargo_weight_t, o.cargo_volume_m3, o.dangerous, o.temp_min, o.temp_max, o.body_type_ids,
         case when v_truck is not null then trim_scale(app.truck_capacity(v_truck, o.unit)) end
  from public.orders o
  join public.locations lo on lo.id = o.origin_id
  join public.locations ld on ld.id = o.destination_id
  left join lateral (
    select b.id, b.status from public.bookings b
    where b.order_id = o.id and b.driver_id = auth.uid()
    order by b.created_at desc limit 1
  ) mb on true
  where o.status in ('published', 'staffed', 'in_progress') and o.loading_at > now()
    and (v_truck is null or mb.id is not null or app.truck_fits_order(v_truck, o.id))
  order by o.loading_at;
end $$;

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
  payout_settled_at timestamptz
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
         py.settled_at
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

-- BR-9 + BR-40, BR-41
create or replace function public.driver_book(p_order uuid) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  v_uid uuid := auth.uid();
  v_order public.orders;
  v_truck public.trucks;
  v_err text;
  v_id uuid;
begin
  perform app.require_role('driver');
  if not app.driver_eligible(v_uid) then perform app.fail('NOT_ELIGIBLE'); end if;
  select * into v_order from public.orders where id = p_order for update;
  if v_order.id is null then perform app.fail('NOT_FOUND'); end if;
  if v_order.status not in ('published', 'staffed', 'in_progress') then perform app.fail('ORDER_NOT_OPEN'); end if;
  if v_order.loading_at <= now() then perform app.fail('LOADING_PASSED'); end if;
  select * into v_truck from public.trucks where driver_id = v_uid;
  v_err := app.truck_fit_error(v_truck.id, p_order);
  if v_err is not null then perform app.fail(v_err); end if;
  if app.order_free_capacity(p_order) <= 0 then perform app.fail('NO_CAPACITY'); end if;

  begin
    insert into public.bookings (order_id, driver_id, truck_id, capacity, status, hold_expires_at)
    values (p_order, v_uid, v_truck.id, app.truck_capacity(v_truck.id, v_order.unit), 'hold',
            now() + make_interval(mins => app.setting_num('hold_minutes', 30)::int))
    returning id into v_id;
  exception when unique_violation then
    perform app.fail('ALREADY_ENGAGED');
  end;

  perform app.refresh_order_status(p_order);
  return v_id;
end $$;

create or replace function public.driver_join_reserve(p_order uuid) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  v_uid uuid := auth.uid();
  v_order public.orders;
  v_truck public.trucks;
  v_err text;
  v_id uuid;
begin
  perform app.require_role('driver');
  if not app.driver_eligible(v_uid) then perform app.fail('NOT_ELIGIBLE'); end if;
  select * into v_order from public.orders where id = p_order for update;
  if v_order.id is null then perform app.fail('NOT_FOUND'); end if;
  if v_order.status not in ('published', 'staffed', 'in_progress') then perform app.fail('ORDER_NOT_OPEN'); end if;
  if v_order.loading_at <= now() then perform app.fail('LOADING_PASSED'); end if;
  select * into v_truck from public.trucks where driver_id = v_uid;
  v_err := app.truck_fit_error(v_truck.id, p_order);
  if v_err is not null then perform app.fail(v_err); end if;
  if app.order_free_capacity(p_order) > 0 then perform app.fail('HAS_CAPACITY'); end if;

  begin
    insert into public.bookings (order_id, driver_id, truck_id, capacity, status, reserve_sort)
    values (p_order, v_uid, v_truck.id, app.truck_capacity(v_truck.id, v_order.unit), 'reserve', clock_timestamp())
    returning id into v_id;
  exception when unique_violation then
    perform app.fail('ALREADY_ENGAGED');
  end;
  return v_id;
end $$;

-- D-10 + BR-26 (rev.), BR-42: loaded/unloaded need a video and 1..4 waybill photos;
-- optional fact quantity and seal number when loaded. Idempotent for offline retries.
drop function if exists public.driver_set_trip_status(uuid, public.trip_status, timestamptz, double precision, double precision);
create or replace function public.driver_set_trip_status(
  p_trip uuid, p_status public.trip_status, p_at timestamptz default null,
  p_lat double precision default null, p_lon double precision default null,
  p_loaded_qty numeric default null, p_seal_no text default null
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_t public.trips;
  v_kind public.cargo_kind;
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

  select o.cargo_kind into v_kind from public.orders o where o.id = v_t.order_id;
  if p_status = 'to_loading' then
    if v_kind = 'cars' and not exists (select 1 from public.cars c where c.trip_id = p_trip) then
      perform app.fail('NO_CARS');
    end if;
    if v_kind = 'general' and coalesce(v_t.planned_qty, 0) <= 0 then
      perform app.fail('NO_CARGO');
    end if;
  end if;
  if p_status = 'in_transit' then
    if not exists (select 1 from public.trip_media m where m.trip_id = p_trip and m.kind = 'loading_video') then
      perform app.fail('VIDEO_REQUIRED');
    end if;
    if v_t.waybill_required and not exists (
         select 1 from public.trip_media m where m.trip_id = p_trip and m.kind::text = 'loading_waybill') then
      perform app.fail('WAYBILL_REQUIRED');
    end if;
    if p_loaded_qty is not null and p_loaded_qty <= 0 then
      perform app.fail('VALIDATION', 'loaded_qty');
    end if;
    update public.trips
       set loaded_qty = case when v_kind = 'general' then coalesce(p_loaded_qty, loaded_qty) else loaded_qty end,
           seal_no = coalesce(nullif(trim(p_seal_no), ''), seal_no)
     where id = p_trip;
  end if;
  if p_status = 'unloaded' then
    if not exists (select 1 from public.trip_media m where m.trip_id = p_trip and m.kind = 'unloading_video') then
      perform app.fail('VIDEO_REQUIRED');
    end if;
    if v_t.waybill_required and not exists (
         select 1 from public.trip_media m where m.trip_id = p_trip and m.kind::text = 'unloading_waybill') then
      perform app.fail('WAYBILL_REQUIRED');
    end if;
  end if;

  perform app.apply_trip_status(p_trip, p_status, p_at, p_lat, p_lon, false);
  -- a fact different from the plan re-plans the trucks not loaded yet (auto mode)
  if p_status = 'in_transit' and v_kind = 'general' and p_loaded_qty is not null then
    perform app.redistribute(v_t.order_id);
  end if;
end $$;

-- BR-26: register an uploaded video or waybill photo (file goes to bucket trip-media first)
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
begin
  perform app.require_role('driver');
  select * into v_t from public.trips where id = p_trip and driver_id = auth.uid();
  if v_t.id is null then perform app.fail('NOT_FOUND'); end if;
  if v_kind not in ('loading_video', 'unloading_video', 'loading_waybill', 'unloading_waybill') then
    perform app.fail('VALIDATION', 'kind');
  end if;
  if split_part(p_path, '/', 1) <> p_trip::text then perform app.fail('INVALID_PATH'); end if;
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
  if v_kind like '%waybill' and (select count(*) from public.trip_media m where m.trip_id = p_trip and m.kind = p_kind)
                                >= app.setting_num('waybill_photos_max', 4) then
    perform app.fail('TOO_MANY_PHOTOS');
  end if;

  insert into public.trip_media (trip_id, kind, storage_path, recorded_at, lat, lon, duration_s, size_bytes, uploaded_by)
  values (p_trip, p_kind, p_path, least(coalesce(p_recorded_at, now()), now()), p_lat, p_lon,
          case when v_kind like '%video' then p_duration end, p_size, auth.uid())
  on conflict (storage_path) do nothing
  returning id into v_id;

  if v_id is null then
    select m.id into v_id from public.trip_media m where m.storage_path = p_path;
  end if;
  return v_id;
end $$;

-- A-7 publish: general cargo needs a quantity; only drivers whose truck fits are notified
create or replace function public.staff_publish_order(p_order uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare v_o public.orders;
begin
  perform app.require_role('dispatcher', 'admin');
  select * into v_o from public.orders where id = p_order for update;
  if v_o.id is null then perform app.fail('NOT_FOUND'); end if;
  if v_o.status <> 'draft' then perform app.fail('INVALID_STATE', v_o.status::text); end if;
  if app.order_quantity(p_order) <= 0 then
    perform app.fail(case when v_o.cargo_kind = 'cars' then 'NO_CARS' else 'NO_CARGO' end);
  end if;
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
  join public.trucks tr on tr.driver_id = dp.driver_id
  where dp.verification_status = 'verified' and p.status = 'active'
    and app.truck_fits_order(tr.id, v_o.id);

  perform app.audit('order', p_order::text, 'publish');
end $$;

-- BR-24 (rev.): the dispatcher sets a truck's plan (<= capacity) before it is loaded
create or replace function public.staff_set_trip_plan(p_trip uuid, p_qty numeric) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_t public.trips;
  v_kind public.cargo_kind;
begin
  perform app.require_role('dispatcher', 'admin');
  select * into v_t from public.trips where id = p_trip for update;
  if v_t.id is null then perform app.fail('NOT_FOUND'); end if;
  select o.cargo_kind into v_kind from public.orders o where o.id = v_t.order_id;
  if v_kind <> 'general' then perform app.fail('NOT_GENERAL_ORDER'); end if;
  if v_t.status not in ('formed', 'to_loading', 'at_loading') then perform app.fail('INVALID_STATE', v_t.status::text); end if;
  if p_qty is null or p_qty < 0 then perform app.fail('VALIDATION', 'qty'); end if;
  if p_qty > v_t.capacity then perform app.fail('CAPACITY_EXCEEDED'); end if;

  perform app.mark_rpc();
  update public.trips set planned_qty = p_qty where id = p_trip;
  update public.orders set manual_distribution = true where id = v_t.order_id;
  perform app.unmark_rpc();
  perform app.redistribute(v_t.order_id);
  perform app.audit('trip', p_trip::text, 'set_plan', jsonb_build_object('from', v_t.planned_qty, 'to', p_qty));
end $$;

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

create or replace function public.staff_set_trip_rate(p_trip uuid, p_amount numeric) returns void
language plpgsql security definer set search_path = '' as $$
declare v_t public.trips;
begin
  perform app.require_role('dispatcher', 'admin');
  if p_amount is not null and not app.prices_enabled() then perform app.fail('PRICES_DISABLED'); end if;
  select * into v_t from public.trips where id = p_trip;
  if v_t.id is null then perform app.fail('NOT_FOUND'); end if;
  if v_t.status in ('closed', 'cancelled') then perform app.fail('INVALID_STATE', v_t.status::text); end if;
  if p_amount is not null and p_amount < 0 then perform app.fail('VALIDATION', 'amount'); end if;
  update public.trips set rate_override = p_amount where id = p_trip;
  perform app.audit('trip', p_trip::text, 'set_rate', jsonb_build_object('from', v_t.rate_override, 'to', p_amount));
end $$;

-- BR-43: payout "settled" without an amount (works in both modes)
create or replace function public.staff_mark_payout_settled(p_payout uuid, p_comment text default null) returns void
language plpgsql security definer set search_path = '' as $$
declare v_p public.payouts;
begin
  perform app.require_role('dispatcher', 'admin');
  select * into v_p from public.payouts where id = p_payout for update;
  if v_p.id is null then perform app.fail('NOT_FOUND'); end if;
  if v_p.status <> 'to_pay' then perform app.fail('INVALID_STATE', v_p.status::text); end if;
  update public.payouts
     set status = 'paid', paid_at = now(), paid_by = auth.uid(), settled_at = now(), settled_by = auth.uid(),
         comment = nullif(trim(p_comment), '')
   where id = p_payout;
  perform app.notify(v_p.driver_id, 'payout_settled', jsonb_build_object(
    'trip_id', v_p.trip_id, 'order_number',
    (select o.number from public.trips t join public.orders o on o.id = t.order_id where t.id = v_p.trip_id)));
  perform app.audit('payout', p_payout::text, 'settled', jsonb_build_object('comment', p_comment));
end $$;

-- Reports: cargo, plan / fact, no rate when sums are off
create or replace function public.staff_trip_report(p_trip uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  v_t public.trips;
  v_prices boolean := app.prices_enabled();
  v jsonb;
begin
  perform app.require_role('dispatcher', 'admin');
  select * into v_t from public.trips where id = p_trip;
  if v_t.id is null then perform app.fail('NOT_FOUND'); end if;

  select jsonb_build_object(
    'prices_enabled', v_prices,
    'trip', to_jsonb(v_t) - 'rate_override'
            || jsonb_build_object('rate', app.trip_rate(v_t.id), 'queue_no', app.queue_no(v_t.booking_id),
                                  'rate_override', case when v_prices then v_t.rate_override end),
    'order', (select (to_jsonb(o) - 'rate_per_unit')
                     || jsonb_build_object('origin_name', lo.name, 'destination_name', ld.name,
                                           'origin_country', lo.country_code, 'destination_country', ld.country_code,
                                           'rate_per_unit', case when v_prices then o.rate_per_unit end,
                                           'rate_per_car', case when v_prices then o.rate_per_unit end,
                                           'quantity_total', app.order_quantity(o.id),
                                           'body_types', (select coalesce(jsonb_agg(bt.name order by bt.sort), '[]'::jsonb)
                                                          from public.body_types bt where bt.id = any (o.body_type_ids)))
              from public.orders o join public.locations lo on lo.id = o.origin_id
              join public.locations ld on ld.id = o.destination_id where o.id = v_t.order_id),
    'client', (select jsonb_build_object('company_name', c.company_name, 'contact_name', c.contact_name, 'phone', c.phone)
               from public.orders o join public.clients c on c.id = o.client_id where o.id = v_t.order_id),
    'driver', (select jsonb_build_object('full_name', p.full_name, 'phone', p.phone, 'citizenship', dp.citizenship)
               from public.profiles p left join public.driver_profiles dp on dp.driver_id = p.id where p.id = v_t.driver_id),
    'truck', (select to_jsonb(tr) || jsonb_build_object('body_name', bt.name, 'body_code', bt.code)
              from public.trucks tr left join public.body_types bt on bt.id = tr.body_type_id where tr.id = v_t.truck_id),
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
declare
  v jsonb;
  v_prices boolean := app.prices_enabled();
begin
  perform app.require_role('dispatcher', 'admin');
  if not exists (select 1 from public.orders o where o.id = p_order) then perform app.fail('NOT_FOUND'); end if;
  select jsonb_build_object(
    'prices_enabled', v_prices,
    'order', (select (to_jsonb(o) - 'rate_per_unit')
                     || jsonb_build_object('origin_name', lo.name, 'destination_name', ld.name,
                                           'cars_count', app.order_cars_count(o.id),
                                           'quantity_total', app.order_quantity(o.id),
                                           'rate_per_unit', case when v_prices then o.rate_per_unit end,
                                           'rate_per_car', case when v_prices then o.rate_per_unit end)
              from public.orders o join public.locations lo on lo.id = o.origin_id
              join public.locations ld on ld.id = o.destination_id where o.id = p_order),
    'client', (select jsonb_build_object('company_name', c.company_name, 'contact_name', c.contact_name, 'phone', c.phone)
               from public.orders o join public.clients c on c.id = o.client_id where o.id = p_order),
    'trips', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', t.id, 'queue_no', app.queue_no(t.booking_id), 'status', t.status,
               'driver_name', p.full_name, 'driver_phone', p.phone, 'plate', tr.tractor_plate,
               'cars', (select count(*) from public.cars c where c.trip_id = t.id),
               'capacity', trim_scale(t.capacity), 'planned_qty', trim_scale(t.planned_qty),
               'loaded_qty', trim_scale(t.loaded_qty), 'seal_no', t.seal_no,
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

-- =============================================================================
-- Views
-- =============================================================================
-- v_orders: owner's rights + explicit row filter (B-4). Money: staff always, drivers only with sums on.
create view public.v_orders as
select o.id, o.number, o.client_id, o.origin_id, o.destination_id, o.transit_countries, o.loading_at,
       case when app.is_staff() or (app.current_role() = 'driver' and app.prices_enabled()) then o.rate_per_unit end as rate_per_unit,
       case when app.is_staff() or (app.current_role() = 'driver' and app.prices_enabled()) then o.rate_per_unit end as rate_per_car,
       case when app.is_staff() or app.current_role() = 'driver' then o.deposit_amount end as deposit_amount,
       o.currency, o.status,
       case when app.is_staff() then o.notes end as notes,
       o.created_by, o.created_at, o.updated_at, o.published_at, o.cancelled_at, o.cancel_reason, o.rescheduled_at,
       o.manual_distribution,
       o.cargo_kind, o.unit, o.cargo_name, o.cargo_weight_t, o.cargo_volume_m3, o.dangerous, o.temp_min, o.temp_max,
       o.body_type_ids,
       lo.name as origin_name, lo.country_code as origin_country,
       ld.name as destination_name, ld.country_code as destination_country,
       case when app.is_staff() or o.client_id = app.current_client_id() then c.company_name end as client_name,
       app.order_cars_count(o.id) as cars_count,
       trim_scale(app.order_quantity(o.id)) as quantity,
       app.order_free_capacity(o.id) as free_capacity,
       app.order_qty_moving(o.id) as qty_moving,
       (select count(*) from public.trips t where t.order_id = o.id and t.status <> 'cancelled')::int as trips_count,
       (select count(*) from public.trips t where t.order_id = o.id
         and t.status in ('in_transit', 'arrived', 'unloaded', 'disputed', 'closed'))::int as trips_moving,
       (select count(*) from public.trips t where t.order_id = o.id and t.status = 'closed')::int as trips_closed,
       case when app.is_staff() then
         (select count(*) from public.bookings b where b.order_id = o.id and b.status = 'on_review')::int end as receipts_pending,
       (select count(*) from public.bookings b where b.order_id = o.id and b.status = 'reserve')::int as reserve_count
from public.orders o
join public.locations lo on lo.id = o.origin_id
join public.locations ld on ld.id = o.destination_id
left join public.clients c on c.id = o.client_id
where app.can_view_order(o.id);

create view public.v_trips with (security_invoker = true) as
select t.id, t.order_id, t.booking_id, t.driver_id, t.truck_id, trim_scale(t.capacity) as capacity, t.status,
       t.client_decision, t.client_comment, t.decided_at, t.decided_by, t.dispute_resolution, t.closed_at, t.closed_by,
       t.cancel_reason, t.loaded_at, t.unloaded_at, t.last_lat, t.last_lon, t.last_point_at, t.last_battery,
       t.created_at, t.updated_at,
       trim_scale(t.planned_qty) as planned_qty, trim_scale(t.loaded_qty) as loaded_qty, t.seal_no, t.waybill_required,
       o.number as order_number, o.client_id, o.loading_at, o.currency,
       o.origin_id, o.destination_id, o.transit_countries,
       o.cargo_kind, o.unit, o.cargo_name, o.dangerous, o.temp_min, o.temp_max,
       lo.name as origin_name, ld.name as destination_name,
       p.full_name as driver_name, p.phone as driver_phone,
       tr.tractor_plate, tr.trailer_plate, tr.model as truck_model,
       tr.body_type_id, bt.code as body_code, bt.name as body_name,
       (select count(*) from public.cars c where c.trip_id = t.id)::int as cars_count,
       case when app.is_staff() or t.driver_id = auth.uid() then app.trip_rate(t.id) end as rate,
       app.queue_no(t.booking_id) as queue_no
from public.trips t
join public.orders o on o.id = t.order_id
join public.locations lo on lo.id = o.origin_id
join public.locations ld on ld.id = o.destination_id
left join public.profiles p on p.id = t.driver_id
left join public.trucks tr on tr.id = t.truck_id
left join public.body_types bt on bt.id = tr.body_type_id;

create view public.v_queue with (security_invoker = true) as
select b.id, b.order_id, b.driver_id, b.truck_id, trim_scale(b.capacity) as capacity, b.status, b.hold_expires_at,
       b.offer_expires_at, b.receipt_path, b.receipt_uploaded_at, b.queue_sort, b.reserve_sort, b.reviewed_by,
       b.reviewed_at, b.reject_reason, b.free_cancel, b.cancelled_at, b.cancel_reason, b.created_at, b.updated_at,
       app.order_number(b.order_id) as order_number,
       app.queue_no(b.id) as queue_no,
       app.reserve_no(b.id) as reserve_no,
       p.full_name as driver_name, p.phone as driver_phone,
       tr.tractor_plate, tr.trailer_plate,
       tr.body_type_id, bt.code as body_code, bt.name as body_name,
       d.id as deposit_id, d.status as deposit_status, d.amount as deposit_amount,
       t.id as trip_id, t.status as trip_status,
       trim_scale(t.planned_qty) as planned_qty, trim_scale(t.loaded_qty) as loaded_qty,
       (select count(*) from public.cars c where c.trip_id = t.id)::int as cars_count
from public.bookings b
left join public.profiles p on p.id = b.driver_id
left join public.trucks tr on tr.id = b.truck_id
left join public.body_types bt on bt.id = tr.body_type_id
left join public.deposits d on d.booking_id = b.id
left join public.trips t on t.booking_id = b.id;

create view public.v_drivers with (security_invoker = true) as
select p.id, p.phone, p.full_name, p.status, p.blocked_reason, p.language, p.created_at,
       dp.citizenship, dp.extra_contact, dp.verification_status, dp.verified_at, dp.offer_accepted_at,
       tr.id as truck_id, tr.tractor_plate, tr.trailer_plate, tr.model as truck_model, tr.capacity_cars,
       tr.body_type_id, bt.code as body_code, bt.name as body_name,
       tr.payload_t, tr.volume_m3, tr.pallets, tr.container_ft,
       (select count(*) from public.driver_documents d where d.driver_id = p.id and d.status = 'pending')::int as docs_pending,
       app.driver_has_adr(p.id) as has_adr
from public.profiles p
join public.driver_profiles dp on dp.driver_id = p.id
left join public.trucks tr on tr.driver_id = p.id
left join public.body_types bt on bt.id = tr.body_type_id
where p.role = 'driver';

create view public.v_payouts with (security_invoker = true) as
select py.*, t.order_id, o.number as order_number, p.full_name as driver_name, p.phone as driver_phone,
       tr.tractor_plate
from public.payouts py
join public.trips t on t.id = py.trip_id
join public.orders o on o.id = t.order_id
left join public.profiles p on p.id = py.driver_id
left join public.trucks tr on tr.id = t.truck_id;

grant select on public.v_orders, public.v_trips, public.v_queue, public.v_drivers, public.v_payouts to authenticated;
revoke all on public.v_orders, public.v_trips, public.v_queue, public.v_drivers, public.v_payouts from anon;

grant execute on function app.driver_body(uuid), app.driver_has_adr(uuid) to authenticated, service_role;

-- -----------------------------------------------------------------------------
-- Function privileges for the new / re-created RPC
-- -----------------------------------------------------------------------------
revoke execute on function public.orders_feed(), public.driver_my_bookings(),
  public.driver_save_truck(text, text, text, int, uuid, numeric, numeric, int, int),
  public.driver_set_trip_status(uuid, public.trip_status, timestamptz, double precision, double precision, numeric, text),
  public.staff_set_trip_plan(uuid, numeric), public.staff_mark_payout_settled(uuid, text)
  from public, anon;
grant execute on function public.orders_feed(), public.driver_my_bookings(),
  public.driver_save_truck(text, text, text, int, uuid, numeric, numeric, int, int),
  public.driver_set_trip_status(uuid, public.trip_status, timestamptz, double precision, double precision, numeric, text),
  public.staff_set_trip_plan(uuid, numeric), public.staff_mark_payout_settled(uuid, text)
  to authenticated, service_role;
