-- Review of December 2026, conveniences: P-1 inbox, P-5/C-4 alerts, P-7 payouts in one go, P-8 trip notes,
-- C-2 arrival time, C-5 client report.
begin;
select * from no_plan();
select tests.set_setting('order_mode', '"queue"');

create temp table fx (k text primary key, v uuid) on commit drop;
grant all on fx to authenticated;
create or replace function pg_temp.fx(p text) returns uuid language sql as $$ select v from fx where k = p $$;

insert into fx values
  ('staff',  tests.staff('77310000001')),
  ('admin',  tests.staff('77310000009', 'admin')),
  ('client', tests.client('77310000002', 'Client Eleven')),
  ('other',  tests.client('77310000003', 'Other Client')),
  ('a', tests.verified_driver('77310000011', 8)),
  ('b', tests.verified_driver('77310000012', 8));
insert into fx values ('cu', tests.client_user(pg_temp.fx('client'))), ('ou', tests.client_user(pg_temp.fx('other')));
insert into fx values ('o', tests.order_with_cars(pg_temp.fx('client'), 2)), ('o2', tests.order_with_cars(pg_temp.fx('client'), 2));

select tests.as_user(pg_temp.fx('staff'));
select public.staff_publish_order(pg_temp.fx('o'));
select public.staff_publish_order(pg_temp.fx('o2'));

-- ------------------------------------------------------------------ P-1 inbox: a receipt waits
select tests.as_user(pg_temp.fx('a'));
select public.driver_book(pg_temp.fx('o'));
reset role;
insert into fx values ('ba', tests.booking_of(pg_temp.fx('o'), pg_temp.fx('a')));
select tests.as_user(pg_temp.fx('a'));
select public.driver_submit_receipt(pg_temp.fx('ba'), pg_temp.fx('a')::text || '/' || pg_temp.fx('ba')::text || '/r.jpg');
select tests.as_user(pg_temp.fx('staff'));
select ok(exists (select 1 from jsonb_array_elements(public.staff_inbox()) i
                  where i->>'kind' = 'receipt' and (i->>'booking_id')::uuid = pg_temp.fx('ba')),
          'P-1: the receipt is in the inbox');
select tests.as_user(pg_temp.fx('a'));
select throws_ok($$ select public.staff_inbox() $$, 'P0001', 'NOT_ALLOWED', 'P-1: drivers have no inbox');
select tests.as_user(pg_temp.fx('staff'));
select public.staff_review_receipt(pg_temp.fx('ba'), true);
select ok(not exists (select 1 from jsonb_array_elements(public.staff_inbox()) i
                      where (i->>'booking_id')::uuid = pg_temp.fx('ba') and i->>'kind' = 'receipt'),
          'P-1: a checked receipt leaves the inbox');
reset role;
insert into fx values ('t', tests.trip_of(pg_temp.fx('ba')));

-- ------------------------------------------------------------------ C-4 the client hears that a truck was found
select is(tests.notified(pg_temp.fx('cu'), 'trip_driver_found'), 1, 'C-4: client notified that a truck took the order');

-- ------------------------------------------------------------------ P-5 no GPS
select tests.as_user(pg_temp.fx('staff'));
select public.staff_set_trip_status(pg_temp.fx('t'), 'to_loading', 'test');
reset role;
select app.mark_rpc();
update trips set last_point_at = now() - interval '3 hours' where id = pg_temp.fx('t');
select app.unmark_rpc();
select app.trip_alerts();
select app.trip_alerts();
select is(tests.notified(pg_temp.fx('admin'), 'trip_no_gps'), 1, 'P-5: no GPS for 2 h: admin notified once');
select tests.as_user(pg_temp.fx('staff'));
select ok(exists (select 1 from jsonb_array_elements(public.staff_inbox()) i
                  where i->>'kind' = 'no_gps' and (i->>'trip_id')::uuid = pg_temp.fx('t')), 'P-1: the silent trip is in the inbox');
