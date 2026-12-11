-- BR-21, BR-24, BR-26..BR-32: trip statuses, video requirement, GPS ingest, acceptance, dispute, payout.
begin;
select * from no_plan();

create temp table fx (k text primary key, v uuid) on commit drop;
grant all on fx to authenticated;
create or replace function pg_temp.fx(p text) returns uuid language sql as $$ select v from fx where k = p $$;

insert into fx values
  ('staff',  tests.staff('77200000001')),
  ('client', tests.client('77200000002', 'Client Two')),
  ('a', tests.verified_driver('77200000011', 8)),
  ('b', tests.verified_driver('77200000012', 8)),
  ('c', tests.verified_driver('77200000013', 7));
insert into fx values ('o', tests.order_with_cars(pg_temp.fx('client'), 3));        -- 3 cars, 50 000 per car
insert into fx values ('o2', tests.order_with_cars(pg_temp.fx('client'), 12));      -- for move/no-show tests

-- helper: book + pay + confirm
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
select public.staff_publish_order(pg_temp.fx('o2'));
reset role;

insert into fx values ('t', pg_temp.staffed(pg_temp.fx('o'), pg_temp.fx('a')));
reset role;
select is(tests.trip_cars(pg_temp.fx('t')), 3, 'trip has the 3 cars');

-- ---------------------------------------------------------------- statuses
select tests.as_user(pg_temp.fx('a'));
select throws_ok($$ select public.driver_set_trip_status(pg_temp.fx('t'), 'in_transit') $$, 'P0001', 'INVALID_TRANSITION', 'cannot skip statuses');
select lives_ok($$ select public.driver_set_trip_status(pg_temp.fx('t'), 'to_loading', now() - interval '1 hour', 44.2, 80.4) $$, 'to_loading');
reset role;
select is(tests.order_status(pg_temp.fx('o')), 'in_progress', 'order in progress once a truck moves');

