-- T-1…T-10 (migration 20261214000100_tracking, docs/TRACKING_DESIGN.md): checkpoints and the order's route,
-- border auto-marks from GPS (T-2), the driver's mark with a checkpoint (V-1), client stages (G-2),
-- «no connection» (K-5), nearest town (T-4), ETA switch (T-5), border now / analytics (A-5, T-3, T-10),
-- RLS of the new tables and the public tracking link (T-6).
begin;
select * from no_plan();

create temp table fx (k text primary key, v uuid) on commit drop;
grant all on fx to authenticated, anon;
create or replace function pg_temp.fx(p text) returns uuid language sql as $$ select v from fx where k = p $$;
create temp table tok (k text primary key, v text) on commit drop;
grant all on tok to authenticated, anon;
create or replace function pg_temp.tok(p text) returns text language sql as $$ select v from tok where k = p $$;

insert into fx values
  ('admin',   tests.staff('tr_admin', 'admin')),
  ('disp',    tests.staff('tr_disp')),
  ('client',  tests.client('tr_client', 'TR Client One')),
  ('client2', tests.client('tr_client2', 'TR Client Two')),
  ('a', tests.verified_driver('77812000001', 8)),
  ('b', tests.verified_driver('77812000002', 8)),
  ('g', tests.verified_body_driver('77812000003', 'tent', 22, 82, 33)),
  ('zh', tests.checkpoint('kz_uz_zhibek_zholy')),
  ('al', tests.checkpoint('uz_tm_alat_farap')),
  ('sa', tests.checkpoint('tm_ir_sarakhs'));
insert into fx values ('cu', tests.client_user(pg_temp.fx('client'))), ('cu2', tests.client_user(pg_temp.fx('client2')));

