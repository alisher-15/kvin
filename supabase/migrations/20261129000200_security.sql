-- =============================================================================
-- Role helpers + Row Level Security
-- Principle: reads go through RLS-protected tables/views; business writes go
-- through SECURITY DEFINER RPC functions (see 20261129000400_rpc.sql).
-- Staff may CRUD reference data (orders draft fields, cars, clients, locations,
-- document types, settings) directly; guards in triggers protect invariants.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- Helpers (SECURITY DEFINER => no RLS recursion)
-- -----------------------------------------------------------------------------
create or replace function app.current_role() returns public.user_role
language sql stable security definer set search_path = '' as $$
  select p.role from public.profiles p where p.id = auth.uid() and p.status = 'active'
$$;

create or replace function app.is_staff() returns boolean
language sql stable security definer set search_path = '' as $$
  select coalesce(app.current_role() in ('dispatcher', 'admin'), false)
$$;

create or replace function app.is_admin() returns boolean
language sql stable security definer set search_path = '' as $$
  select coalesce(app.current_role() = 'admin', false)
$$;

create or replace function app.current_client_id() returns uuid
language sql stable security definer set search_path = '' as $$
  select p.client_id from public.profiles p
  where p.id = auth.uid() and p.role = 'client' and p.status = 'active'
$$;

create or replace function app.try_uuid(p text) returns uuid
language plpgsql immutable as $$
begin
  return p::uuid;
exception when others then
  return null;
end $$;

