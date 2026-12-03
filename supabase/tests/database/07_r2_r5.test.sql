-- GRILL_REVIEW R-2..R-5, acceptance criteria 4..7: deduction on a closed dispute, driver phone hidden
-- from the client until "Arrived", one more booking while on the road, account deletion.
begin;
select * from no_plan();

create temp table fx (k text primary key, v uuid) on commit drop;
grant all on fx to authenticated;
create or replace function pg_temp.fx(p text) returns uuid language sql as $$ select v from fx where k = p $$;

insert into fx values
  ('staff',  tests.staff('r25_staff')),
  ('client', tests.client('r25_client', 'R25 Client')),
  ('a', tests.verified_driver('77700000011', 8)),
  ('b', tests.verified_driver('77700000012', 8)),
  ('c', tests.verified_driver('77700000013', 8));
insert into fx values ('cu', tests.client_user(pg_temp.fx('client')));
insert into fx values ('o',  tests.order_with_cars(pg_temp.fx('client'), 8));   -- 8 x 50 000, deposit 5 000
insert into fx values ('o2', tests.order_with_cars(pg_temp.fx('client'), 3));
insert into fx values ('o3', tests.order_with_cars(pg_temp.fx('client'), 3));
insert into fx values ('o4', tests.order_with_cars(pg_temp.fx('client'), 3));

create or replace function pg_temp.book(p_order uuid, p_driver uuid) returns uuid language plpgsql as $$
begin
  perform tests.as_user(p_driver);
  perform public.driver_book(p_order);
  perform set_config('role', 'postgres', true);
  return tests.booking_of(p_order, p_driver);
end $$;
create or replace function pg_temp.confirm(p_booking uuid, p_driver uuid) returns uuid language plpgsql as $$
begin
  perform tests.as_user(p_driver);
  perform public.driver_submit_receipt(p_booking, p_driver::text || '/' || p_booking::text || '/r.jpg');
  perform tests.as_user(pg_temp.fx('staff'));
  perform public.staff_review_receipt(p_booking, true);
  perform set_config('role', 'postgres', true);
  return tests.trip_of(p_booking);
end $$;
-- dispatcher moves the trip manually (A-11): no media needed in this test
create or replace function pg_temp.move(p_trip uuid, variadic p_statuses public.trip_status[]) returns void language plpgsql as $$
declare s public.trip_status;
begin
  perform tests.as_user(pg_temp.fx('staff'));
  foreach s in array p_statuses loop
    perform public.staff_set_trip_status(p_trip, s, 'test');
  end loop;
  perform set_config('role', 'postgres', true);
end $$;

select tests.as_user(pg_temp.fx('staff'));
select public.staff_publish_order(pg_temp.fx('o'));
select public.staff_publish_order(pg_temp.fx('o2'));
select public.staff_publish_order(pg_temp.fx('o3'));
select public.staff_publish_order(pg_temp.fx('o4'));
reset role;

insert into fx values ('ba', pg_temp.book(pg_temp.fx('o'), pg_temp.fx('a')));
insert into fx values ('t', pg_temp.confirm(pg_temp.fx('ba'), pg_temp.fx('a')));
select is(tests.trip_cars(pg_temp.fx('t')), 8, 'trip of driver A has 8 cars');

-- ---------------------------------------------------------------- R-4 (criterion 6)
select tests.as_user(pg_temp.fx('a'));
select throws_ok($$ select public.driver_book(pg_temp.fx('o2')) $$, 'P0001', 'ALREADY_ENGAGED',
                 'BR-14: before the road a second booking is refused');
reset role;
select pg_temp.move(pg_temp.fx('t'), 'to_loading', 'at_loading', 'in_transit');
select ok((select on_trip from bookings where id = pg_temp.fx('ba')), 'booking of a trip on the road leaves the limit');
select tests.as_user(pg_temp.fx('a'));
select lives_ok($$ select public.driver_book(pg_temp.fx('o2')) $$, 'R-4: "in transit" driver books the next order');
select throws_ok($$ select public.driver_book(pg_temp.fx('o3')) $$, 'P0001', 'ALREADY_ENGAGED',
                 'R-4: but only one more booking');
