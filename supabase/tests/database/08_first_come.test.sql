-- FC-1..FC-6 (migration 20261211000100_first_come): the first driver to accept takes the place,
-- queue by accept time, no reserve, place re-published with a push, deposit forfeits after a
-- refusal, owner and manager get "driver refused", manager's contact after the deposit,
-- loading-time lock is a setting.
begin;
select * from no_plan();

create temp table fx (k text primary key, v uuid) on commit drop;
grant all on fx to authenticated;
create or replace function pg_temp.fx(p text) returns uuid language sql as $$ select v from fx where k = p $$;

insert into fx values
  ('owner',   tests.staff('fc_owner', 'admin')),
  ('mgr',     tests.staff('fc_mgr')),
  ('disp',    tests.staff('fc_disp')),
  ('client',  tests.client('fc_client', 'FC Client')),
  ('a', tests.verified_driver('77800000011', 8)),
  ('b', tests.verified_driver('77800000012', 8)),
  ('c', tests.verified_driver('77800000013', 8)),
  ('d', tests.verified_driver('77800000014', 8));

-- ---------------------------------------------------------------- defaults
select is(app.first_come(), true, 'first-come mode is the default (FC)');
select is(app.loading_time_lock(), false, 'loading-time lock is off by default (FC-6)');

-- ---------------------------------------------------------------- FC-5 manager
select throws_ok($$ update clients set manager_id = pg_temp.fx('a') where id = pg_temp.fx('client') $$,
                 'P0001', 'MANAGER_NOT_STAFF', 'a driver cannot be a manager');
update clients set manager_id = pg_temp.fx('mgr') where id = pg_temp.fx('client');
insert into fx values ('o1', tests.order_with_cars(pg_temp.fx('client'), 8));   -- one car carrier
insert into fx values ('o2', tests.order_with_cars(pg_temp.fx('client'), 16));  -- two car carriers
select is((select manager_id from orders where id = pg_temp.fx('o1')), pg_temp.fx('mgr'),
          'new order takes the client''s manager by default (FC-5)');

select tests.as_user(pg_temp.fx('mgr'));
select lives_ok($$ select public.staff_set_phone(pg_temp.fx('mgr'), '+7 701 555 44 33') $$, 'manager sets own phone');
select throws_ok($$ select public.staff_set_phone(pg_temp.fx('disp'), '77015554400') $$, 'P0001', 'NOT_ALLOWED',
                 'a dispatcher cannot change another staff phone');
select is((select count(*)::int from public.staff_managers() where id = pg_temp.fx('mgr')), 1, 'manager picker lists staff');
reset role;
select is((select phone from profiles where id = pg_temp.fx('mgr')), '77015554433', 'phone stored as digits');

-- ---------------------------------------------------------------- FC-1 publish: push to fitting free drivers
select tests.as_user(pg_temp.fx('disp'));
select lives_ok($$ select public.staff_publish_order(pg_temp.fx('o1')) $$, 'order 1 published');
reset role;
select is(tests.notified(pg_temp.fx('a'), 'order_published'), 1, 'fitting driver A got the push');
select is(tests.notified(pg_temp.fx('d'), 'order_published'), 1, 'fitting driver D got the push');

-- ---------------------------------------------------------------- FC-1 the first one takes it
select tests.as_user(pg_temp.fx('a'));
select lives_ok($$ select public.driver_book(pg_temp.fx('o1')) $$, 'A accepts order 1 first');
reset role;
select tests.as_user(pg_temp.fx('b'));
select throws_ok($$ select public.driver_book(pg_temp.fx('o1')) $$, 'P0001', 'NO_CAPACITY',
                 'B is second: the order is already taken');
select throws_ok($$ select public.driver_join_reserve(pg_temp.fx('o1')) $$, 'P0001', 'RESERVE_DISABLED',
                 'no reserve list in first-come mode (FC-3)');
select is((select count(*)::int from public.orders_feed() where id = pg_temp.fx('o1')), 0,
          'a taken order disappears from other drivers'' feed');