reset role;
select app.mark_rpc();
update trips set last_point_at = now() where id = pg_temp.fx('t');
select app.unmark_rpc();
select app.trip_alerts();
select is((select alert_no_gps_at from trips where id = pg_temp.fx('t')), null, 'P-5: the alert re-arms when points come again');

-- ------------------------------------------------------------------ P-5 / C-4 standing for 6 h
select tests.as_user(pg_temp.fx('staff'));
select public.staff_set_trip_status(pg_temp.fx('t'), 'at_loading', 'test');
select public.staff_set_trip_status(pg_temp.fx('t'), 'in_transit', 'test');
reset role;
insert into location_points (trip_id, recorded_at, lat, lon)
select pg_temp.fx('t'), now() - make_interval(hours => h), 44.2000 + h * 0.0005, 80.4000
from generate_series(0, 7) h;
select app.mark_rpc();
update trips set last_point_at = now(), last_lat = 44.2, last_lon = 80.4 where id = pg_temp.fx('t');
select app.unmark_rpc();
select app.trip_alerts();
select app.trip_alerts();
select is(tests.notified(pg_temp.fx('admin'), 'trip_standing'), 1, 'P-5: standing 6 h: admin notified once');
select is(tests.notified(pg_temp.fx('cu'), 'trip_standing'), 1, 'C-4: ...and the client too');
insert into location_points (trip_id, recorded_at, lat, lon) values (pg_temp.fx('t'), now() + interval '1 second', 44.30, 80.40);
select app.trip_alerts();
select is((select alert_standing_at from trips where id = pg_temp.fx('t')), null, 'P-5: the truck moved: the alert re-arms');

-- ------------------------------------------------------------------ P-5 not on the way before loading
select tests.as_user(pg_temp.fx('b'));
select public.driver_book(pg_temp.fx('o2'));
reset role;
insert into fx values ('bb', tests.booking_of(pg_temp.fx('o2'), pg_temp.fx('b')));
select tests.as_user(pg_temp.fx('b'));
select public.driver_submit_receipt(pg_temp.fx('bb'), pg_temp.fx('b')::text || '/' || pg_temp.fx('bb')::text || '/r.jpg');
select tests.as_user(pg_temp.fx('staff'));
select public.staff_review_receipt(pg_temp.fx('bb'), true);
reset role;
insert into fx values ('t2', tests.trip_of(pg_temp.fx('bb')));
select tests.set_loading(pg_temp.fx('o2'), '90 minutes');
select app.trip_alerts();
select is(tests.notified(pg_temp.fx('admin'), 'trip_not_departed'), 1, 'P-5: loading in 1.5 h and not on the way: admin notified');
select is(tests.notified(pg_temp.fx('cu'), 'trip_not_departed'), 0, 'P-5: the client is not bothered with it');
select tests.as_user(pg_temp.fx('staff'));
select public.staff_set_trip_status(pg_temp.fx('t2'), 'to_loading', 'test');
reset role;
update trip_events set at = now() - interval '3 hours' where trip_id = pg_temp.fx('t2');
update trips set created_at = now() - interval '3 hours' where id = pg_temp.fx('t2');
select app.trip_alerts();
select app.trip_alerts();
select is((select count(*)::int from notifications n where n.user_id = pg_temp.fx('admin') and n.type = 'trip_no_gps'
           and n.params->>'trip_id' = pg_temp.fx('t2')::text), 1,
          'P-5: a trip that never sent a point is alerted once, not every run');