select throws_ok($$ select public.driver_join_reserve(pg_temp.fx('o3')) $$, 'P0001', null,
                 'R-4: and no reserve place on top of it');
reset role;
insert into fx values ('ba2', tests.booking_of(pg_temp.fx('o2'), pg_temp.fx('a')));
insert into fx values ('t2', pg_temp.confirm(pg_temp.fx('ba2'), pg_temp.fx('a')));
select is(tests.booking_status(pg_temp.fx('ba2')), 'confirmed', 'next booking confirmed while the first trip is on the road');
select tests.as_user(pg_temp.fx('a'));
select throws_ok($$ select public.driver_set_trip_status(pg_temp.fx('t2'), 'to_loading') $$, 'P0001', 'OTHER_TRIP_ACTIVE',
                 'R-4: the next trip cannot start while the current one is not unloaded');
reset role;

-- ---------------------------------------------------------------- R-3 (criterion 5)
select tests.as_user(pg_temp.fx('cu'));
select is((select count(*)::int from profiles where id = pg_temp.fx('a')), 0, 'R-3: client cannot read the driver profile row');
select is((select driver_name from v_trips where id = pg_temp.fx('t')), 'Driver 77700000011', 'client sees the driver name');
select is((select driver_phone from v_trips where id = pg_temp.fx('t')), null, 'R-3: "in transit" => no phone for the client');
select is((select count(*)::int from trucks where driver_id = pg_temp.fx('a')), 1, 'client still sees the truck plates');
reset role;
select tests.as_user(pg_temp.fx('a'));
select is((select driver_phone from v_trips where id = pg_temp.fx('t')), '77700000011', 'the driver sees his own phone');
reset role;
select tests.as_user(pg_temp.fx('staff'));
select is((select driver_phone from v_trips where id = pg_temp.fx('t')), '77700000011', 'staff always see the phone');
reset role;

select pg_temp.move(pg_temp.fx('t'), 'arrived');
select tests.as_user(pg_temp.fx('cu'));
select is((select driver_phone from v_trips where id = pg_temp.fx('t')), '77700000011', 'R-3: "arrived" => client sees the phone');
select is((select driver_phone from v_trips where id = pg_temp.fx('t2')), null, 'but not on the other trip that is only formed');
reset role;
select tests.set_setting('driver_phone_from_status', '"never"');
select tests.as_user(pg_temp.fx('cu'));
select is((select driver_phone from v_trips where id = pg_temp.fx('t')), null, 'setting "never" hides the phone');
reset role;
select tests.set_setting('driver_phone_from_status', '"formed"');
select tests.as_user(pg_temp.fx('cu'));
select is((select driver_phone from v_trips where id = pg_temp.fx('t2')), '77700000011', 'setting "formed" shows it always');
reset role;
select tests.set_setting('driver_phone_from_status', '"arrived"');

-- ---------------------------------------------------------------- R-2 (criterion 4)
select pg_temp.move(pg_temp.fx('t'), 'unloaded');
select tests.as_user(pg_temp.fx('cu'));
select public.client_decide_trip(pg_temp.fx('t'), false, 'Царапина на авто №3');
reset role;
select tests.as_user(pg_temp.fx('staff'));
select is((public.staff_trip_settlement(pg_temp.fx('t')) ->> 'max_deduction')::numeric, 405000::numeric,
          'max deduction = 8 x 50 000 + 5 000');
select throws_ok($$ select public.staff_close_trip(pg_temp.fx('t'), 'Вина водителя', 100000, ' ') $$,
                 'P0001', 'REASON_REQUIRED', 'deduction needs a reason');