reset role;
select tests.as_user(pg_temp.fx('a'));
select is((select count(*)::int from public.orders_feed() where id = pg_temp.fx('o1')), 1, 'the taker still sees the order');
reset role;
insert into fx values ('a1', tests.booking_of(pg_temp.fx('o1'), pg_temp.fx('a')));
select is(tests.booking_status(pg_temp.fx('a1')), 'hold', 'A holds the place until the deposit receipt');

-- ---------------------------------------------------------------- FC-2 queue by accept time
select tests.as_user(pg_temp.fx('disp'));
select lives_ok($$ select public.staff_publish_order(pg_temp.fx('o2')) $$, 'order 2 (two carriers) published');
reset role;
select tests.as_user(pg_temp.fx('c'));
select lives_ok($$ select public.driver_book(pg_temp.fx('o2')) $$, 'C accepts order 2 first');
reset role;
select tests.as_user(pg_temp.fx('d'));
select lives_ok($$ select public.driver_book(pg_temp.fx('o2')) $$, 'D accepts order 2 second');
select lives_ok($$ select public.driver_submit_receipt(tests.booking_of(pg_temp.fx('o2'), auth.uid()), auth.uid()::text || '/r.jpg') $$,
                'D uploads the receipt first');
reset role;
select tests.as_user(pg_temp.fx('c'));
select lives_ok($$ select public.driver_submit_receipt(tests.booking_of(pg_temp.fx('o2'), auth.uid()), auth.uid()::text || '/r.jpg') $$,
                'C uploads the receipt later');
reset role;
insert into fx values ('c2', tests.booking_of(pg_temp.fx('o2'), pg_temp.fx('c'))),
                      ('d2', tests.booking_of(pg_temp.fx('o2'), pg_temp.fx('d')));
select is(app.queue_no(pg_temp.fx('c2')), 1, 'C is #1: accepted first (FC-2)');
select is(app.queue_no(pg_temp.fx('d2')), 2, 'D is #2 although its receipt came first');

-- ---------------------------------------------------------------- deposit, manager contact
select tests.as_user(pg_temp.fx('a'));
select lives_ok($$ select public.driver_submit_receipt(pg_temp.fx('a1'), auth.uid()::text || '/r.jpg') $$, 'A sends the deposit receipt');
select is((select manager_phone from public.driver_my_bookings() where id = pg_temp.fx('a1')), null,
          'manager phone hidden until the deposit is confirmed');
reset role;
select tests.as_user(pg_temp.fx('disp'));
select lives_ok($$ select public.staff_review_receipt(pg_temp.fx('a1'), true) $$, 'dispatcher confirms the deposit');
reset role;
select tests.as_user(pg_temp.fx('a'));
select is((select manager_phone from public.driver_my_bookings() where id = pg_temp.fx('a1')), '77015554433',
          'after the deposit A sees the manager''s phone (FC-5)');
select is((select manager_name from public.driver_my_bookings() where id = pg_temp.fx('a1')), 'Staff fc_mgr',
          'and the manager''s name');
select is((select (p->>'refundable')::boolean from public.driver_cancel_preview(pg_temp.fx('a1')) p), false,
          'preview warns: the deposit will not come back');
reset role;
select is(tests.trip_cars(tests.trip_of(pg_temp.fx('a1'))), 8, 'A got the 8 cars');

-- ---------------------------------------------------------------- FC-4 refusal after the deposit
-- B is free (no booking) and fits; C and D are busy with order 2.
select tests.as_user(pg_temp.fx('a'));
select is((public.driver_cancel_booking(pg_temp.fx('a1'), 'changed my mind') ->> 'deposit_status'), 'forfeited',
          'refusal after the deposit: the deposit forfeits even 5 days before loading (FC-4)');
