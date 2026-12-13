-- Review of December 2026: S-1 media must exist in storage, S-7 suspicious GPS,
-- S-8 upload window and cap per trip, orphan list, S-11 default privileges.
begin;
select * from no_plan();
select tests.set_setting('order_mode', '"queue"');

create temp table fx (k text primary key, v uuid) on commit drop;
grant all on fx to authenticated;
create or replace function pg_temp.fx(p text) returns uuid language sql as $$ select v from fx where k = p $$;

insert into fx values
  ('staff',  tests.staff('77300000001')),
  ('client', tests.client('77300000002', 'Client Ten')),
  ('a', tests.verified_driver('77300000011', 8)),
  ('b', tests.verified_driver('77300000012', 8));
insert into fx values ('o', tests.order_with_cars(pg_temp.fx('client'), 2));

create or replace function pg_temp.staffed(p_order uuid, p_driver uuid) returns uuid language plpgsql as $$
declare v_b uuid;
begin
  perform tests.as_user(p_driver);
  perform public.driver_book(p_order);
  v_b := tests.booking_of(p_order, p_driver);
  perform public.driver_submit_receipt(v_b, p_driver::text || '/' || v_b::text || '/r.jpg');
  perform tests.as_user(pg_temp.fx('staff'));
  perform public.staff_review_receipt(v_b, true);
  perform set_config('role', 'postgres', true);
  return tests.trip_of(v_b);
end $$;

select tests.as_user(pg_temp.fx('staff'));
select public.staff_publish_order(pg_temp.fx('o'));
reset role;
insert into fx values ('t', pg_temp.staffed(pg_temp.fx('o'), pg_temp.fx('a')));
reset role;

-- ------------------------------------------------------------------ S-8 upload window
create or replace function pg_temp.can_upload(p_user uuid, p_name text) returns boolean language plpgsql as $$
declare v boolean;
begin
  perform tests.as_user(p_user);
  v := app.can_upload_trip_media(p_name);
  perform set_config('role', 'postgres', true);
  return v;
end $$;

select is(pg_temp.can_upload(pg_temp.fx('a'), pg_temp.fx('t')::text || '/loading/v.mp4'), false,
          'S-8: no loading upload before the truck goes to loading (trip formed)');
select tests.as_user(pg_temp.fx('a'));
select public.driver_set_trip_status(pg_temp.fx('t'), 'to_loading');
select public.driver_set_trip_status(pg_temp.fx('t'), 'at_loading');
reset role;
select is(pg_temp.can_upload(pg_temp.fx('a'), pg_temp.fx('t')::text || '/loading/v.mp4'), true, 'S-8: loading upload at loading');
select is(pg_temp.can_upload(pg_temp.fx('a'), pg_temp.fx('t')::text || '/unloading/v.mp4'), false,
          'S-8: no unloading upload at loading');
select is(pg_temp.can_upload(pg_temp.fx('b'), pg_temp.fx('t')::text || '/loading/v.mp4'), false, 'S-8: other driver refused');
select is(pg_temp.can_upload(pg_temp.fx('a'), pg_temp.fx('t')::text || '/loading/x/v.mp4'), false, 'S-8: no nested folders');
select is(pg_temp.can_upload(pg_temp.fx('a'), pg_temp.fx('t')::text || '/other/v.mp4'), false, 'S-8: unknown folder refused');
select is(pg_temp.can_upload(tests.client_user(pg_temp.fx('client')), pg_temp.fx('t')::text || '/dispute/p.jpg'), false,
          'S-8: client dispute photos only after unloading');

select tests.set_setting('trip_media_files_max', '3');
select tests.put_media(pg_temp.fx('t')::text || '/loading/f' || g || '.jpg') from generate_series(1, 3) g;
select is(pg_temp.can_upload(pg_temp.fx('a'), pg_temp.fx('t')::text || '/loading/v.mp4'), false,
          'S-8: file cap per trip reached');
select set_config('storage.allow_delete_query', 'true', true);
delete from storage.objects where bucket_id = 'trip-media' and name like pg_temp.fx('t')::text || '/loading/f%';
select tests.set_setting('trip_media_files_max', '40');

-- ------------------------------------------------------------------ S-1 the file must be in storage
select tests.as_user(pg_temp.fx('a'));
select throws_ok($$ select public.driver_add_media(pg_temp.fx('t'), 'loading_video', pg_temp.fx('t')::text || '/loading/v.mp4', now()) $$,
                 'P0001', 'FILE_NOT_UPLOADED', 'S-1: a path without a file is refused');
select throws_ok($$ select public.driver_add_media(pg_temp.fx('t'), 'loading_video', pg_temp.fx('t')::text || '/unloading/v.mp4', now()) $$,
                 'P0001', 'INVALID_PATH', 'S-1: the folder must match the kind');
select throws_ok($$ select public.driver_add_media(pg_temp.fx('t'), 'loading_video', pg_temp.fx('t')::text || '/loading/a/v.mp4', now()) $$,
                 'P0001', 'INVALID_PATH', 'S-1: no nested paths');
select tests.put_media(pg_temp.fx('t')::text || '/loading/tiny.mp4', 300);
select throws_ok($$ select public.driver_add_media(pg_temp.fx('t'), 'loading_video', pg_temp.fx('t')::text || '/loading/tiny.mp4', now()) $$,
                 'P0001', 'FILE_TOO_SMALL', 'S-1: an empty video is refused');