select throws_ok($$ select public.staff_close_trip(pg_temp.fx('t'), 'Вина водителя', 405000.01, 'Ремонт') $$,
                 'P0001', 'DEDUCTION_TOO_LARGE', 'deduction above the payout is refused');
select throws_ok($$ select public.staff_close_trip(pg_temp.fx('t'), 'Вина водителя', -1, 'Ремонт') $$,
                 'P0001', 'VALIDATION', 'negative deduction is refused');
select lives_ok($$ select public.staff_close_trip(pg_temp.fx('t'), 'Вина водителя', 100000, 'Ремонт бампера авто №3') $$,
                'dispute closed with a deduction of 100 000');
reset role;
select is((select total from payouts where trip_id = pg_temp.fx('t')), 305000.00::numeric,
          'R-2: payout = 8 x 50 000 + 5 000 - 100 000 = 305 000');
select ok(tests.notified(pg_temp.fx('a'), 'payout_deduction') = 1, 'driver notified about the deduction');
select is(tests.booking_status(pg_temp.fx('ba')), 'completed', 'closing does not collide with the next booking (R-4)');
select tests.as_user(pg_temp.fx('a'));
select is((select payout_deduction from public.driver_my_bookings() where id = pg_temp.fx('ba')), 100000.00::numeric,
          'driver sees the deduction');
select is((select payout_deduction_reason from public.driver_my_bookings() where id = pg_temp.fx('ba')), 'Ремонт бампера авто №3',
          'and its reason');
select is((select payout_total from public.driver_my_bookings() where id = pg_temp.fx('ba')), 305000.00::numeric,
          'and the net total');
reset role;
select tests.as_user(pg_temp.fx('cu'));
select is((select count(*)::int from payouts), 0, 'client never sees payouts');
reset role;

-- deduction only for a dispute
insert into fx values ('bb', pg_temp.book(pg_temp.fx('o3'), pg_temp.fx('b')));
insert into fx values ('tb', pg_temp.confirm(pg_temp.fx('bb'), pg_temp.fx('b')));
select pg_temp.move(pg_temp.fx('tb'), 'to_loading', 'at_loading', 'in_transit', 'arrived', 'unloaded');
select tests.as_user(pg_temp.fx('staff'));
select throws_ok($$ select public.staff_close_trip(pg_temp.fx('tb'), null, 1000, 'Штраф') $$,
                 'P0001', 'DEDUCTION_ONLY_DISPUTE', 'deduction only when a dispute is closed');
select lives_ok($$ select public.staff_close_trip(pg_temp.fx('tb')) $$, 'old two-argument call still works');
reset role;
select is((select total from payouts where trip_id = pg_temp.fx('tb')), 155000.00::numeric, 'no deduction => 3 x 50 000 + 5 000');

-- now the next trip of A can start
select tests.as_user(pg_temp.fx('a'));
select lives_ok($$ select public.driver_set_trip_status(pg_temp.fx('t2'), 'to_loading') $$,
                'next trip starts once the previous one is unloaded');
reset role;

-- ---------------------------------------------------------------- R-5 (criterion 7)
select tests.as_user(pg_temp.fx('staff'));
select throws_ok($$ select public.staff_anonymize_user(pg_temp.fx('c')) $$, 'P0001', 'NO_DELETION_REQUEST',
                 'no anonymisation without a request');
reset role;
insert into fx values ('bc', pg_temp.book(pg_temp.fx('o4'), pg_temp.fx('c')));   -- a hold
select tests.as_user(pg_temp.fx('c'));
select lives_ok($$ select public.request_account_deletion() $$, 'driver C asks to delete the account');
select throws_ok($$ select public.driver_book(pg_temp.fx('o4')) $$, 'P0001', 'NOT_ALLOWED', 'R-5: blocked at once');
reset role;
select is((select status::text from profiles where id = pg_temp.fx('c')), 'blocked', 'profile blocked');
select is((select banned_until from auth.users where id = pg_temp.fx('c')), 'infinity'::timestamptz, 'login banned in auth');
select is(tests.booking_status(pg_temp.fx('bc')), 'expired', 'his hold is released');
select ok(tests.notified(pg_temp.fx('staff'), 'account_deletion_requested') = 1, 'staff notified');