-- ---------------------------------------------------------------- defaults and reference data
select is((select value #>> '{}' from settings where key = 'border_autodetect'), 'true', 'border auto-marks are on by default (T-2)');
select is((select (value #>> '{}')::numeric from settings where key = 'trip_eta_enabled'), 0::numeric,
          'ETA is off by default: outside the TZ (T-5)');
select is((select (value #>> '{}')::numeric from settings where key = 'alert_no_gps_hours'), 2::numeric,
          '«no connection» after 2 hours by default (K-5)');
select cmp_ok((select count(*)::int from checkpoints where active), '>=', 10, 'about 10 checkpoints are seeded (T-1)');
select cmp_ok((select count(*)::int from cities), '>=', 150, 'about 150 towns are seeded for «where now» (T-4)');

-- ---------------------------------------------------------------- T-4 nearest town
select is(app.nearest_city(43.25, 76.95) -> 'name' ->> 'ru', 'Алматы', 'nearest town of a point in Almaty is Almaty (T-4)');
select is(app.nearest_city(43.25, 76.95) ->> 'country_code', 'KZ', 'nearest town carries its country');
select is(app.nearest_city(40.0, 50.0), null, 'no town within 150 km in the Caspian sea: null (T-4)');
select is(app.nearest_city(null, null), null, 'no position: null');

-- ---------------------------------------------------------------- route of an order (country chain)
insert into fx values ('o_auto', tests.order_with_cars(pg_temp.fx('client'), 8)),
                      ('o_gen', tests.general_order(pg_temp.fx('client'), 10, 't', 'Tiles'));
select is(array(select c.country_a || '-' || c.country_b
                from unnest(app.order_route_checkpoints(pg_temp.fx('o_auto'))) with ordinality u(id, n)
                join checkpoints c on c.id = u.id order by u.n),
          array['KZ-UZ', 'UZ-TM', 'TM-IR'],
          'Khorgos → Tehran without transit countries: one checkpoint per border KZ–UZ, UZ–TM, TM–IR (route suggestion)');
select is(array(select c.country_a || '-' || c.country_b
                from unnest(app.order_route_checkpoints(pg_temp.fx('o_gen'))) u(id)
                join checkpoints c on c.id = u.id),
          array['KZ-UZ'], 'Almaty → Tashkent: one KZ–UZ checkpoint');
select is(app.route_countries(pg_temp.fx('o_auto'), app.order_route_checkpoints(pg_temp.fx('o_auto'))),
          array['KZ', 'UZ', 'TM', 'IR'], 'countries along the suggested route');

select tests.as_user(pg_temp.fx('cu'));
select throws_ok($$ select public.staff_set_order_route(pg_temp.fx('o_auto'), array[pg_temp.fx('zh')]) $$,
                 'P0001', 'NOT_ALLOWED', 'a client cannot set the route (staff_set_order_route is staff only)');
reset role;
select tests.as_user(pg_temp.fx('a'));
select throws_ok($$ select public.staff_set_order_route(pg_temp.fx('o_auto'), array[pg_temp.fx('zh')]) $$,
                 'P0001', 'NOT_ALLOWED', 'a driver cannot set the route');
reset role;
select tests.as_user(pg_temp.fx('disp'));
select throws_ok($$ select public.staff_set_order_route(pg_temp.fx('o_auto'), array[gen_random_uuid()]) $$,
                 'P0001', 'VALIDATION', 'unknown checkpoint in the route is refused');
select lives_ok($$ select public.staff_set_order_route(pg_temp.fx('o_auto'),
                   array[pg_temp.fx('zh'), pg_temp.fx('al'), pg_temp.fx('al'), pg_temp.fx('sa')]) $$,
                'dispatcher sets the route Zhibek Zholy – Alat – Sarakhs');
reset role;
select is(app.order_route_checkpoints(pg_temp.fx('o_auto')), array[pg_temp.fx('zh'), pg_temp.fx('al'), pg_temp.fx('sa')],
          'the set route is used as given, repeats dropped');
select is((app.order_route_json(pg_temp.fx('o_auto')) ->> 'route_auto')::boolean, false, 'order_route says the route is manual');

-- ---------------------------------------------------------------- the trip (first-come flow)
select tests.as_user(pg_temp.fx('disp'));
select lives_ok($$ select public.staff_publish_order(pg_temp.fx('o_auto')) $$, 'order published');
reset role;
select is((select client_stage from v_orders where id = pg_temp.fx('o_auto')), 'searching',
          'published, no truck yet: client stage «searching» (G-2, K-4)');
select tests.as_user(pg_temp.fx('a'));
select lives_ok($$ select public.driver_book(pg_temp.fx('o_auto')) $$, 'driver A takes the order');
select lives_ok($$ select public.driver_submit_receipt(tests.booking_of(pg_temp.fx('o_auto'), auth.uid()), auth.uid()::text || '/r.jpg') $$,
                'driver A sends the deposit receipt');
reset role;
select tests.as_user(pg_temp.fx('disp'));
select lives_ok($$ select public.staff_review_receipt(tests.booking_of(pg_temp.fx('o_auto'), pg_temp.fx('a')), true) $$,
                'deposit confirmed: the trip is formed');
reset role;
insert into fx values ('tA', tests.trip_of(tests.booking_of(pg_temp.fx('o_auto'), pg_temp.fx('a'))));
select isnt(pg_temp.fx('tA'), null, 'trip A exists');
select is((select client_stage from v_orders where id = pg_temp.fx('o_auto')), 'found', 'truck found, not left yet: «found»');
select is(app.client_trip_stage(pg_temp.fx('tA')), 'found', 'trip stage «found»');

select tests.trip_status_at(pg_temp.fx('tA'), 'to_loading', now() - interval '32 hours');
select is((select client_stage from v_orders where id = pg_temp.fx('o_auto')), 'to_loading', 'on the way to loading: «to_loading»');
-- GPS while going to loading: no border marks
select tests.as_user(pg_temp.fx('a'));
select is(public.ingest_locations(pg_temp.fx('tA'), jsonb_build_array(
            tests.cp_point('kz_uz_zhibek_zholy', 0.2, now() - interval '31 hours 30 minutes'))), 1,
          'a point at a checkpoint before loading is stored');
reset role;
select is((select count(*)::int from border_crossings where trip_id = pg_temp.fx('tA')), 0,
          'status to_loading: no border mark (auto-marks only on the road)');

select tests.trip_status_at(pg_temp.fx('tA'), 'at_loading', now() - interval '31 hours');
select tests.trip_status_at(pg_temp.fx('tA'), 'in_transit', now() - interval '30 hours');
select is((select client_stage from v_orders where id = pg_temp.fx('o_auto')), 'in_transit', 'loaded and on the road: «in_transit»');

-- loading next to the Khorgos checkpoint is not a crossing into China (CN is not on the route)
select tests.as_user(pg_temp.fx('a'));
select is(public.ingest_locations(pg_temp.fx('tA'), jsonb_build_array(
            tests.cp_point('kz_cn_nur_zholy', 0.3, now() - interval '29 hours'),
            tests.cp_point('kz_cn_nur_zholy', 20, now() - interval '28 hours'))), 2, 'points near the loading checkpoint stored');
reset role;
select is((select count(*)::int from border_crossings where trip_id = pg_temp.fx('tA')), 0,
          'a checkpoint next to the loading place whose far side is off the route is ignored');

-- ---------------------------------------------------------------- T-2 approach Zhibek Zholy
select tests.as_user(pg_temp.fx('a'));
select is(public.ingest_locations(pg_temp.fx('tA'), jsonb_build_array(
            tests.cp_point('kz_uz_zhibek_zholy', 20, now() - interval '3 hours'),
            tests.cp_point('kz_uz_zhibek_zholy', 2, now() - interval '110 minutes'),
            tests.cp_point('kz_uz_zhibek_zholy', 0.3, now() - interval '100 minutes'))), 3, 'approach batch stored');
reset role;
select is((select count(*)::int from border_crossings where trip_id = pg_temp.fx('tA')), 1,
          'inside the radius: one crossing is opened (T-2 approach)');
select results_eq(
  $$ select checkpoint_id, arrived_at, left_at, from_country::text, to_country::text, source
     from border_crossings where trip_id = pg_temp.fx('tA') $$,
  $$ values (pg_temp.fx('zh'), now() - interval '110 minutes', null::timestamptz, 'KZ', 'UZ', 'auto') $$,
  'open crossing: Zhibek Zholy since the first point inside, KZ → UZ, source auto');
select is(tests.notified_about(pg_temp.fx('a'), 'border_near', pg_temp.fx('tA')), 1, 'driver gets border_near');
select is(tests.notified_about(pg_temp.fx('cu'), 'trip_at_border', pg_temp.fx('tA')), 1, 'client gets trip_at_border');
select is((select params ->> 'country' from notifications
           where user_id = pg_temp.fx('cu') and type = 'trip_at_border'), 'UZ', 'trip_at_border names the country ahead');
select is((select client_stage from v_orders where id = pg_temp.fx('o_auto')), 'at_border', 'order stage «at_border»');

select tests.as_user(pg_temp.fx('cu'));
select is((select client_stage from v_trips where id = pg_temp.fx('tA')), 'at_border', 'client sees trip stage «at_border» (G-2)');
select is((select at_checkpoint ->> 'checkpoint_id' from v_trips where id = pg_temp.fx('tA')), pg_temp.fx('zh')::text,
          'v_trips.at_checkpoint names the checkpoint the truck stands at');
select is((select array_agg(s ->> 'state' order by ord) from jsonb_array_elements(public.trip_route(pg_temp.fx('tA')) -> 'stops')
                  with ordinality x(s, ord)),
          array['at', 'next', 'ahead'], 'trip_route stop states: at Zhibek Zholy, next Alat, then Sarakhs ahead');
select throws_ok($$ select * from public.staff_border_now() $$, 'P0001', 'NOT_ALLOWED', 'staff_border_now is staff only');
reset role;
select tests.as_user(pg_temp.fx('disp'));
select results_eq($$ select checkpoint_code, from_country, to_country, driver_name from public.staff_border_now()
                     where trip_id = pg_temp.fx('tA') $$,
                  $$ values ('kz_uz_zhibek_zholy', 'KZ', 'UZ', 'Driver 77812000001') $$,
                  'dispatcher sees the truck in «at the border now» (A-5, T-3)');
reset role;

-- replayed batch from the offline queue
select tests.as_user(pg_temp.fx('a'));
select is(public.ingest_locations(pg_temp.fx('tA'), jsonb_build_array(
            tests.cp_point('kz_uz_zhibek_zholy', 20, now() - interval '3 hours'),
            tests.cp_point('kz_uz_zhibek_zholy', 2, now() - interval '110 minutes'),
            tests.cp_point('kz_uz_zhibek_zholy', 0.3, now() - interval '100 minutes'))), 0, 'replayed batch stores nothing');
-- inside radius × 1.5 (4 km × 1.5 = 6 km) the crossing stays open
select is(public.ingest_locations(pg_temp.fx('tA'), jsonb_build_array(
            tests.cp_point('kz_uz_zhibek_zholy', -5, now() - interval '95 minutes'))), 1, 'a point 5 km past the gate');
reset role;
select is((select count(*)::int from border_crossings where trip_id = pg_temp.fx('tA')), 1, 'replay: still one crossing');
select is(tests.notified_about(pg_temp.fx('cu'), 'trip_at_border', pg_temp.fx('tA')), 1, 'replay: no second push');
select is((select left_at from border_crossings where trip_id = pg_temp.fx('tA')), null,
          'within radius × 1.5 the truck is still at the border');

-- ---------------------------------------------------------------- T-2 leave Zhibek Zholy
select tests.as_user(pg_temp.fx('a'));
select is(public.ingest_locations(pg_temp.fx('tA'), jsonb_build_array(
            tests.cp_point('kz_uz_zhibek_zholy', -10, now() - interval '90 minutes'))), 1, 'a point 10 km past the gate');
reset role;
select is((select left_at from border_crossings where checkpoint_id = pg_temp.fx('zh') and trip_id = pg_temp.fx('tA')),
          now() - interval '90 minutes', 'beyond radius × 1.5: left_at is the first point outside (T-2 leave)');
select results_eq(
  $$ select country_code::text, from_country::text, checkpoint_id, source, at from trip_events
     where trip_id = pg_temp.fx('tA') and type = 'border' $$,
  $$ values ('UZ', 'KZ', pg_temp.fx('zh'), 'auto', now() - interval '90 minutes') $$,
  'border event: into UZ from KZ at Zhibek Zholy, source auto');
select is((select event_id from border_crossings where checkpoint_id = pg_temp.fx('zh') and trip_id = pg_temp.fx('tA')),
          (select id from trip_events where trip_id = pg_temp.fx('tA') and type = 'border'), 'the crossing links its event');
select is(tests.notified_about(pg_temp.fx('cu'), 'trip_border', pg_temp.fx('tA')), 1, 'client gets trip_border');
select ok((select params ? 'checkpoint' and params ->> 'country' = 'UZ' and params ->> 'from_country' = 'KZ'
           from notifications where user_id = pg_temp.fx('cu') and type = 'trip_border'),
          'trip_border carries the checkpoint and the direction');
select is(app.client_trip_stage(pg_temp.fx('tA')), 'in_transit', 'after the border the stage is «in_transit» again');

select tests.as_user(pg_temp.fx('a'));
select is(public.ingest_locations(pg_temp.fx('tA'), jsonb_build_array(
            tests.cp_point('kz_uz_zhibek_zholy', -10, now() - interval '90 minutes'),
            tests.cp_point('kz_uz_zhibek_zholy', -30, now() - interval '80 minutes'))), 1, 'leave batch replayed with one new point');
reset role;
select is((select count(*)::int from trip_events where trip_id = pg_temp.fx('tA') and type = 'border'), 1,
          'replayed leave: no duplicate border event');

-- ---------------------------------------------------------------- Alat: auto opens, the driver closes (V-1)
select tests.as_user(pg_temp.fx('a'));
select is(public.ingest_locations(pg_temp.fx('tA'), jsonb_build_array(
            tests.cp_point('uz_tm_alat_farap', 1, now() - interval '60 minutes'))), 1, 'at Alat');
reset role;
select results_eq(
  $$ select from_country::text, to_country::text, left_at from border_crossings
     where trip_id = pg_temp.fx('tA') and checkpoint_id = pg_temp.fx('al') $$,
  $$ values ('UZ', 'TM', null::timestamptz) $$,
  'next crossing direction comes from the previous one: UZ → TM');
select tests.as_user(pg_temp.fx('a'));
select lives_ok($$ select public.driver_log_border(pg_temp.fx('tA'), 'TM', now() - interval '50 minutes', 39.3, 63.7,
                                                   pg_temp.fx('al')) $$,
                'driver marks the border with the checkpoint (6-argument call)');
reset role;
select results_eq(
  $$ select left_at, e.source, e.country_code::text, e.from_country::text, e.checkpoint_id
     from border_crossings b join trip_events e on e.id = b.event_id
     where b.trip_id = pg_temp.fx('tA') and b.checkpoint_id = pg_temp.fx('al') $$,
  $$ values (now() - interval '50 minutes', 'driver', 'TM', 'UZ', pg_temp.fx('al')) $$,
  'driver mark with p_checkpoint closes the open crossing with a driver event');
select tests.as_user(pg_temp.fx('a'));
select is(public.ingest_locations(pg_temp.fx('tA'), jsonb_build_array(
            tests.cp_point('uz_tm_alat_farap', -15, now() - interval '45 minutes'),
            tests.cp_point('uz_tm_alat_farap', 0.5, now() - interval '44 minutes'),
            tests.cp_point('uz_tm_alat_farap', -15, now() - interval '43 minutes'))), 3,
          'auto later sees the truck leave (and come back to the gate)');
select lives_ok($$ select public.driver_log_border(pg_temp.fx('tA'), 'TM', now() - interval '50 minutes', 39.3, 63.7,
                                                   pg_temp.fx('al')) $$, 'offline retry of the same mark');
reset role;
select is((select count(*)::int from trip_events where trip_id = pg_temp.fx('tA') and type = 'border' and country_code = 'TM'), 1,
          'driver mark then auto leave: one border event');
select is((select count(*)::int from border_crossings where trip_id = pg_temp.fx('tA') and checkpoint_id = pg_temp.fx('al')), 1,
          'and one crossing at Alat');
select is(tests.notified_about(pg_temp.fx('cu'), 'trip_border', pg_temp.fx('tA')), 2, 'one trip_border push per border');

-- ---------------------------------------------------------------- Sarakhs: the driver first, then auto
select tests.as_user(pg_temp.fx('a'));
select lives_ok($$ select public.driver_log_border(pg_temp.fx('tA'), null, now() - interval '30 minutes', null, null,
                                                   pg_temp.fx('sa')) $$,
                'driver marks Sarakhs with the checkpoint only');
select is(public.ingest_locations(pg_temp.fx('tA'), jsonb_build_array(
            tests.cp_point('tm_ir_sarakhs', 0.5, now() - interval '25 minutes'),
            tests.cp_point('tm_ir_sarakhs', -20, now() - interval '20 minutes'))), 2, 'auto then passes Sarakhs');
reset role;
select results_eq(
  $$ select country_code::text, from_country::text, source from trip_events
     where trip_id = pg_temp.fx('tA') and type = 'border' and checkpoint_id = pg_temp.fx('sa') $$,
  $$ values ('IR', 'TM', 'driver') $$,
  'driver-first then auto: one event, direction TM → IR from the previous crossing');
select is((select count(*)::int from border_crossings where trip_id = pg_temp.fx('tA') and checkpoint_id = pg_temp.fx('sa')), 1,
          'driver-first then auto: one crossing at Sarakhs');
select is((select count(*)::int from border_crossings where trip_id = pg_temp.fx('tA') and left_at is null), 0,
          'no crossing left open');

-- ---------------------------------------------------------------- trip_route / order_route shapes
select tests.as_user(pg_temp.fx('cu'));
select ok(public.trip_route(pg_temp.fx('tA')) ?& array['origin', 'destination', 'stops', 'current', 'eta', 'status', 'client_stage'],
          'trip_route has origin, destination, stops, current, eta, status, client_stage');
select ok((public.trip_route(pg_temp.fx('tA')) -> 'stops' -> 0) ?& array['checkpoint_id', 'code', 'name', 'country_a', 'country_b',
             'lat', 'lon', 'arrived_at', 'left_at', 'from_country', 'to_country', 'hours', 'avg_hours', 'state'],
          'trip_route stop has the checkpoint, times, direction, hours and state');
select ok((public.trip_route(pg_temp.fx('tA')) -> 'current') ?& array['lat', 'lon', 'at', 'stale', 'city'],
          'trip_route.current has the position, its time, stale and the town');
select is((select array_agg(s ->> 'state') from jsonb_array_elements(public.trip_route(pg_temp.fx('tA')) -> 'stops') s),
          array['passed', 'passed', 'passed'], 'all three borders passed');
select is((public.trip_route(pg_temp.fx('tA')) -> 'stops' -> 0 ->> 'hours')::numeric, 0.3, 'Zhibek Zholy took 20 minutes = 0.3 h');
select ok(public.order_route(pg_temp.fx('o_auto')) ?& array['origin', 'destination', 'stops', 'trucks'],
          'order_route has origin, destination, stops, trucks');
select ok((public.order_route(pg_temp.fx('o_auto')) -> 'trucks' -> 0) ?& array['trip_id', 'plate', 'status', 'client_stage',
             'last_lat', 'last_lon', 'last_point_at', 'stale', 'passed', 'at_checkpoint_id', 'city', 'last_border', 'eta'],
          'order_route truck has position, stage, borders passed, last border and ETA');
select is((public.order_route(pg_temp.fx('o_auto')) -> 'trucks' -> 0 ->> 'passed')::int, 3, 'the truck passed 3 borders');
select is(public.order_route(pg_temp.fx('o_auto')) -> 'trucks' -> 0 -> 'last_border' ->> 'country', 'IR',
          'the last border of the truck is Iran');
select is((select last_border ->> 'country' from v_trips where id = pg_temp.fx('tA')), 'IR', 'v_trips.last_border');
reset role;
select tests.as_user(pg_temp.fx('cu2'));
select throws_ok($$ select public.trip_route(pg_temp.fx('tA')) $$, 'P0001', 'NOT_FOUND',
                 'another company''s client cannot read the trip route');
select throws_ok($$ select public.order_route(pg_temp.fx('o_auto')) $$, 'P0001', 'NOT_FOUND',
                 'another company''s client cannot read the order route');
reset role;
select tests.as_user(pg_temp.fx('b'));
select throws_ok($$ select public.trip_route(pg_temp.fx('tA')) $$, 'P0001', 'NOT_FOUND', 'another driver cannot read the trip route');
reset role;

-- ---------------------------------------------------------------- T-5 ETA switch
select tests.as_user(pg_temp.fx('cu'));
select is((select eta_from from v_trips where id = pg_temp.fx('tA')), null, 'trip_eta_enabled = 0: no ETA in v_trips (T-5)');
select is(public.trip_route(pg_temp.fx('tA')) -> 'eta', 'null'::jsonb, 'trip_eta_enabled = 0: no ETA in trip_route');
reset role;
select tests.set_setting('trip_eta_enabled', '1');
select tests.as_user(pg_temp.fx('cu'));
select ok((select eta_from > now() and eta_to > eta_from from v_trips where id = pg_temp.fx('tA')),
          'trip_eta_enabled = 1: ETA is a future range (from < to)');
select ok((public.trip_route(pg_temp.fx('tA')) -> 'eta' ->> 'to')::timestamptz > now(), 'trip_route.eta is in the future');
reset role;
select tests.set_setting('trip_eta_enabled', '0');

-- ---------------------------------------------------------------- arrival and delivery
select tests.trip_status_at(pg_temp.fx('tA'), 'arrived', now() - interval '10 minutes');
select is((select client_stage from v_orders where id = pg_temp.fx('o_auto')), 'unloading', 'arrived: «unloading»');
select tests.trip_status_at(pg_temp.fx('tA'), 'unloaded', now() - interval '5 minutes');
select is((select client_stage from v_orders where id = pg_temp.fx('o_auto')), 'delivered', 'unloaded: «delivered»');
select is((select trips_delivered from v_orders where id = pg_temp.fx('o_auto')), 1, 'v_orders.trips_delivered counts it');

-- ---------------------------------------------------------------- trip B: old builds, switch off, stale
insert into fx values ('o_b', tests.order_with_cars(pg_temp.fx('client2'), 8));
select tests.as_user(pg_temp.fx('disp'));
select lives_ok($$ select public.staff_publish_order(pg_temp.fx('o_b')) $$, 'order B published');
reset role;
select tests.as_user(pg_temp.fx('b'));
select lives_ok($$ select public.driver_book(pg_temp.fx('o_b')) $$, 'driver B takes order B');
select lives_ok($$ select public.driver_submit_receipt(tests.booking_of(pg_temp.fx('o_b'), auth.uid()), auth.uid()::text || '/r.jpg') $$,
                'driver B sends the receipt');
reset role;
select tests.as_user(pg_temp.fx('disp'));
select lives_ok($$ select public.staff_review_receipt(tests.booking_of(pg_temp.fx('o_b'), pg_temp.fx('b')), true) $$, 'trip B formed');
reset role;
insert into fx values ('tB', tests.trip_of(tests.booking_of(pg_temp.fx('o_b'), pg_temp.fx('b'))));
select tests.trip_status_at(pg_temp.fx('tB'), 'to_loading', now() - interval '12 hours');
select tests.trip_status_at(pg_temp.fx('tB'), 'at_loading', now() - interval '11 hours');
select tests.trip_status_at(pg_temp.fx('tB'), 'in_transit', now() - interval '10 hours');

select tests.set_setting('border_autodetect', 'false');
select tests.as_user(pg_temp.fx('b'));
select is(public.ingest_locations(pg_temp.fx('tB'), jsonb_build_array(
            tests.cp_point('kz_uz_yallama', 0.2, now() - interval '9 hours'),
            tests.cp_point('kz_uz_yallama', -30, now() - interval '8 hours 30 minutes'))), 2, 'points stored with auto-marks off');
reset role;
select is((select count(*)::int from border_crossings where trip_id = pg_temp.fx('tB')), 0,
          'border_autodetect = false: no crossing');
select is((select count(*)::int from trip_events where trip_id = pg_temp.fx('tB') and type = 'border'), 0,
          'border_autodetect = false: no border event');
select tests.set_setting('border_autodetect', 'true');

select tests.as_user(pg_temp.fx('b'));
select lives_ok($$ select public.driver_log_border(pg_temp.fx('tB'), 'UZ', now() - interval '8 hours', 41.0, 68.7) $$,
                'old 5-argument driver_log_border still works');
select lives_ok($$ select public.driver_log_border(pg_temp.fx('tB'), 'UZ', now() - interval '8 hours', 41.0, 68.7) $$,
                'old call retried from the offline queue');
reset role;
select results_eq(
  $$ select country_code::text, checkpoint_id, source from trip_events where trip_id = pg_temp.fx('tB') and type = 'border' $$,
  $$ values ('UZ', null::uuid, 'driver') $$,
  'old call: one border event, without a checkpoint');
select is(tests.notified_about(pg_temp.fx('cu2'), 'trip_border', pg_temp.fx('tB')), 1, 'old call: client B gets one trip_border');
select tests.as_user(pg_temp.fx('cu2'));
select is(public.trip_route(pg_temp.fx('tB')) -> 'stops' -> 0 ->> 'state', 'passed',
          'old country-only mark counts for the route checkpoint of that border');
select is(public.trip_route(pg_temp.fx('tB')) -> 'stops' -> 1 ->> 'state', 'next', 'and the next border is next');
reset role;

-- K-5 «no connection» via alert_no_gps_hours
select tests.as_user(pg_temp.fx('b'));
select is(public.ingest_locations(pg_temp.fx('tB'), jsonb_build_array(
            tests.point(40.10, 65.37, now() - interval '3 hours'))), 1, 'last point of trip B 3 hours ago');
reset role;
select tests.set_setting('alert_no_gps_hours', '2');
select tests.as_user(pg_temp.fx('cu2'));
select is((select stale from v_trips where id = pg_temp.fx('tB')), true, 'no GPS for 3 h with alert_no_gps_hours = 2: stale (K-5)');
select is((public.trip_route(pg_temp.fx('tB')) ->> 'stale')::boolean, true, 'trip_route says stale too');
reset role;
select tests.as_user(pg_temp.fx('disp'));
select is((select stale from v_trips where id = pg_temp.fx('tB')), true, 'the dispatcher sees the same «no connection»');
reset role;
select tests.set_setting('alert_no_gps_hours', '4');
select tests.as_user(pg_temp.fx('cu2'));
select is((select stale from v_trips where id = pg_temp.fx('tB')), false, 'alert_no_gps_hours = 4: not stale yet');
reset role;
select tests.set_setting('alert_no_gps_hours', '2');
select is(app.trip_stale('formed', null, now() - interval '1 day'), false, 'a trip not started is never stale');

-- ---------------------------------------------------------------- trip C: crossing at another checkpoint of the same border
-- automatic route Khorgos → Tehran goes through Yallama; the truck crosses at Zhibek Zholy instead
insert into fx values ('o_c2', tests.order_with_cars(pg_temp.fx('client'), 8));
select tests.as_user(pg_temp.fx('disp'));
select lives_ok($$ select public.staff_publish_order(pg_temp.fx('o_c2')) $$, 'order C published');
reset role;
select tests.as_user(pg_temp.fx('a'));
select lives_ok($$ select public.driver_book(pg_temp.fx('o_c2')) $$, 'driver A (unloaded) takes order C');
select lives_ok($$ select public.driver_submit_receipt(tests.booking_of(pg_temp.fx('o_c2'), auth.uid()), auth.uid()::text || '/r2.jpg') $$,
                'driver A sends the receipt for order C');
reset role;
select tests.as_user(pg_temp.fx('disp'));
select lives_ok($$ select public.staff_review_receipt(tests.booking_of(pg_temp.fx('o_c2'), pg_temp.fx('a')), true) $$, 'trip C formed');
reset role;
insert into fx values ('tC', tests.trip_of(tests.booking_of(pg_temp.fx('o_c2'), pg_temp.fx('a'))));
select tests.trip_status_at(pg_temp.fx('tC'), 'to_loading', now() - interval '4 hours');
select tests.trip_status_at(pg_temp.fx('tC'), 'at_loading', now() - interval '3 hours 30 minutes');
select tests.trip_status_at(pg_temp.fx('tC'), 'in_transit', now() - interval '3 hours');
select tests.as_user(pg_temp.fx('a'));
select is(public.ingest_locations(pg_temp.fx('tC'), jsonb_build_array(
            tests.cp_point('kz_uz_zhibek_zholy', 0.5, now() - interval '2 hours'),
            tests.cp_point('kz_uz_zhibek_zholy', -20, now() - interval '1 hour'))), 2, 'trip C passes Zhibek Zholy in one batch');
reset role;
select is((select count(*)::int from trip_events where trip_id = pg_temp.fx('tC') and type = 'border' and country_code = 'UZ'), 1,
          'a batch that arrives and leaves writes the border event');
select is(tests.notified_about(pg_temp.fx('cu'), 'trip_at_border', pg_temp.fx('tC')), 0,
          'a batch that arrives and leaves sends no «at the border» push, only «border passed»');
select tests.as_user(pg_temp.fx('cu'));
select is((select array_agg((s ->> 'code') || ':' || (s ->> 'state') order by ord)
           from jsonb_array_elements(public.trip_route(pg_temp.fx('tC')) -> 'stops') with ordinality x(s, ord)),
          (select array['kz_uz_zhibek_zholy:passed', c2.code || ':next', c3.code || ':ahead']
           from (select app.order_route_checkpoints(pg_temp.fx('o_c2')) r) z
           join checkpoints c2 on c2.id = z.r[2] join checkpoints c3 on c3.id = z.r[3]),
          'trip_route: the checkpoint actually used replaces the route checkpoint of the same border');
reset role;

-- ---------------------------------------------------------------- trip G: general cargo Almaty → Tashkent (route KZ, UZ)
select tests.as_user(pg_temp.fx('disp'));
select lives_ok($$ select public.staff_publish_order(pg_temp.fx('o_gen')) $$, 'general order Almaty → Tashkent published');
reset role;
select tests.as_user(pg_temp.fx('g'));
select lives_ok($$ select public.driver_book(pg_temp.fx('o_gen')) $$, 'tent driver G takes the general order');
select lives_ok($$ select public.driver_submit_receipt(tests.booking_of(pg_temp.fx('o_gen'), auth.uid()), auth.uid()::text || '/rg.jpg') $$,
                'driver G sends the receipt');
reset role;
select tests.as_user(pg_temp.fx('disp'));
select lives_ok($$ select public.staff_review_receipt(tests.booking_of(pg_temp.fx('o_gen'), pg_temp.fx('g')), true) $$, 'trip G formed');
reset role;
insert into fx values ('tG', tests.trip_of(tests.booking_of(pg_temp.fx('o_gen'), pg_temp.fx('g'))));
select tests.trip_status_at(pg_temp.fx('tG'), 'to_loading', now() - interval '20 hours');
select tests.trip_status_at(pg_temp.fx('tG'), 'at_loading', now() - interval '19 hours');
select tests.trip_status_at(pg_temp.fx('tG'), 'in_transit', now() - interval '18 hours');
select tests.as_user(pg_temp.fx('cu'));
insert into tok values ('tg', public.create_tracking_link(pg_temp.fx('o_gen')));
reset role;

-- S1: the road Almaty → Tashkent runs through Korday town, next to the KZ–KG checkpoint; KG is not on the route
select tests.as_user(pg_temp.fx('g'));
select is(public.ingest_locations(pg_temp.fx('tG'), jsonb_build_array(
            tests.cp_point('kz_kg_korday', 1.9, now() - interval '15 hours'),
            tests.cp_point('kz_kg_korday', 0.5, now() - interval '14 hours 50 minutes'),
            tests.cp_point('kz_kg_korday', 30, now() - interval '14 hours'))), 3,
          'points in Korday town and away from it are stored');
reset role;
select is((select count(*)::int from border_crossings where trip_id = pg_temp.fx('tG')), 0,
          'S1: a point in Korday on a KZ → UZ route opens no crossing (KG is not on the route)');
select is((select count(*)::int from trip_events where trip_id = pg_temp.fx('tG') and type = 'border'), 0,
          'S1: and writes no border event');
select is(tests.notified_about(pg_temp.fx('g'), 'border_near', pg_temp.fx('tG')), 0, 'S1: no border_near push to the driver');
select is(tests.notified_about(pg_temp.fx('cu'), 'trip_at_border', pg_temp.fx('tG'))
          + tests.notified_about(pg_temp.fx('cu'), 'trip_border', pg_temp.fx('tG')), 0, 'S1: no border push to the client');

-- the KZ–UZ border of the same route is still detected; GPS stops inside the geofence
select tests.as_user(pg_temp.fx('g'));
select is(public.ingest_locations(pg_temp.fx('tG'), jsonb_build_array(
            tests.cp_point('kz_uz_zhibek_zholy', 20, now() - interval '3 hours'),
            tests.cp_point('kz_uz_zhibek_zholy', 0.5, now() - interval '2 hours'))), 2, 'trip G reaches Zhibek Zholy');
reset role;
select results_eq(
  $$ select checkpoint_id, from_country::text, to_country::text, left_at from border_crossings
     where trip_id = pg_temp.fx('tG') and checkpoint_id = pg_temp.fx('zh') $$,
  $$ values (pg_temp.fx('zh'), 'KZ', 'UZ', null::timestamptz) $$,
  'the KZ–UZ checkpoint of a KZ → UZ route still opens a crossing');

-- m8: «open now» is fleet-wide information: staff only
select tests.as_user(pg_temp.fx('disp'));
select cmp_ok((select open_now from public.checkpoint_stats(7) where checkpoint_id = pg_temp.fx('zh')), '>=', 1,
              'checkpoint_stats: the dispatcher sees the truck standing at Zhibek Zholy (open_now)');
reset role;
select tests.as_user(pg_temp.fx('cu'));
select is((select open_now from public.checkpoint_stats(7) where checkpoint_id = pg_temp.fx('zh')), null,
          'm8: a client gets open_now = null');
select ok((select count(*) >= 10 and bool_and(open_now is null) from public.checkpoint_stats(7)),
          'm8: open_now is null on every checkpoint for a client');
reset role;
select tests.as_user(pg_temp.fx('g'));
select is((select open_now from public.checkpoint_stats(7) where checkpoint_id = pg_temp.fx('zh')), null,
          'm8: a driver gets open_now = null');
reset role;

-- M5: the trip arrives while the crossing is still open (GPS stopped at the geofence): the crossing is closed
select tests.as_user(pg_temp.fx('disp'));
select lives_ok($$ select public.staff_set_trip_status(pg_temp.fx('tG'), 'arrived', 'test: arrived') $$,
                'dispatcher sets trip G «arrived» by hand');
reset role;
select is((select count(*)::int from border_crossings
           where trip_id = pg_temp.fx('tG') and checkpoint_id = pg_temp.fx('zh') and left_at is null), 0,
          'M5: arrival closes the open crossing');
select ok((select left_at >= arrived_at from border_crossings where trip_id = pg_temp.fx('tG') and checkpoint_id = pg_temp.fx('zh')),
          'M5: left_at of the closed crossing is not before its arrival');
select results_eq(
  $$ select country_code::text, from_country::text, checkpoint_id from trip_events
     where trip_id = pg_temp.fx('tG') and type = 'border' and checkpoint_id = pg_temp.fx('zh') $$,
  $$ values ('UZ', 'KZ', pg_temp.fx('zh')) $$,
  'M5: the closed crossing writes its border event (into UZ at Zhibek Zholy)');
select is((select event_id from border_crossings where trip_id = pg_temp.fx('tG') and checkpoint_id = pg_temp.fx('zh')),
          (select id from trip_events where trip_id = pg_temp.fx('tG') and type = 'border' and checkpoint_id = pg_temp.fx('zh')),
          'M5: the crossing links its event');
select tests.as_user(pg_temp.fx('disp'));
select lives_ok($$ select public.staff_set_trip_status(pg_temp.fx('tG'), 'unloaded', 'test: unloaded') $$, 'trip G unloaded');
reset role;
select is((select count(*)::int from trip_events where trip_id = pg_temp.fx('tG') and type = 'border' and checkpoint_id = pg_temp.fx('zh')), 1,
          'M5: unloading after arrival writes no second border event');

-- ---------------------------------------------------------------- statistics and analytics (T-3, T-10)
select tests.as_user(pg_temp.fx('a'));
select ok((select crossings >= 1 and max_hours >= 0.3 from public.checkpoint_stats(7) where checkpoint_id = pg_temp.fx('zh')),
          'checkpoint_stats: a driver sees Zhibek Zholy crossings and hours');
select throws_ok($$ select * from public.checkpoint_stats(0) $$, 'P0001', 'VALIDATION', 'checkpoint_stats checks the days');
select throws_ok($$ select * from public.staff_border_analytics(8) $$, 'P0001', 'NOT_ALLOWED', 'border analytics is staff only');
reset role;
select tests.as_user(pg_temp.fx('cu'));
select ok((select count(*) >= 10 from public.checkpoint_stats()), 'checkpoint_stats: a client sees every checkpoint');
select throws_ok($$ select * from public.staff_route_analytics(8) $$, 'P0001', 'NOT_ALLOWED', 'route analytics is staff only');
reset role;
select tests.as_user(pg_temp.fx('disp'));
select ok((select crossings >= 1 from public.staff_border_analytics(8)
           where checkpoint_id = pg_temp.fx('zh') and week = date_trunc('week', now() - interval '90 minutes')::date),
          'staff_border_analytics: this week''s Zhibek Zholy crossings');
select ok((select trips >= 1 and avg_border_hours > 0 from public.staff_route_analytics(8)
           where origin_id = (select origin_id from orders where id = pg_temp.fx('o_auto'))
             and destination_id = (select destination_id from orders where id = pg_temp.fx('o_auto'))),
          'staff_route_analytics: Khorgos → Tehran trip with its border hours');
reset role;

-- ---------------------------------------------------------------- RLS of the new tables
select tests.as_user(pg_temp.fx('a'));
select is((select count(*)::int from border_crossings where trip_id = pg_temp.fx('tA')), 3, 'driver reads own trip crossings');
select is((select count(*)::int from border_crossings where trip_id = pg_temp.fx('tB')), 0, 'driver does not read other trips'' crossings');
select ok((select count(*) >= 10 from checkpoints) and (select count(*) >= 150 from cities), 'driver reads checkpoints and towns');
select throws_ok($$ insert into border_crossings (trip_id, checkpoint_id, arrived_at, source)
                    values (pg_temp.fx('tA'), pg_temp.fx('zh'), now(), 'driver') $$, '42501', null,
                 'driver cannot insert a crossing directly');
select throws_ok($$ insert into checkpoints (code, name, country_a, country_b, lat, lon)
                    values ('x_y', '{"ru":"X"}', 'KZ', 'KG', 43, 75) $$, '42501', null, 'driver cannot insert a checkpoint');
select throws_ok($$ insert into cities (name, country_code, lat, lon) values ('{"ru":"X"}', 'KZ', 43, 75) $$, '42501', null,
                 'driver cannot insert a town');
select throws_ok($$ insert into tracking_links (token, order_id) values (repeat('x', 30), pg_temp.fx('o_auto')) $$, '42501', null,
                 'driver cannot insert a tracking link');
reset role;
select tests.as_user(pg_temp.fx('cu'));
select is((select count(*)::int from border_crossings where trip_id = pg_temp.fx('tA')), 3, 'client reads own trips'' crossings');
select throws_ok($$ insert into border_crossings (trip_id, checkpoint_id, arrived_at, source)
                    values (pg_temp.fx('tA'), pg_temp.fx('zh'), now(), 'staff') $$, '42501', null,
                 'client cannot insert a crossing directly');
select throws_ok($$ insert into tracking_links (token, order_id) values (repeat('y', 30), pg_temp.fx('o_auto')) $$, '42501', null,
                 'client cannot insert a tracking link');
reset role;
select tests.as_user(pg_temp.fx('cu2'));
select is((select count(*)::int from border_crossings where trip_id = pg_temp.fx('tA')), 0,
          'another company''s client reads none of these crossings');
reset role;

-- ---------------------------------------------------------------- T-6 tracking link
select tests.as_user(pg_temp.fx('cu'));
insert into tok values ('t1', public.create_tracking_link(pg_temp.fx('o_auto')));
select cmp_ok(length(pg_temp.tok('t1')), '>=', 24, 'client creates a tracking link of its order (24+ characters)');
select is(public.create_tracking_link(pg_temp.fx('o_auto')), pg_temp.tok('t1'), 'asked again: the same token');
select is((select count(*)::int from tracking_links where order_id = pg_temp.fx('o_auto')), 1, 'client sees the link of its order');
reset role;
select tests.as_user(pg_temp.fx('cu2'));
select throws_ok($$ select public.create_tracking_link(pg_temp.fx('o_auto')) $$, 'P0001', 'NOT_FOUND',
                 'another company''s client cannot make a link to the order');
select is((select count(*)::int from tracking_links where order_id = pg_temp.fx('o_auto')), 0,
          'another company''s client does not see the link');
select throws_ok($$ select public.revoke_tracking_link(pg_temp.tok('t1')) $$, 'P0001', 'NOT_FOUND',
                 'another company''s client cannot revoke it');
reset role;
select tests.as_user(pg_temp.fx('a'));
select throws_ok($$ select public.create_tracking_link(pg_temp.fx('o_auto')) $$, 'P0001', 'NOT_FOUND', 'a driver cannot make a link');
reset role;

select tests.as_anon();
select lives_ok($$ select public.public_tracking(pg_temp.tok('t1')) $$, 'anon opens the tracking page without login');
select ok(public.public_tracking(pg_temp.tok('t1')) ?& array['order', 'origin', 'destination', 'stops', 'trucks', 'eta'],
          'public page has the order, route, schema, trucks and ETA');
select is(jsonb_array_length(public.public_tracking(pg_temp.tok('t1')) -> 'stops'), 3, 'public page shows the 3 route checkpoints');
select is(jsonb_array_length(public.public_tracking(pg_temp.tok('t1')) -> 'trucks' -> 0 -> 'borders'), 3,
          'public page shows the truck''s borders');
select ok(jsonb_array_length(public.public_tracking(pg_temp.tok('t1')) -> 'trucks' -> 0 -> 'track') > 0, 'public page has the track');
select ok(public.public_tracking(pg_temp.tok('t1'))::text
            !~ '"(rate[a-z_]*|[a-z_]*_rate[a-z_]*|[a-z_]*deposit[a-z_]*|[a-z_]*phone[a-z_]*|driver_name|client_name|full_name|company_name|[a-z_]*media[a-z_]*|files|[a-z_]*path[a-z_]*|[a-z_]*document[a-z_]*|notes|payout[a-z_]*)"\s*:',
          'public page has no money, deposit, phone, names, media or document keys');
select ok(position('TR Client One' in public.public_tracking(pg_temp.tok('t1'))::text) = 0
          and position('Driver 778' in public.public_tracking(pg_temp.tok('t1'))::text) = 0,
          'public page has neither the client''s company nor the driver''s name');
select throws_ok($$ select public.public_tracking('no-such-token-0000000000000') $$, 'P0001', 'LINK_INVALID',
                 'unknown token: LINK_INVALID');
select throws_ok($$ select public.create_tracking_link(pg_temp.fx('o_auto')) $$, '42501', null, 'anon cannot create links');
select throws_ok($$ select count(*) from checkpoints $$, '42501', null, 'anon cannot read the checkpoint table');
reset role;

select tests.as_user(pg_temp.fx('cu'));
select lives_ok($$ select public.revoke_tracking_link(pg_temp.tok('t1')) $$, 'client revokes the link');
insert into tok values ('t2', public.create_tracking_link(pg_temp.fx('o_auto')));
select isnt(pg_temp.tok('t2'), pg_temp.tok('t1'), 'after revoking, a new link gets a new token');
reset role;
select tests.as_anon();
select throws_ok($$ select public.public_tracking(pg_temp.tok('t1')) $$, 'P0001', 'LINK_INVALID', 'revoked link: LINK_INVALID');
reset role;

-- expired: every trip closed more than 7 days ago
update trips set status = 'closed', closed_at = now() - interval '8 days' where id = pg_temp.fx('tA');
select tests.as_anon();
select throws_ok($$ select public.public_tracking(pg_temp.tok('t2')) $$, 'P0001', 'LINK_EXPIRED',
                 'all trips closed more than 7 days ago: LINK_EXPIRED');
reset role;
update trips set closed_at = now() - interval '2 days' where id = pg_temp.fx('tA');
select tests.as_anon();
select lives_ok($$ select public.public_tracking(pg_temp.tok('t2')) $$, 'closed 2 days ago: the page still opens');
reset role;

-- M4: the track is sampled to at most 300 points per truck
insert into location_points (trip_id, recorded_at, lat, lon)
select pg_temp.fx('tA'), now() - interval '20 days' + g * interval '1 minute', 40 + g * 0.001, 62 + g * 0.001
from generate_series(1, 400) g;
select cmp_ok((select count(*)::int from location_points where trip_id = pg_temp.fx('tA')), '>', 400, 'trip A has over 400 GPS points');
select tests.as_anon();
select cmp_ok(jsonb_array_length(public.public_tracking(pg_temp.tok('t2')) -> 'trucks' -> 0 -> 'track'), '<=', 300,
              'M4: public page track has at most 300 points per truck');
select cmp_ok(jsonb_array_length(public.public_tracking(pg_temp.tok('t2')) -> 'trucks' -> 0 -> 'track'), '>', 0,
              'M4: and still has a track');
reset role;

-- M4: an unloaded or disputed trip counts as finished from its unloading time
select tests.as_anon();
select lives_ok($$ select public.public_tracking(pg_temp.tok('tg')) $$, 'trip G unloaded just now: the page opens');
reset role;
update trips set unloaded_at = now() - interval '8 days' where id = pg_temp.fx('tG');
select tests.as_anon();
select throws_ok($$ select public.public_tracking(pg_temp.tok('tg')) $$, 'P0001', 'LINK_EXPIRED',
                 'M4: the only trip unloaded 8 days ago: LINK_EXPIRED');
reset role;
update trips set unloaded_at = now() - interval '2 days' where id = pg_temp.fx('tG');
select tests.as_anon();
select lives_ok($$ select public.public_tracking(pg_temp.tok('tg')) $$, 'M4: unloaded 2 days ago: the page still opens');
reset role;
update trips set status = 'disputed', unloaded_at = now() - interval '8 days' where id = pg_temp.fx('tG');
select tests.as_anon();
select throws_ok($$ select public.public_tracking(pg_temp.tok('tg')) $$, 'P0001', 'LINK_EXPIRED',
                 'M4: a disputed trip unloaded 8 days ago: LINK_EXPIRED');
reset role;

-- expired: the order is cancelled
insert into fx values ('o_c', tests.order_with_cars(pg_temp.fx('client'), 8));
select tests.as_user(pg_temp.fx('cu'));
insert into tok values ('t3', public.create_tracking_link(pg_temp.fx('o_c')));
reset role;
select tests.as_user(pg_temp.fx('disp'));
select lives_ok($$ select public.staff_cancel_order(pg_temp.fx('o_c'), 'test') $$, 'order cancelled');
reset role;
select is((select client_stage from v_orders where id = pg_temp.fx('o_c')), 'cancelled', 'cancelled order: stage «cancelled»');
select tests.as_anon();
select throws_ok($$ select public.public_tracking(pg_temp.tok('t3')) $$, 'P0001', 'LINK_EXPIRED', 'cancelled order: LINK_EXPIRED');
reset role;
select tests.as_user(pg_temp.fx('cu'));
select throws_ok($$ select public.create_tracking_link(pg_temp.fx('o_c')) $$, 'P0001', 'ORDER_CLOSED',
                 'no new link to a cancelled order');
reset role;

-- ---------------------------------------------------------------- «Справочник КПП» (admin only)
select tests.as_user(pg_temp.fx('disp'));
select throws_ok($$ select public.staff_upsert_checkpoint('{"code":"kz_kg_test","name":{"ru":"Тест"},"country_a":"KZ",
                    "country_b":"KG","lat":43.1,"lon":74.9}') $$, 'P0001', 'NOT_ALLOWED', 'a dispatcher cannot edit checkpoints');
select throws_ok($$ select public.staff_set_checkpoint_active(pg_temp.fx('zh'), false) $$, 'P0001', 'NOT_ALLOWED',
                 'a dispatcher cannot switch a checkpoint off');
reset role;
select tests.as_user(pg_temp.fx('admin'));
insert into fx values ('new_cp', public.staff_upsert_checkpoint('{"code":"kz_kg_test","name":{"ru":"Тест","en":"Test"},
                       "country_a":"kz","country_b":"KG","lat":43.1,"lon":74.9,"radius_km":3}'));
select is((select country_a::text || country_b::text || radius_km::text from checkpoints where id = pg_temp.fx('new_cp')),
          'KZKG3.00', 'admin adds a checkpoint (countries upper-cased)');
select lives_ok($$ select public.staff_upsert_checkpoint(jsonb_build_object('id', pg_temp.fx('new_cp'), 'radius_km', 8)) $$,
                'admin changes the radius only');
select is((select radius_km from checkpoints where id = pg_temp.fx('new_cp')), 8.00::numeric(5, 2), 'radius changed, the rest kept');
select throws_ok($$ select public.staff_upsert_checkpoint('{"code":"kz_kg_test","name":{"ru":"Дубль"},"country_a":"KZ",
                    "country_b":"KG","lat":43,"lon":75}') $$, 'P0001', 'VALIDATION', 'duplicate code is refused');
select throws_ok($$ select public.staff_upsert_checkpoint('{"code":"kz_kz","name":{"ru":"X"},"country_a":"KZ",
                    "country_b":"KZ","lat":43,"lon":75}') $$, 'P0001', 'VALIDATION', 'the same country on both sides is refused');
select throws_ok($$ select public.staff_upsert_checkpoint('{"code":"kz_kg_r","name":{"ru":"X"},"country_a":"KZ",
                    "country_b":"KG","lat":43,"lon":75,"radius_km":100}') $$, 'P0001', 'VALIDATION', 'radius above 30 km is refused');
select lives_ok($$ select public.staff_set_checkpoint_active(pg_temp.fx('new_cp'), false) $$, 'admin switches a checkpoint off');
reset role;
select is((select active from checkpoints where id = pg_temp.fx('new_cp')), false, 'checkpoint is inactive');

select * from finish();
rollback;