select tests.put_media(pg_temp.fx('t')::text || '/loading/photo.jpg');
select throws_ok($$ select public.driver_add_media(pg_temp.fx('t'), 'loading_video', pg_temp.fx('t')::text || '/loading/photo.jpg', now()) $$,
                 'P0001', 'INVALID_FILE_TYPE', 'S-1: a photo is not a video');
select tests.put_media(pg_temp.fx('t')::text || '/loading/v.mp4', 4000000);
select lives_ok($$ select public.driver_add_media(pg_temp.fx('t'), 'loading_video', pg_temp.fx('t')::text || '/loading/v.mp4', now(), 44.2, 80.4, 12, 999) $$,
                'S-1: a real upload is registered');
reset role;
select is((select size_bytes from trip_media where storage_path = pg_temp.fx('t')::text || '/loading/v.mp4'), 4000000::bigint,
          'S-1: the size is taken from storage, not from the app');

-- ------------------------------------------------------------------ S-7 suspicious GPS
select tests.as_user(pg_temp.fx('a'));
select is(public.ingest_locations(pg_temp.fx('t'), '[
   {"t":"2026-01-01T10:00:00Z","lat":44.20,"lon":80.40},
   {"t":"2026-01-01T10:10:00Z","lat":44.25,"lon":80.30}]'::jsonb), 2, 'S-7: normal points');
reset role;
select is((select gps_suspect_at from trips where id = pg_temp.fx('t')), null, 'S-7: normal driving is not suspect');
select tests.as_user(pg_temp.fx('a'));
select is(public.ingest_locations(pg_temp.fx('t'), '[{"t":"2026-01-01T10:20:00Z","lat":43.24,"lon":76.89}]'::jsonb), 1,
          'S-7: a jump of ~300 km in 10 minutes is stored');
reset role;
select isnt((select gps_suspect_at from trips where id = pg_temp.fx('t')), null, 'S-7: ...and marks the trip');
select matches((select gps_suspect_reason from trips where id = pg_temp.fx('t')), '^speed', 'S-7: reason is the speed');
select is(tests.notified(pg_temp.fx('staff'), 'gps_suspect'), 1, 'S-7: dispatcher notified once');

select tests.as_user(pg_temp.fx('a'));
select is((select gps_suspect_at from v_trips where id = pg_temp.fx('t')), null, 'S-7: the driver does not see the mark');
select throws_ok($$ select public.staff_clear_gps_suspect(pg_temp.fx('t')) $$, 'P0001', 'NOT_ALLOWED', 'S-7: driver cannot clear it');
select tests.as_user(pg_temp.fx('staff'));
select isnt((select gps_suspect_at from v_trips where id = pg_temp.fx('t')), null, 'S-7: staff see the mark');
select lives_ok($$ select public.staff_clear_gps_suspect(pg_temp.fx('t')) $$, 'S-7: staff clear it after a look');
select tests.as_user(pg_temp.fx('a'));
select public.ingest_locations(pg_temp.fx('t'), '[{"t":"2026-01-01T10:30:00Z","lat":43.25,"lon":76.90,"mck":true}]'::jsonb);
reset role;
select is((select gps_suspect_reason from trips where id = pg_temp.fx('t')), 'mocked', 'S-7: mock-location app marks the trip');
select is((select mocked from location_points where trip_id = pg_temp.fx('t') and recorded_at = '2026-01-01T10:30:00Z'), true,
          'S-7: the point keeps the mock flag');

-- ------------------------------------------------------------------ orphans
select tests.put_media(pg_temp.fx('t')::text || '/loading/orphan.mp4');
update storage.objects set created_at = now() - interval '3 days'
 where bucket_id = 'trip-media' and name = pg_temp.fx('t')::text || '/loading/orphan.mp4';
select ok(pg_temp.fx('t')::text || '/loading/orphan.mp4' in (select public.service_orphan_trip_media(48, 1000)),
          'orphan files are listed for cleanup');
select ok(pg_temp.fx('t')::text || '/loading/v.mp4' not in (select public.service_orphan_trip_media(0, 1000)),
          'registered files are not orphans');
select is(has_function_privilege('authenticated', 'public.service_orphan_trip_media(int, int)', 'execute'), false,
          'only the service key lists orphans');

-- ------------------------------------------------------------------ S-11 privileges
select is((select count(*)::int from pg_proc p join pg_namespace n on n.oid = p.pronamespace
           where n.nspname = 'public' and has_function_privilege('anon', p.oid, 'execute')
             and p.oid <> 'public.public_tracking(text)'::regprocedure), 0,
          'S-11: anon can execute no function in public, except the tracking link (T-6)');
select is((select count(*)::int from pg_default_acl d, aclexplode(d.defaclacl) a
           where d.defaclrole = 'postgres'::regrole and d.defaclnamespace = 'public'::regnamespace
             and d.defaclobjtype = 'f' and a.grantee = 'anon'::regrole), 0,
          'S-11: new functions in public are not granted to anon by default');
select is(has_function_privilege('authenticated', 'app.bootstrap_admin(text, text)', 'execute'), false,
          'S-11: the first admin cannot be made through the API');
select is((select count(*)::int from pg_tables where schemaname = 'public' and not rowsecurity), 0,
          'every table in public has row level security');

select * from finish();
rollback;