-- ------------------------------------------------------------------ C-2 arrival time
select tests.as_user(pg_temp.fx('cu'));
select is(public.trip_eta(pg_temp.fx('t')), null, 'C-2: off by default (not in the TZ)');
reset role;
select tests.set_setting('trip_eta_enabled', '1');
select tests.as_user(pg_temp.fx('cu'));
select ok((public.trip_eta(pg_temp.fx('t'))->>'km_left')::numeric > 0, 'C-2: the client sees the km left');
select ok((public.trip_eta(pg_temp.fx('t'))->>'eta')::timestamptz > now(), 'C-2: ...and an arrival time');
select is(public.trip_eta(pg_temp.fx('t2')), null, 'C-2: no arrival time before the trip is on the road');
select tests.as_user(pg_temp.fx('ou'));
select throws_ok($$ select public.trip_eta(pg_temp.fx('t')) $$, 'P0001', 'NOT_FOUND', 'C-2: another client sees nothing');

-- ------------------------------------------------------------------ C-5 client report
select tests.as_user(pg_temp.fx('cu'));
select is((public.client_trip_report(pg_temp.fx('t'))->'order'->>'number')::bigint,
          (select number from orders where id = pg_temp.fx('o')), 'C-5: the client gets the trip report');
select ok(not (public.client_trip_report(pg_temp.fx('t')) ?| array['deposit', 'payout']), 'C-5: no deposit, no payout');
select ok(not (public.client_trip_report(pg_temp.fx('t'))->'order' ? 'rate_per_unit'), 'C-5: no rate');
select ok(jsonb_array_length(public.client_trip_report(pg_temp.fx('t'))->'track') > 0, 'C-5: the track is there');
select tests.as_user(pg_temp.fx('ou'));
select throws_ok($$ select public.client_trip_report(pg_temp.fx('t')) $$, 'P0001', 'NOT_FOUND', 'C-5: not someone else''s trip');

-- ------------------------------------------------------------------ P-8 notes
select tests.as_user(pg_temp.fx('staff'));
select lives_ok($$ select public.staff_add_trip_note(pg_temp.fx('t'), 'Водитель звонил: очередь на границе') $$, 'P-8: staff add a note');
select throws_ok($$ select public.staff_add_trip_note(pg_temp.fx('t'), '  ') $$, 'P0001', 'VALIDATION', 'P-8: no empty notes');
select is((select count(*)::int from trip_notes where trip_id = pg_temp.fx('t')), 1, 'P-8: staff read the note');
select tests.as_user(pg_temp.fx('a'));
select is((select count(*)::int from trip_notes), 0, 'P-8: the driver does not see notes');
select tests.as_user(pg_temp.fx('cu'));
select is((select count(*)::int from trip_notes), 0, 'P-8: the client does not see notes');

-- ------------------------------------------------------------------ P-7 payouts in one go
reset role;
insert into payouts (trip_id, driver_id, rate_amount) values (pg_temp.fx('t'), pg_temp.fx('a'), 1000), (pg_temp.fx('t2'), pg_temp.fx('b'), 1000);
select tests.as_user(pg_temp.fx('a'));
select throws_ok($$ select public.staff_mark_payouts(array(select id from payouts where trip_id in (pg_temp.fx('t'), pg_temp.fx('t2')))) $$,
                 'P0001', 'NOT_ALLOWED', 'P-7: drivers cannot mark payouts');
select tests.as_user(pg_temp.fx('staff'));
select is(public.staff_mark_payouts(array(select id from payouts where trip_id in (pg_temp.fx('t'), pg_temp.fx('t2'))), 'реестр 12.12'), 2,
          'P-7: two payouts marked at once');
select is((select count(*)::int from payouts where trip_id in (pg_temp.fx('t'), pg_temp.fx('t2')) and status = 'paid'), 2, 'P-7: both are paid');
select is(tests.notified(pg_temp.fx('a'), 'payout_paid') + tests.notified(pg_temp.fx('b'), 'payout_paid'), 2, 'P-7: each driver notified');
select is(public.staff_mark_payouts(array(select id from payouts where trip_id = pg_temp.fx('t'))), 0,
          'P-7: a paid payout is skipped, not paid twice');
select is(tests.notified(pg_temp.fx('a'), 'payout_paid'), 1, 'P-7: ...and the driver is not notified again');

select * from finish();
rollback;
