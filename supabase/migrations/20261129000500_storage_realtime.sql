-- =============================================================================
-- Storage buckets (all private, signed URLs only) + Realtime publication
-- Path conventions:
--   driver-docs/{driver_id}/{type_id}/{file}
--   receipts/{driver_id}/{booking_id}/{file}
--   car-docs/{order_id}/{car_id}/{file}
--   trip-media/{trip_id}/{loading|unloading|dispute}/{file}
-- =============================================================================

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types) values
  ('driver-docs', 'driver-docs', false, 15728640, array['image/jpeg', 'image/png', 'image/heic', 'image/webp', 'application/pdf']),
  ('receipts',    'receipts',    false, 10485760, array['image/jpeg', 'image/png', 'image/heic', 'image/webp', 'application/pdf']),
  ('car-docs',    'car-docs',    false, 26214400, array['image/jpeg', 'image/png', 'image/webp', 'application/pdf']),
  ('trip-media',  'trip-media',  false, 52428800, array['video/mp4', 'video/quicktime', 'image/jpeg', 'image/png', 'image/heic', 'image/webp'])
on conflict (id) do nothing;

create or replace function app.path_part(p_name text, p_idx int) returns text
language sql immutable as $$
  select (storage.foldername(p_name))[p_idx]
$$;
grant execute on function app.path_part(text, int) to authenticated, service_role;

-- driver-docs
create policy driver_docs_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'driver-docs' and app.path_part(name, 1) = auth.uid()::text);
create policy driver_docs_update on storage.objects for update to authenticated
  using (bucket_id = 'driver-docs' and app.path_part(name, 1) = auth.uid()::text);
create policy driver_docs_select on storage.objects for select to authenticated
  using (bucket_id = 'driver-docs' and (app.path_part(name, 1) = auth.uid()::text or app.is_staff()));

-- receipts
create policy receipts_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'receipts' and app.path_part(name, 1) = auth.uid()::text);
create policy receipts_select on storage.objects for select to authenticated
  using (bucket_id = 'receipts' and (app.path_part(name, 1) = auth.uid()::text or app.is_staff()));

-- car-docs
create policy car_docs_staff_write on storage.objects for insert to authenticated
  with check (bucket_id = 'car-docs' and app.is_staff());
create policy car_docs_staff_update on storage.objects for update to authenticated
  using (bucket_id = 'car-docs' and app.is_staff());
create policy car_docs_staff_delete on storage.objects for delete to authenticated
  using (bucket_id = 'car-docs' and app.is_staff());
create policy car_docs_select on storage.objects for select to authenticated
  using (bucket_id = 'car-docs' and (app.is_staff() or app.can_view_car(app.try_uuid(app.path_part(name, 2)))));

-- trip-media: driver uploads loading/unloading, client uploads dispute photos
create or replace function app.can_upload_trip_media(p_name text) returns boolean
language sql stable security definer set search_path = '' as $$
  select case app.path_part(p_name, 2)
    when 'loading' then exists (select 1 from public.trips t where t.id = app.try_uuid(app.path_part(p_name, 1))
                                and t.driver_id = auth.uid())
    when 'unloading' then exists (select 1 from public.trips t where t.id = app.try_uuid(app.path_part(p_name, 1))
                                  and t.driver_id = auth.uid())
    when 'dispute' then exists (select 1 from public.trips t join public.orders o on o.id = t.order_id
                                where t.id = app.try_uuid(app.path_part(p_name, 1))
                                  and o.client_id = app.current_client_id())
    else false end
$$;
grant execute on function app.can_upload_trip_media(text) to authenticated;

create policy trip_media_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'trip-media' and app.can_upload_trip_media(name));
create policy trip_media_select on storage.objects for select to authenticated
  using (bucket_id = 'trip-media' and app.can_view_trip(app.try_uuid(app.path_part(name, 1))));

-- -----------------------------------------------------------------------------
-- Realtime: live map (trips.last_*), queue changes, in-app notifications
-- -----------------------------------------------------------------------------
do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    alter publication supabase_realtime add table public.trips, public.bookings, public.notifications, public.orders;
  end if;
end $$;