select tests.as_user(pg_temp.fx('a'));
select lives_ok($$ select public.ingest_locations(pg_temp.fx('t'), '[
   {"t":"2026-01-01T10:00:00Z","lat":44.20,"lon":80.40,"acc":8,"spd":0,"bat":90},
   {"t":"2026-01-01T10:01:00Z","lat":44.21,"lon":80.39,"acc":8,"spd":40,"bat":90},
   {"t":"2026-01-01T10:02:00Z","lat":44.22,"lon":80.38,"acc":8,"spd":60,"bat":89}]'::jsonb) $$, 'ingest batch');
select is(public.ingest_locations(pg_temp.fx('t'), '[{"t":"2026-01-01T10:02:00Z","lat":44.22,"lon":80.38}]'::jsonb), 0,
          'resent points are ignored (offline buffer retries, BR-28)');
reset role;
select is((select count(*)::int from location_points where trip_id = pg_temp.fx('t')), 3, '3 points stored');
select is((select last_lat from trips where id = pg_temp.fx('t')), 44.22::float8, 'last position updated for the live map');

select tests.as_user(pg_temp.fx('a'));
select lives_ok($$ select public.driver_set_trip_status(pg_temp.fx('t'), 'at_loading') $$, 'at_loading');
select throws_ok($$ select public.driver_set_trip_status(pg_temp.fx('t'), 'in_transit') $$, 'P0001', 'VIDEO_REQUIRED', 'loading video required (BR-26)');
select throws_ok($$ select public.driver_add_media(pg_temp.fx('t'), 'loading_video', 'other/loading/v.mp4', now()) $$, 'P0001', 'INVALID_PATH', 'media path must start with trip id');
select throws_ok($$ select public.driver_add_media(pg_temp.fx('t'), 'loading_video', pg_temp.fx('t')::text || '/loading/v.mp4', now(), null, null, 40) $$,
                 'P0001', 'VIDEO_TOO_LONG', 'video longer than 15s rejected');
select tests.put_media(pg_temp.fx('t')::text || '/loading/v.mp4');
select lives_ok($$ select public.driver_add_media(pg_temp.fx('t'), 'loading_video', pg_temp.fx('t')::text || '/loading/v.mp4', now(), 44.2, 80.4, 15, 7000000) $$, 'loading video registered');
-- multicargo BR-26 (rev.): a waybill photo is required as well
select tests.put_media(pg_temp.fx('t')::text || '/loading/waybill1.jpg');
select lives_ok($$ select public.driver_add_media(pg_temp.fx('t'), 'loading_waybill', pg_temp.fx('t')::text || '/loading/waybill1.jpg', now()) $$, 'loading waybill photo registered');
select lives_ok($$ select public.driver_set_trip_status(pg_temp.fx('t'), 'in_transit') $$, 'loaded => in_transit');
select lives_ok($$ select public.driver_set_trip_status(pg_temp.fx('t'), 'at_loading') $$, 'older status retried offline => no error');
reset role;
select is((select status::text from trips where id = pg_temp.fx('t')), 'in_transit', 'status not moved back');
select ok((select loaded_at is not null from trips where id = pg_temp.fx('t')), 'loaded_at stored');
select ok(tests.notified(tests.client_user(pg_temp.fx('client')), 'trip_loaded') = 1, 'client notified about loading');

-- client cannot decide before unloading
select tests.as_user(tests.client_user(pg_temp.fx('client')));
select throws_ok($$ select public.client_decide_trip(pg_temp.fx('t'), true) $$, 'P0001', 'INVALID_STATE', 'no acceptance before unloading');
reset role;

-- borders
select tests.as_user(pg_temp.fx('a'));
select lives_ok($$ select public.driver_log_border(pg_temp.fx('t'), 'uz', '2026-01-02T08:00:00Z') $$, 'border UZ');
select lives_ok($$ select public.driver_log_border(pg_temp.fx('t'), 'uz', '2026-01-02T08:00:00Z') $$, 'same border event resent');
reset role;
select is((select count(*)::int from trip_events where trip_id = pg_temp.fx('t') and type = 'border'), 1, 'duplicate border event ignored');
select ok(tests.notified(tests.client_user(pg_temp.fx('client')), 'trip_border') = 1, 'client notified once');

select tests.as_user(pg_temp.fx('a'));
select lives_ok($$ select public.driver_set_trip_status(pg_temp.fx('t'), 'arrived') $$, 'arrived');
select throws_ok($$ select public.driver_set_trip_status(pg_temp.fx('t'), 'unloaded') $$, 'P0001', 'VIDEO_REQUIRED', 'unloading video required');
select tests.put_media(pg_temp.fx('t')::text || '/unloading/v.mp4');
select lives_ok($$ select public.driver_add_media(pg_temp.fx('t'), 'unloading_video', pg_temp.fx('t')::text || '/unloading/v.mp4', now(), 35.6, 51.4, 14.5, 6500000) $$, 'unloading video');
select tests.put_media(pg_temp.fx('t')::text || '/unloading/waybill1.jpg');
select lives_ok($$ select public.driver_add_media(pg_temp.fx('t'), 'unloading_waybill', pg_temp.fx('t')::text || '/unloading/waybill1.jpg', now()) $$, 'unloading waybill photo registered');
select lives_ok($$ select public.driver_set_trip_status(pg_temp.fx('t'), 'unloaded') $$, 'unloaded');
reset role;
select ok(tests.notified(tests.client_user(pg_temp.fx('client')), 'trip_unloaded') = 1, 'client asked to accept');

-- ---------------------------------------------------------------- dispute path (BR-29, BR-30)
select tests.as_user(tests.client_user(pg_temp.fx('client')));
select throws_ok($$ select public.client_decide_trip(pg_temp.fx('t'), false, '  ') $$, 'P0001', 'COMMENT_REQUIRED', 'rejection needs comment');
select lives_ok($$ select public.client_decide_trip(pg_temp.fx('t'), false, 'Царапина на авто №2', array[pg_temp.fx('t')::text || '/dispute/p1.jpg']) $$, 'client rejects');
reset role;
select is((select status::text from trips where id = pg_temp.fx('t')), 'disputed', 'trip disputed');
select is((select count(*)::int from trip_media where trip_id = pg_temp.fx('t') and kind = 'dispute_photo'), 1, 'dispute photo attached');
select ok(tests.notified(pg_temp.fx('staff'), 'dispute_opened') = 1, 'staff notified about dispute');

select tests.as_user(pg_temp.fx('staff'));
select throws_ok($$ select public.staff_close_trip(pg_temp.fx('t'), '') $$, 'P0001', 'REASON_REQUIRED', 'dispute resolution required');
select lives_ok($$ select public.staff_close_trip(pg_temp.fx('t'), 'Повреждение было на погрузке (видео)') $$, 'staff resolves dispute');
reset role;

select is((select status::text from trips where id = pg_temp.fx('t')), 'closed', 'trip closed');
select is((select total from payouts where trip_id = pg_temp.fx('t')), 155000.00::numeric, 'payout = 3 x 50 000 + 5 000 deposit (BR-21)');
select is(tests.deposit_status((select booking_id from trips where id = pg_temp.fx('t'))), 'settled', 'deposit settled into payout');
select is(tests.booking_status((select booking_id from trips where id = pg_temp.fx('t'))), 'completed', 'booking completed');
select is(tests.order_status(pg_temp.fx('o')), 'completed', 'order completed when all cars delivered');
select ok(tests.notified(tests.client_user(pg_temp.fx('client')), 'dispute_resolved') = 1, 'client notified about resolution');

select tests.as_user(pg_temp.fx('staff'));
select lives_ok($$ select public.staff_mark_payout_paid((select id from payouts where trip_id = pg_temp.fx('t')), 'Перевод №123') $$, 'payout paid');
select throws_ok($$ select public.staff_mark_payout_paid((select id from payouts where trip_id = pg_temp.fx('t'))) $$, 'P0001', 'INVALID_STATE', 'cannot pay twice');
reset role;
select ok(tests.notified(pg_temp.fx('a'), 'payout_paid') = 1, 'driver notified about payout');

-- ---------------------------------------------------------------- order 2: move cars (BR-24), rate override, no-show
insert into fx values ('tb', pg_temp.staffed(pg_temp.fx('o2'), pg_temp.fx('b')));
reset role;
insert into fx values ('tc', pg_temp.staffed(pg_temp.fx('o2'), pg_temp.fx('c')));
reset role;
select is(tests.trip_cars(pg_temp.fx('tb')), 8, 'B gets 8 of 12');
select is(tests.trip_cars(pg_temp.fx('tc')), 4, 'C gets 4 of 12');

select tests.as_user(pg_temp.fx('staff'));
select lives_ok($$ select public.staff_move_car((select id from cars where order_id = pg_temp.fx('o2') and seq = 1), pg_temp.fx('tc')) $$, 'move car #1 to C');
reset role;
select is(tests.trip_cars(pg_temp.fx('tc')), 5, 'C now has 5 cars');
select is(tests.trip_cars(pg_temp.fx('tb')), 7, 'B now has 7 cars');
select is((select trip_id from cars where order_id = pg_temp.fx('o2') and seq = 1), pg_temp.fx('tc'), 'car #1 pinned to C');

select tests.as_user(pg_temp.fx('staff'));
select lives_ok($$ select public.staff_set_trip_rate(pg_temp.fx('tc'), 230000) $$, 'rate override');
reset role;
select is(app.trip_rate(pg_temp.fx('tc')), 230000.00::numeric, 'override used instead of rate x cars (BR-7)');
select is(app.trip_rate(pg_temp.fx('tb')), 350000.00::numeric, 'default rate = 7 x 50 000');

-- manual status by staff (A-11)
select tests.as_user(pg_temp.fx('staff'));
select throws_ok($$ select public.staff_set_trip_status(pg_temp.fx('tb'), 'to_loading', '') $$, 'P0001', 'REASON_REQUIRED', 'manual status needs a note');
select lives_ok($$ select public.staff_set_trip_status(pg_temp.fx('tb'), 'to_loading', 'Телефон водителя разряжен') $$, 'staff sets status manually');
reset role;
select is((select type from trip_events where trip_id = pg_temp.fx('tb') order by id desc limit 1), 'manual', 'manual event logged');

-- no-show
select tests.as_user(pg_temp.fx('staff'));
select lives_ok($$ select public.staff_mark_no_show(pg_temp.fx('tc')) $$, 'C did not show up');
reset role;
select is(tests.booking_status((select booking_id from trips where id = pg_temp.fx('tc'))), 'no_show', 'booking = no_show');
select is(tests.deposit_status((select booking_id from trips where id = pg_temp.fx('tc'))), 'forfeited', 'no-show deposit forfeited (BR-19)');
select is(tests.trip_cars(pg_temp.fx('tb')), 8, 'B refilled to capacity from released cars');
select is((select count(*)::int from cars where order_id = pg_temp.fx('o2') and trip_id is null), 4, '4 cars wait for another truck');

-- cannot move cars of a truck already loaded
select tests.as_user(pg_temp.fx('staff'));
select lives_ok($$ select public.staff_set_trip_status(pg_temp.fx('tb'), 'in_transit', 'Погружен, видео по WhatsApp') $$, 'B loaded (manual)');
select throws_ok($$ select public.staff_move_car((select id from cars where trip_id = pg_temp.fx('tb') limit 1), null) $$, 'P0001', 'CAR_LOCKED', 'cars of a loaded truck are locked');
select throws_ok($$ delete from cars where id = (select id from cars where trip_id = pg_temp.fx('tb') limit 1) $$, 'P0001', 'CAR_LOCKED', 'cannot delete a loaded car');
reset role;

-- reports
select tests.as_user(pg_temp.fx('staff'));
select is(jsonb_array_length(public.staff_trip_report(pg_temp.fx('t')) -> 'cars'), 3, 'trip report contains cars');
select ok(jsonb_array_length(public.staff_trip_report(pg_temp.fx('t')) -> 'events') >= 7, 'trip report contains timeline');
select is(jsonb_array_length(public.trip_track(pg_temp.fx('t'))), 3, 'track returned');
select ok((public.staff_dashboard() ->> 'payouts_to_pay')::int >= 0, 'dashboard works');
reset role;

select * from finish();
rollback;
