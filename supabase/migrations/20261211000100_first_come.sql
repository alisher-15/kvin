-- backward_compatible: true
-- =============================================================================
-- «Кто первый взял, тот и везёт» (решение заказчика, встреча 11.12.2026)
--
--   FC-1  Заказ публикуется, пуш уходит всем свободным водителям, чья машина подходит.
--         Первый, кто нажал «Принять», занимает место (бронь, как раньше; строка заказа
--         блокируется FOR UPDATE, поэтому двое одно место не возьмут).
--   FC-2  Очередь погрузки и раздача авто идут по времени принятия, а не по времени чека.
--   FC-3  Резерва нет: освободившееся место (отказ, истёкшая бронь, отклонённый чек, неявка)
--         снова уходит в ленту, и подходящие свободные водители получают пуш.
--   FC-4  Залог вносится переводом и подтверждается по чеку, как раньше. Отказ водителя
--         после оплаты залога (чек загружен) = залог сгорает, без правила 72 ч.
--         Владелец компании (админы) и менеджер заказа получают пуш «водитель отказался».
--   FC-5  У каждого заказа свой менеджер (по умолчанию менеджер клиента). Его имя и телефон
--         водитель видит после подтверждения залога.
--   FC-6  Блок по времени погрузки (нельзя принять или опубликовать заказ, если время
--         погрузки прошло) теперь настройка, по умолчанию выключен.
--
-- Старый порядок (очередь по чеку, резерв, правило 72 ч) не удалён: settings.order_mode =
-- "queue" возвращает его целиком. settings.loading_time_lock = true возвращает блок по времени.
-- =============================================================================

insert into public.settings (key, value) values
  ('order_mode', '"first_come"'),
  ('loading_time_lock', 'false')
on conflict (key) do nothing;