reset role;
select is(tests.deposit_status(pg_temp.fx('a1')), 'forfeited', 'deposit is forfeited');
select is(tests.notified(pg_temp.fx('owner'), 'driver_refused'), 1, 'the owner (admin) gets "driver refused"');
select is(tests.notified(pg_temp.fx('mgr'), 'driver_refused'), 1, 'the order''s manager gets "driver refused"');
select is(tests.notified(pg_temp.fx('disp'), 'booking_cancelled'), 1, 'other dispatchers get the usual cancel notice');
select is(tests.notified(pg_temp.fx('b'), 'order_reopened'), 1, 'free fitting driver B gets the re-publish push (FC-3)');
select is(tests.notified(pg_temp.fx('a'), 'order_reopened'), 0, 'the driver who refused gets no push');
select is(tests.notified(pg_temp.fx('c'), 'order_reopened'), 0, 'busy drivers get no push');
select is(tests.order_status(pg_temp.fx('o1')), 'published', 'order 1 is open again');
select is(app.order_free_capacity(pg_temp.fx('o1')), 8::numeric, 'the whole place is free again');
select is(tests.trip_cars(tests.trip_of(pg_temp.fx('a1'))), 0, 'cars went back to the order');

select tests.as_user(pg_temp.fx('b'));
select is((select count(*)::int from public.orders_feed() where id = pg_temp.fx('o1')), 1, 'B sees the order again');
select lives_ok($$ select public.driver_book(pg_temp.fx('o1')) $$, 'B takes the re-published order');
reset role;

-- ---------------------------------------------------------------- refusal before paying: free, no owner push
select tests.as_user(pg_temp.fx('b'));
select is((public.driver_cancel_booking(tests.booking_of(pg_temp.fx('o1'), auth.uid())) ->> 'deposit_status'), null,
          'refusal before the deposit costs nothing');
reset role;
select is(tests.notified(pg_temp.fx('owner'), 'driver_refused'), 1, 'no "driver refused" before the deposit');

-- ---------------------------------------------------------------- expired hold re-publishes
select tests.as_user(pg_temp.fx('b'));
select lives_ok($$ select public.driver_book(pg_temp.fx('o1')) $$, 'B accepts again');
reset role;
insert into fx values ('b1', tests.booking_of(pg_temp.fx('o1'), pg_temp.fx('b')));
update bookings set hold_expires_at = now() - interval '1 minute' where id = pg_temp.fx('b1');
select app.tick();
select is(tests.booking_status(pg_temp.fx('b1')), 'expired', 'no receipt in time: hold expired');
select is(tests.notified(pg_temp.fx('b'), 'order_reopened'), 1, 'B (whose hold expired) is not pushed again');
select ok(tests.notified(pg_temp.fx('a'), 'order_reopened') >= 1, 'A, free now, gets the re-publish push');

-- ---------------------------------------------------------------- FC-6 loading-time lock
select tests.set_loading(pg_temp.fx('o1'), '-1 hour');
select tests.as_user(pg_temp.fx('a'));
select is((select count(*)::int from public.orders_feed() where id = pg_temp.fx('o1')), 1,
          'lock off: an order past its loading time is still in the feed');
select lives_ok($$ select public.driver_book(pg_temp.fx('o1')) $$, 'lock off: it can still be accepted');
select lives_ok($$ select public.driver_cancel_booking(tests.booking_of(pg_temp.fx('o1'), auth.uid())) $$, 'A lets it go');
reset role;
select tests.set_setting('loading_time_lock', 'true');
select tests.as_user(pg_temp.fx('b'));
select throws_ok($$ select public.driver_book(pg_temp.fx('o1')) $$, 'P0001', 'LOADING_PASSED', 'lock on: LOADING_PASSED');
select is((select count(*)::int from public.orders_feed() where id = pg_temp.fx('o1')), 0, 'lock on: hidden from the feed');
reset role;
select tests.set_setting('loading_time_lock', 'false');

-- ---------------------------------------------------------------- legacy mode switch still works
select tests.set_setting('order_mode', '"queue"');
select is(app.first_come(), false, 'order_mode = queue switches the old rules back on');
select tests.as_user(pg_temp.fx('b'));
select throws_ok($$ select public.driver_join_reserve(pg_temp.fx('o1')) $$, 'P0001', 'LOADING_PASSED',
                 'queue mode: reserve rules are back (here: loading passed)');
reset role;

select * from finish();
rollback;