-- A asks while he has an open trip and an unpaid payout => cannot be anonymised yet
select tests.as_user(pg_temp.fx('a'));
select public.request_account_deletion();
reset role;
select tests.as_user(pg_temp.fx('staff'));
select is((select blockers from public.staff_deletion_requests() where id = pg_temp.fx('a')),
          array['ACTIVE_BOOKING', 'ACTIVE_TRIP', 'DEPOSIT_OPEN', 'PAYOUT_OPEN'], 'blockers listed for A');
select throws_ok($$ select public.staff_anonymize_user(pg_temp.fx('a')) $$, 'P0001', 'DELETION_BLOCKED',
                 'R-5: waits for the trip and settlements');
select is((select blockers from public.staff_deletion_requests() where id = pg_temp.fx('c')), '{}'::text[], 'C is ready');
select lives_ok($$ select public.staff_anonymize_user(pg_temp.fx('c')) $$, 'C anonymised');
select lives_ok($$ select public.staff_anonymize_user(pg_temp.fx('c')) $$, 'repeat is harmless (files retry)');
reset role;
select ok((select full_name like 'Удалён #%' and phone is null and deleted_at is not null from profiles where id = pg_temp.fx('c')),
          'R-5: name and phone gone');
select is((select count(*)::int from driver_documents where driver_id = pg_temp.fx('c')), 0, 'document rows deleted');
select ok((select email is null and phone is null from auth.users where id = pg_temp.fx('c')), 'auth record stripped');
select is((select count(*)::int from bookings where driver_id = pg_temp.fx('c')), 1, 'bookings history stays');

-- B: paid payout stays after anonymisation
select tests.as_user(pg_temp.fx('staff'));
select public.staff_mark_payout_paid((select id from payouts where trip_id = pg_temp.fx('tb')));
reset role;
select tests.as_user(pg_temp.fx('b'));
select public.request_account_deletion();
reset role;
select tests.as_user(pg_temp.fx('staff'));
select lives_ok($$ select public.staff_anonymize_user(pg_temp.fx('b')) $$, 'B anonymised after settlement');
select is((select total from v_payouts where trip_id = pg_temp.fx('tb')), 155000.00::numeric, 'R-5: payout stays');
select ok((select driver_name like 'Удалён #%' and driver_phone is null from v_payouts where trip_id = pg_temp.fx('tb')),
          'payout is nameless');
reset role;

-- a client user can delete the account too
select tests.as_user(pg_temp.fx('cu'));
select lives_ok($$ select public.request_account_deletion() $$, 'client asks to delete the account');
reset role;
select tests.as_user(pg_temp.fx('staff'));
select lives_ok($$ select public.staff_anonymize_user(pg_temp.fx('cu')) $$, 'client user anonymised');
reset role;
select ok((select email is null from profiles where id = pg_temp.fx('cu')), 'client e-mail gone');
select is((select count(*)::int from orders where client_id = pg_temp.fx('client')), 4, 'orders of the company stay');

-- staff cannot use the self-service request
select tests.as_user(pg_temp.fx('staff'));
select throws_ok($$ select public.request_account_deletion() $$, 'P0001', 'NOT_ALLOWED', 'staff accounts are removed by the admin');
reset role;
select tests.as_user(pg_temp.fx('cu'));
select throws_ok($$ select public.staff_anonymize_user(pg_temp.fx('a')) $$, 'P0001', 'NOT_ALLOWED', 'only staff anonymise');
reset role;

select * from finish();
rollback;