create or replace function app.first_come() returns boolean
language sql stable security definer set search_path = '' as $$
  select coalesce((select s.value #>> '{}' from public.settings s where s.key = 'order_mode'), 'first_come') <> 'queue'
$$;

create or replace function app.loading_time_lock() returns boolean
language sql stable security definer set search_path = '' as $$
  select coalesce((select (s.value #>> '{}')::boolean from public.settings s where s.key = 'loading_time_lock'), false)
$$;

-- Is the order closed for booking because its loading time has passed?
create or replace function app.loading_locked(p_loading_at timestamptz) returns boolean
language sql stable security definer set search_path = '' as $$
  select app.loading_time_lock() and p_loading_at <= now()
$$;

-- =============================================================================
-- FC-5. Manager of a client / of an order
-- =============================================================================
alter table public.clients add column manager_id uuid references public.profiles (id) on delete set null;
alter table public.orders add column manager_id uuid references public.profiles (id) on delete set null;
create index orders_manager_idx on public.orders (manager_id) where manager_id is not null;

create or replace function app.manager_check() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.manager_id is not null and not exists (
       select 1 from public.profiles p where p.id = new.manager_id and p.role in ('dispatcher', 'admin')) then
    perform app.fail('MANAGER_NOT_STAFF');
  end if;
  if tg_table_name = 'orders' and tg_op = 'INSERT' and new.manager_id is null then
    new.manager_id := (select c.manager_id from public.clients c where c.id = new.client_id);
  end if;
  return new;
end $$;

create trigger manager_check before insert or update of manager_id on public.clients
  for each row execute function app.manager_check();
create trigger manager_check before insert or update of manager_id, client_id on public.orders
  for each row execute function app.manager_check();

-- Contact the driver calls about an order: its manager, otherwise the company phone from settings.
create or replace function app.order_manager(p_order uuid) returns table (name text, phone text)
language sql stable security definer set search_path = '' as $$
  select p.full_name,
         coalesce(p.phone, (select s.value #>> '{}' from public.settings s where s.key = 'dispatcher_phone'))
  from public.orders o left join public.profiles p on p.id = o.manager_id
  where o.id = p_order
$$;

-- Staff phone (manager's number shown to drivers). Admin for anyone, staff for themselves.
create or replace function public.staff_set_phone(p_user uuid, p_phone text)
returns void language plpgsql security definer set search_path = '' as $$
declare
  v_phone text := nullif(regexp_replace(coalesce(p_phone, ''), '\D', '', 'g'), '');
begin
  perform app.require_role('dispatcher', 'admin');
  if p_user <> auth.uid() and not app.is_admin() then perform app.fail('NOT_ALLOWED'); end if;
  if not exists (select 1 from public.profiles p where p.id = p_user and p.role in ('dispatcher', 'admin')) then
    perform app.fail('NOT_FOUND');
  end if;
  if v_phone is not null and length(v_phone) not between 10 and 15 then perform app.fail('VALIDATION', 'phone'); end if;
  begin
    update public.profiles set phone = v_phone where id = p_user;
  exception when unique_violation then
    perform app.fail('PHONE_TAKEN');
  end;
  perform app.audit('profile', p_user::text, 'set_phone', jsonb_build_object('phone', v_phone));
end $$;

-- Staff list for the manager picker.
create or replace function public.staff_managers()
returns table (id uuid, full_name text, phone text, role public.user_role)
language plpgsql stable security definer set search_path = '' as $$
begin
  perform app.require_role('dispatcher', 'admin');
  return query
  select p.id, p.full_name, p.phone, p.role from public.profiles p
  where p.role in ('dispatcher', 'admin') and p.status = 'active'
  order by p.full_name;
end $$;

-- v_orders: + manager (columns appended at the end, the view keeps its old columns)
create or replace view public.v_orders as
 SELECT o.id,
    o.number,
    o.client_id,
    o.origin_id,
    o.destination_id,
    o.transit_countries,
    o.loading_at,
        CASE
            WHEN app.is_staff() OR app."current_role"() = 'driver'::user_role AND app.prices_enabled() THEN o.rate_per_unit
            ELSE NULL::numeric
        END AS rate_per_unit,
        CASE
            WHEN app.is_staff() OR app."current_role"() = 'driver'::user_role AND app.prices_enabled() THEN o.rate_per_unit
            ELSE NULL::numeric
        END AS rate_per_car,
        CASE
            WHEN app.is_staff() OR app."current_role"() = 'driver'::user_role THEN o.deposit_amount
            ELSE NULL::numeric
        END AS deposit_amount,
    o.currency,
    o.status,
        CASE
            WHEN app.is_staff() THEN o.notes
            ELSE NULL::text
        END AS notes,
    o.created_by,
    o.created_at,
    o.updated_at,
    o.published_at,
    o.cancelled_at,
    o.cancel_reason,
    o.rescheduled_at,
    o.manual_distribution,
    o.cargo_kind,
    o.unit,
    o.cargo_name,
    o.cargo_weight_t,
    o.cargo_volume_m3,
    o.dangerous,
    o.temp_min,
    o.temp_max,
    o.body_type_ids,
    lo.name AS origin_name,
    lo.country_code AS origin_country,
    ld.name AS destination_name,
    ld.country_code AS destination_country,
        CASE
            WHEN app.is_staff() OR o.client_id = app.current_client_id() THEN c.company_name
            ELSE NULL::text
        END AS client_name,
    app.order_cars_count(o.id) AS cars_count,
    trim_scale(app.order_quantity(o.id)) AS quantity,
    app.order_free_capacity(o.id) AS free_capacity,
    app.order_qty_moving(o.id) AS qty_moving,
    (( SELECT count(*) AS count
           FROM trips t
          WHERE t.order_id = o.id AND t.status <> 'cancelled'::trip_status))::integer AS trips_count,
    (( SELECT count(*) AS count
           FROM trips t
          WHERE t.order_id = o.id AND (t.status = ANY (ARRAY['in_transit'::trip_status, 'arrived'::trip_status, 'unloaded'::trip_status, 'disputed'::trip_status, 'closed'::trip_status]))))::integer AS trips_moving,
    (( SELECT count(*) AS count
           FROM trips t
          WHERE t.order_id = o.id AND t.status = 'closed'::trip_status))::integer AS trips_closed,
        CASE
            WHEN app.is_staff() THEN (( SELECT count(*) AS count
               FROM bookings b
              WHERE b.order_id = o.id AND b.status = 'on_review'::booking_status))::integer
            ELSE NULL::integer
        END AS receipts_pending,
    (( SELECT count(*) AS count
           FROM bookings b
          WHERE b.order_id = o.id AND b.status = 'reserve'::booking_status))::integer AS reserve_count,
        CASE WHEN app.is_staff() THEN o.manager_id END AS manager_id,
        CASE WHEN app.is_staff() THEN mp.full_name END AS manager_name
   FROM orders o
     JOIN locations lo ON lo.id = o.origin_id
     JOIN locations ld ON ld.id = o.destination_id
     LEFT JOIN clients c ON c.id = o.client_id
     LEFT JOIN profiles mp ON mp.id = o.manager_id
  WHERE app.can_view_order(o.id);

-- =============================================================================
-- Notifications to the company owner (admins) and the order's manager
-- =============================================================================
create or replace function app.notify_owner(p_order uuid, p_type text, p_params jsonb)
returns void language sql security definer set search_path = '' as $$
  insert into public.notifications (user_id, type, params)
  select p.id, p_type, coalesce(p_params, '{}') from public.profiles p
  where p.status = 'active'
    and (p.role = 'admin' or p.id = (select o.manager_id from public.orders o where o.id = p_order));
$$;

-- FC-3: a place became free again -> push to every free driver whose truck fits.
-- p_except: the driver who just left the place (no push to them).
create or replace function app.reopen_order(p_order uuid, p_except uuid default null)
returns void language plpgsql security definer set search_path = '' as $$
declare
  v_o public.orders;
  v_free numeric;
begin
  select * into v_o from public.orders o where o.id = p_order;
  if v_o.id is null or v_o.status not in ('published', 'staffed', 'in_progress') or app.loading_locked(v_o.loading_at) then
    return;
  end if;
  v_free := app.order_free_capacity(p_order);
  if v_free <= 0 then return; end if;

  insert into public.notifications (user_id, type, params)
  select dp.driver_id, 'order_reopened', jsonb_build_object(
           'order_id', v_o.id, 'order_number', v_o.number, 'loading_at', v_o.loading_at,
           'origin', (select l.name from public.locations l where l.id = v_o.origin_id),
           'destination', (select l.name from public.locations l where l.id = v_o.destination_id))
  from public.driver_profiles dp
  join public.profiles p on p.id = dp.driver_id
  join public.trucks tr on tr.driver_id = dp.driver_id
  where dp.verification_status = 'verified' and p.status = 'active'
    and dp.driver_id is distinct from p_except
    and app.truck_fits_order(tr.id, v_o.id)
    and not exists (select 1 from public.bookings b where b.driver_id = dp.driver_id and not b.on_trip
                    and b.status in ('hold', 'on_review', 'confirmed', 'reserve', 'reserve_offered'));
end $$;

-- FC-3: in first-come mode free capacity goes back to everybody instead of the reserve list.
create or replace function app.capacity_changed(p_order uuid)
returns void language plpgsql security definer set search_path = '' as $$
begin
  perform app.redistribute(p_order);
  if app.first_come() then
    perform app.refresh_order_status(p_order);
    perform app.reopen_order(p_order, nullif(current_setting('app.reopen_except', true), '')::uuid);
  else
    perform app.offer_reserve(p_order);
  end if;
  perform app.refresh_order_status(p_order);
end $$;


-- Timers as before; the driver whose hold or offer expired is not pushed about the same place.
create or replace function app.tick()
returns void language plpgsql security definer set search_path = '' as $$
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
    perform set_config('app.reopen_except', r.driver_id::text, true);
    perform app.capacity_changed(r.order_id);
    perform set_config('app.reopen_except', '', true);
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

-- =============================================================================
-- FC-4: deposit forfeits when the driver refuses after paying it (first-come mode)
-- =============================================================================
create or replace function app.deposit_refundable(p_booking uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select b.free_cancel or (not app.first_come() and now() <= app.free_cancel_deadline(b.order_id))
  from public.bookings b where b.id = p_booking
$$;

create or replace function public.driver_cancel_preview(p_booking uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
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
    'deadline', case when not app.first_come() then app.free_cancel_deadline(v_b.order_id) end,
    'free_cancel', v_b.free_cancel,
    'first_come', app.first_come());
end $$;

create or replace function public.driver_cancel_booking(p_booking uuid, p_reason text default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_b public.bookings;
  v_dep public.deposit_status;
  v_params jsonb;
  v_owner_type text;
begin
  perform app.require_role('driver');
  select * into v_b from public.bookings where id = p_booking and driver_id = auth.uid();
  if v_b.id is null then perform app.fail('NOT_FOUND'); end if;

  perform set_config('app.reopen_except', v_b.driver_id::text, true);
  v_dep := app.cancel_booking(p_booking, 'driver', p_reason);
  perform set_config('app.reopen_except', '', true);

  if v_b.status in ('on_review', 'confirmed', 'hold', 'reserve_offered') then
    v_params := jsonb_build_object(
      'order_id', v_b.order_id, 'order_number', app.order_number(v_b.order_id), 'booking_id', v_b.id,
      'driver_name', (select p.full_name from public.profiles p where p.id = v_b.driver_id),
      'deposit_status', v_dep);
    -- FC-4: after the deposit is paid the owner and the manager get "driver refused"
    if app.first_come() and v_b.status in ('on_review', 'confirmed') then
      perform app.notify_owner(v_b.order_id, 'driver_refused', v_params);
      insert into public.notifications (user_id, type, params)
      select p.id, 'booking_cancelled', v_params from public.profiles p
      where p.role = 'dispatcher' and p.status = 'active'
        and p.id is distinct from (select o.manager_id from public.orders o where o.id = v_b.order_id);
    else
      perform app.notify_staff('booking_cancelled', v_params);
    end if;
  end if;
  perform app.audit('booking', p_booking::text, 'driver_cancel',
                    jsonb_build_object('reason', p_reason, 'deposit_status', v_dep));
  return jsonb_build_object('deposit_status', v_dep);
end $$;

-- =============================================================================
-- FC-1 / FC-2 / FC-6: accept, deposit receipt, reserve, publish
-- =============================================================================
create or replace function public.driver_book(p_order uuid)
returns uuid language plpgsql security definer set search_path = '' as $$
declare
  v_uid uuid := auth.uid();
  v_order public.orders;
  v_truck public.trucks;
  v_err text;
  v_id uuid;
begin
  perform app.require_role('driver');
  if not app.driver_eligible(v_uid) then perform app.fail('NOT_ELIGIBLE'); end if;
  -- the row lock serialises concurrent accepts of one order: the second driver sees the
  -- capacity already taken by the first
  select * into v_order from public.orders where id = p_order for update;
  if v_order.id is null then perform app.fail('NOT_FOUND'); end if;
  if v_order.status not in ('published', 'staffed', 'in_progress') then perform app.fail('ORDER_NOT_OPEN'); end if;
  if (app.first_come() and app.loading_locked(v_order.loading_at))
     or (not app.first_come() and v_order.loading_at <= now()) then
    perform app.fail('LOADING_PASSED');
  end if;
  select * into v_truck from public.trucks where driver_id = v_uid;
  v_err := app.truck_fit_error(v_truck.id, p_order);
  if v_err is not null then perform app.fail(v_err); end if;
  if app.order_free_capacity(p_order) <= 0 then perform app.fail('NO_CAPACITY'); end if;

  begin
    insert into public.bookings (order_id, driver_id, truck_id, capacity, status, hold_expires_at, queue_sort)
    values (p_order, v_uid, v_truck.id, app.truck_capacity(v_truck.id, v_order.unit), 'hold',
            now() + make_interval(mins => app.setting_num('hold_minutes', 30)::int),
            -- FC-2: the queue follows the moment the order was accepted
            case when app.first_come() then extract(epoch from clock_timestamp()) end)
    returning id into v_id;
  exception when unique_violation then
    perform app.fail('ALREADY_ENGAGED');
  end;

  perform app.refresh_order_status(p_order);
  return v_id;
end $$;

create or replace function public.driver_join_reserve(p_order uuid)
returns uuid language plpgsql security definer set search_path = '' as $$
declare
  v_uid uuid := auth.uid();
  v_order public.orders;
  v_truck public.trucks;
  v_err text;
  v_id uuid;
begin
  perform app.require_role('driver');
  if app.first_come() then perform app.fail('RESERVE_DISABLED'); end if;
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

create or replace function public.driver_submit_receipt(p_booking uuid, p_path text)
returns void language plpgsql security definer set search_path = '' as $$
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
         -- BR-11 (queue mode): the receipt time decides the queue; FC-2: the accept time stays
         queue_sort = case when app.first_come() and v_b.queue_sort is not null then v_b.queue_sort
                           else extract(epoch from clock_timestamp()) end
   where id = v_b.id;

  insert into public.deposits (booking_id, order_id, driver_id, amount)
  values (v_b.id, v_b.order_id, v_b.driver_id, v_order.deposit_amount)
  on conflict (booking_id) do update set status = 'pending', amount = excluded.amount;

  perform app.notify_staff('receipt_review', jsonb_build_object(
    'order_id', v_order.id, 'order_number', v_order.number, 'booking_id', v_b.id,
    'driver_name', (select p.full_name from public.profiles p where p.id = v_b.driver_id)));
end $$;

create or replace function public.staff_publish_order(p_order uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare v_o public.orders;
begin
  perform app.require_role('dispatcher', 'admin');
  select * into v_o from public.orders where id = p_order for update;
  if v_o.id is null then perform app.fail('NOT_FOUND'); end if;
  if v_o.status <> 'draft' then perform app.fail('INVALID_STATE', v_o.status::text); end if;
  if app.order_quantity(p_order) <= 0 then
    perform app.fail(case when v_o.cargo_kind = 'cars' then 'NO_CARS' else 'NO_CARGO' end);
  end if;
  if (app.first_come() and app.loading_locked(v_o.loading_at))
     or (not app.first_come() and v_o.loading_at <= now()) then
    perform app.fail('LOADING_PASSED');
  end if;

  perform app.mark_rpc();
  update public.orders set status = 'published', published_at = now() where id = p_order;
  perform app.unmark_rpc();
  perform app.refresh_order_status(p_order);

  -- FC-1: push to every verified driver whose truck fits (in first-come mode: only free drivers)
  insert into public.notifications (user_id, type, params)
  select dp.driver_id, 'order_published', jsonb_build_object(
           'order_id', v_o.id, 'order_number', v_o.number, 'loading_at', v_o.loading_at,
           'origin', (select l.name from public.locations l where l.id = v_o.origin_id),
           'destination', (select l.name from public.locations l where l.id = v_o.destination_id))
  from public.driver_profiles dp join public.profiles p on p.id = dp.driver_id
  join public.trucks tr on tr.driver_id = dp.driver_id
  where dp.verification_status = 'verified' and p.status = 'active'
    and app.truck_fits_order(tr.id, v_o.id)
    and (not app.first_come() or not exists (
          select 1 from public.bookings b where b.driver_id = dp.driver_id and not b.on_trip
            and b.status in ('hold', 'on_review', 'confirmed', 'reserve', 'reserve_offered')));

  perform app.audit('order', p_order::text, 'publish');
end $$;

-- Feed: in first-come mode an order nobody can take any more disappears (like a taken taxi
-- order), unless it is the driver's own; the loading-time lock is a setting.
create or replace function public.orders_feed()
returns table (id uuid, number bigint, status public.order_status, origin_name jsonb, origin_country text,
               destination_name jsonb, destination_country text, transit_countries text[], loading_at timestamptz,
               rate_per_car numeric, rate_per_unit numeric, deposit_amount numeric, currency text, cars_count int,
               free_capacity numeric, reserve_count int, my_booking_id uuid, my_booking_status public.booking_status,
               cargo_kind public.cargo_kind, unit public.cargo_unit, quantity numeric, cargo_name text,
               cargo_weight_t numeric, cargo_volume_m3 numeric, dangerous boolean, temp_min numeric, temp_max numeric,
               body_type_ids uuid[], my_capacity numeric)
language plpgsql stable security definer set search_path = '' as $$
declare
  v_truck uuid := (select t.id from public.trucks t where t.driver_id = auth.uid());
  v_prices boolean := app.prices_enabled();
  v_fc boolean := app.first_come();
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
  where o.status in ('published', 'staffed', 'in_progress')
    and (case when v_fc then not app.loading_locked(o.loading_at) else o.loading_at > now() end)
    and (v_truck is null or mb.id is not null or app.truck_fits_order(v_truck, o.id))
    and (not v_fc or app.order_free_capacity(o.id) > 0
         or mb.status in ('hold', 'on_review', 'confirmed', 'reserve', 'reserve_offered'))
  order by o.loading_at;
end $$;

-- Driver's bookings: + manager name and phone once the deposit is confirmed (FC-5).
drop function public.driver_my_bookings();
create function public.driver_my_bookings()
returns table (id uuid, order_id uuid, order_number bigint, origin_name jsonb, destination_name jsonb,
               loading_at timestamptz, status public.booking_status, capacity numeric, hold_expires_at timestamptz,
               offer_expires_at timestamptz, queue_no int, reserve_no int, reject_reason text, cancel_reason text,
               deposit_amount numeric, deposit_status public.deposit_status, trip_id uuid, trip_status public.trip_status,
               rate numeric, cars_count int, free_cancel_deadline timestamptz, refundable_now boolean,
               created_at timestamptz, payout_total numeric, payout_status public.payout_status,
               cargo_kind public.cargo_kind, unit public.cargo_unit, cargo_name text, planned_qty numeric,
               loaded_qty numeric, payout_settled_at timestamptz, payout_deduction numeric,
               payout_deduction_reason text, manager_name text, manager_phone text, first_come boolean)
language plpgsql stable security definer set search_path = '' as $$
declare v_fc boolean := app.first_come();
begin
  perform app.require_role('driver');
  return query
  select b.id, b.order_id, o.number, lo.name, ld.name, o.loading_at,
         b.status, trim_scale(b.capacity), b.hold_expires_at, b.offer_expires_at,
         app.queue_no(b.id), app.reserve_no(b.id), b.reject_reason, b.cancel_reason,
         coalesce(d.amount, o.deposit_amount), d.status,
         t.id, t.status, case when t.id is not null then app.trip_rate(t.id) end,
         (select count(*)::int from public.cars c where c.trip_id = t.id),
         case when not v_fc then app.free_cancel_deadline(b.order_id) end, app.deposit_refundable(b.id), b.created_at,
         py.total, py.status,
         o.cargo_kind, o.unit, o.cargo_name, trim_scale(t.planned_qty), trim_scale(t.loaded_qty),
         py.settled_at, nullif(py.deduction_amount, 0), py.deduction_reason,
         case when b.status in ('confirmed', 'completed') then m.name end,
         case when b.status in ('confirmed', 'completed') then m.phone end,
         v_fc
  from public.bookings b
  join public.orders o on o.id = b.order_id
  join public.locations lo on lo.id = o.origin_id
  join public.locations ld on ld.id = o.destination_id
  left join public.deposits d on d.booking_id = b.id
  left join public.trips t on t.booking_id = b.id
  left join public.payouts py on py.trip_id = t.id
  left join lateral app.order_manager(b.order_id) m on true
  where b.driver_id = auth.uid()
  order by b.created_at desc;
end $$;

-- =============================================================================
-- Privileges
-- =============================================================================
revoke execute on function public.driver_my_bookings(), public.staff_set_phone(uuid, text), public.staff_managers()
  from public, anon;
grant execute on function public.driver_my_bookings(), public.staff_set_phone(uuid, text), public.staff_managers()
  to authenticated, service_role;
revoke execute on function app.notify_owner(uuid, text, jsonb), app.reopen_order(uuid, uuid)
  from public, anon, authenticated;
grant execute on function app.first_come(), app.loading_time_lock(), app.loading_locked(timestamptz),
  app.order_manager(uuid) to authenticated, service_role;