create or replace function app.can_view_order(p_order uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select app.is_staff()
    or exists (select 1 from public.orders o
               where o.id = p_order and o.client_id = app.current_client_id())
    or exists (select 1 from public.bookings b
               where b.order_id = p_order and b.driver_id = auth.uid())
    or (app.current_role() = 'driver'
        and exists (select 1 from public.orders o
                    where o.id = p_order and o.status in ('published', 'staffed', 'in_progress')))
$$;

create or replace function app.can_view_trip(p_trip uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select app.is_staff()
    or exists (select 1 from public.trips t where t.id = p_trip and t.driver_id = auth.uid())
    or exists (select 1 from public.trips t join public.orders o on o.id = t.order_id
               where t.id = p_trip and o.client_id = app.current_client_id())
$$;

create or replace function app.can_view_car(p_car uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select app.is_staff()
    or exists (select 1 from public.cars c join public.orders o on o.id = c.order_id
               where c.id = p_car and o.client_id = app.current_client_id())
    or exists (select 1 from public.cars c join public.trips t on t.id = c.trip_id
               where c.id = p_car and t.driver_id = auth.uid() and t.status <> 'cancelled')
$$;

-- Client may see driver name/phone and truck plates only for trips of its orders.
create or replace function app.client_sees_driver(p_driver uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.trips t join public.orders o on o.id = t.order_id
                 where t.driver_id = p_driver and t.status <> 'cancelled'
                   and o.client_id = app.current_client_id())
$$;

grant execute on function app.current_role(), app.is_staff(), app.is_admin(), app.current_client_id(),
  app.try_uuid(text), app.can_view_order(uuid), app.can_view_trip(uuid), app.can_view_car(uuid),
  app.client_sees_driver(uuid), app.setting_num(text, numeric)
  to authenticated, service_role;

-- -----------------------------------------------------------------------------
-- Enable RLS everywhere
-- -----------------------------------------------------------------------------
do $$
declare t text;
begin
  foreach t in array array['settings', 'clients', 'profiles', 'invitations', 'driver_profiles', 'trucks',
                           'document_types', 'driver_documents', 'locations', 'orders', 'bookings', 'deposits',
                           'trips', 'cars', 'car_documents', 'trip_events', 'trip_media', 'location_points',
                           'payouts', 'notifications', 'device_tokens', 'audit_log', 'dev_sms_outbox']
  loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from anon', t);
  end loop;
end $$;

-- -----------------------------------------------------------------------------
-- Policies
-- -----------------------------------------------------------------------------
-- settings
create policy settings_read on public.settings for select to authenticated using (true);
create policy settings_admin_write on public.settings for all to authenticated
  using (app.is_admin()) with check (app.is_admin());

-- clients
create policy clients_read on public.clients for select to authenticated
  using (app.is_staff() or id = app.current_client_id());
create policy clients_staff_update on public.clients for update to authenticated
  using (app.is_staff()) with check (app.is_staff());

-- profiles
create policy profiles_read on public.profiles for select to authenticated
  using (id = auth.uid() or app.is_staff() or app.client_sees_driver(id));

-- invitations
create policy invitations_staff_read on public.invitations for select to authenticated using (app.is_staff());

-- driver_profiles
create policy driver_profiles_read on public.driver_profiles for select to authenticated
  using (driver_id = auth.uid() or app.is_staff());

-- trucks
create policy trucks_read on public.trucks for select to authenticated
  using (driver_id = auth.uid() or app.is_staff() or app.client_sees_driver(driver_id));

-- document_types
create policy document_types_read on public.document_types for select to authenticated using (true);
create policy document_types_admin_write on public.document_types for all to authenticated
  using (app.is_admin()) with check (app.is_admin());

-- driver_documents (never visible to clients)
create policy driver_documents_read on public.driver_documents for select to authenticated
  using (driver_id = auth.uid() or app.is_staff());

-- locations
create policy locations_read on public.locations for select to authenticated using (true);
create policy locations_staff_write on public.locations for all to authenticated
  using (app.is_staff()) with check (app.is_staff());

-- orders
create policy orders_read on public.orders for select to authenticated using (app.can_view_order(id));
create policy orders_staff_insert on public.orders for insert to authenticated with check (app.is_staff());
create policy orders_staff_update on public.orders for update to authenticated
  using (app.is_staff()) with check (app.is_staff());
create policy orders_staff_delete_draft on public.orders for delete to authenticated
  using (app.is_staff() and status = 'draft');

-- bookings / deposits / payouts: driver sees own, staff all
create policy bookings_read on public.bookings for select to authenticated
  using (driver_id = auth.uid() or app.is_staff());
create policy deposits_read on public.deposits for select to authenticated
  using (driver_id = auth.uid() or app.is_staff());
create policy payouts_read on public.payouts for select to authenticated
  using (driver_id = auth.uid() or app.is_staff());

-- trips and everything hanging off a trip
create policy trips_read on public.trips for select to authenticated using (app.can_view_trip(id));
create policy trip_events_read on public.trip_events for select to authenticated using (app.can_view_trip(trip_id));
create policy trip_media_read on public.trip_media for select to authenticated using (app.can_view_trip(trip_id));
create policy location_points_read on public.location_points for select to authenticated using (app.can_view_trip(trip_id));

-- cars and car documents
create policy cars_read on public.cars for select to authenticated using (app.can_view_car(id));
create policy cars_staff_insert on public.cars for insert to authenticated with check (app.is_staff());
create policy cars_staff_update on public.cars for update to authenticated
  using (app.is_staff()) with check (app.is_staff());
create policy cars_staff_delete on public.cars for delete to authenticated using (app.is_staff());

create policy car_documents_read on public.car_documents for select to authenticated using (app.can_view_car(car_id));
create policy car_documents_staff_write on public.car_documents for all to authenticated
  using (app.is_staff()) with check (app.is_staff());

-- notifications / device tokens: own only (writes via RPC)
create policy notifications_read on public.notifications for select to authenticated using (user_id = auth.uid());
create policy device_tokens_read on public.device_tokens for select to authenticated using (user_id = auth.uid());

-- audit: staff
create policy audit_log_staff_read on public.audit_log for select to authenticated using (app.is_staff());

-- dev_sms_outbox: no policies => only service role / postgres.
grant select, insert on public.dev_sms_outbox to supabase_auth_admin;
