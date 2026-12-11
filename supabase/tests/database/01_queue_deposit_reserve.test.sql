-- BR-9..BR-20, BR-23: booking hold, receipt order, reserve, 72h rule, distribution, timers.
begin;
select * from no_plan();
-- Legacy order mode (queue by receipt time, reserve, 72 h rule): still supported via settings.order_mode.
-- First-come mode (the default since 20261211000100) is tested in 08_first_come.
select tests.set_setting('order_mode', '"queue"');

-- ---------------------------------------------------------------- fixtures
create temp table fx (k text primary key, v uuid) on commit drop;
grant all on fx to authenticated;
insert into fx values
  ('staff',  tests.staff('77100000001')),
  ('client', tests.client('77100000002', 'Client One')),
  ('a',  tests.verified_driver('77100000011', 8)),
  ('b',  tests.verified_driver('77100000012', 8)),
  ('c',  tests.verified_driver('77100000013', 8)),
  ('d',  tests.verified_driver('77100000014', 6)),
  ('e',  tests.verified_driver('77100000015', 8)),
  ('f',  tests.new_user('77100000016'));                      -- unverified driver
insert into fx values ('o1', tests.order_with_cars((select v from fx where k = 'client'), 10));
insert into fx values ('o2', tests.order_with_cars((select v from fx where k = 'client'), 5));

create or replace function pg_temp.fx(p text) returns uuid language sql as $$ select v from fx where k = p $$;

-- ---------------------------------------------------------------- publish
select tests.as_user(pg_temp.fx('staff'));
select lives_ok($$ select public.staff_publish_order(pg_temp.fx('o1')) $$, 'staff publishes order 1');
select lives_ok($$ select public.staff_publish_order(pg_temp.fx('o2')) $$, 'staff publishes order 2');
select throws_ok($$ select public.staff_publish_order(pg_temp.fx('o1')) $$, 'P0001', 'INVALID_STATE', 'cannot publish twice');
reset role;
select is(tests.order_status(pg_temp.fx('o1')), 'published', 'order 1 is published');
select ok(tests.notified(pg_temp.fx('a'), 'order_published') = 2, 'verified drivers notified about new orders');

-- ---------------------------------------------------------------- eligibility
select tests.as_user(pg_temp.fx('f'));
select throws_ok($$ select public.driver_book(pg_temp.fx('o1')) $$, 'P0001', 'NOT_ELIGIBLE', 'unverified driver cannot book (BR-1)');
reset role;

-- ---------------------------------------------------------------- holds and capacity
select tests.as_user(pg_temp.fx('a'));
select lives_ok($$ select public.driver_book(pg_temp.fx('o1')) $$, 'A books order 1 (hold)');
select throws_ok($$ select public.driver_book(pg_temp.fx('o2')) $$, 'P0001', 'ALREADY_ENGAGED', 'one active booking per driver (BR-14)');
reset role;
insert into fx values ('a1', tests.booking_of(pg_temp.fx('o1'), pg_temp.fx('a')));
select is(tests.booking_status(pg_temp.fx('a1')), 'hold', 'A booking is a hold');
select is(app.order_free_capacity(pg_temp.fx('o1')), 2::numeric, '10 cars - 8 = 2 free');

select tests.as_user(pg_temp.fx('b'));
select lives_ok($$ select public.driver_book(pg_temp.fx('o1')) $$, 'B books order 1');
reset role;
insert into fx values ('b1', tests.booking_of(pg_temp.fx('o1'), pg_temp.fx('b')));
select is(tests.order_status(pg_temp.fx('o1')), 'staffed', 'order 1 staffed when capacity is covered (BR-13)');

select tests.as_user(pg_temp.fx('c'));
select throws_ok($$ select public.driver_book(pg_temp.fx('o1')) $$, 'P0001', 'NO_CAPACITY', 'no free places');
select lives_ok($$ select public.driver_join_reserve(pg_temp.fx('o1')) $$, 'C joins reserve (BR-15)');
reset role;
insert into fx values ('c1', tests.booking_of(pg_temp.fx('o1'), pg_temp.fx('c')));

select tests.as_user(pg_temp.fx('e'));
select lives_ok($$ select public.driver_join_reserve(pg_temp.fx('o1')) $$, 'E joins reserve second');
select throws_ok($$ select public.driver_join_reserve(pg_temp.fx('o2')) $$, 'P0001', 'HAS_CAPACITY', 'reserve only for staffed orders');
reset role;
insert into fx values ('e1', tests.booking_of(pg_temp.fx('o1'), pg_temp.fx('e')));

-- ---------------------------------------------------------------- receipts define queue order (BR-11)
select tests.as_user(pg_temp.fx('b'));
select throws_ok($$ select public.driver_submit_receipt(pg_temp.fx('b1'), 'someone-else/x.jpg') $$, 'P0001', 'INVALID_PATH', 'receipt must be in own folder');
select lives_ok($$ select public.driver_submit_receipt(pg_temp.fx('b1'), pg_temp.fx('b')::text || '/b1/receipt.jpg') $$, 'B uploads receipt first');
reset role;
select tests.as_user(pg_temp.fx('a'));
select lives_ok($$ select public.driver_submit_receipt(pg_temp.fx('a1'), pg_temp.fx('a')::text || '/a1/receipt.jpg') $$, 'A uploads receipt second');
reset role;

select is(app.queue_no(pg_temp.fx('b1')), 1, 'B is #1 in queue (earlier receipt)');
select is(app.queue_no(pg_temp.fx('a1')), 2, 'A is #2 in queue');
select is(tests.deposit_status(pg_temp.fx('a1')), 'pending', 'deposit pending until confirmed');
select ok(tests.notified(pg_temp.fx('staff'), 'receipt_review') = 2, 'staff notified about receipts');

-- ---------------------------------------------------------------- confirmation + distribution (BR-12, BR-23)
select tests.as_user(pg_temp.fx('staff'));
select throws_ok($$ select public.staff_review_receipt(pg_temp.fx('a1'), false, '') $$, 'P0001', 'REASON_REQUIRED', 'rejection needs a reason');
select lives_ok($$ select public.staff_review_receipt(pg_temp.fx('a1'), true) $$, 'staff confirms A');
select lives_ok($$ select public.staff_review_receipt(pg_temp.fx('b1'), true) $$, 'staff confirms B');
reset role;

select is(tests.booking_status(pg_temp.fx('b1')), 'confirmed', 'B confirmed');
select is(tests.deposit_status(pg_temp.fx('b1')), 'confirmed', 'B deposit confirmed');
select is(tests.trip_cars(tests.trip_of(pg_temp.fx('b1'))), 8, 'B (#1) gets 8 cars');
select is(tests.trip_cars(tests.trip_of(pg_temp.fx('a1'))), 2, 'A (#2) gets the remaining 2 cars');
select is((select min(c.seq) from cars c where c.trip_id = tests.trip_of(pg_temp.fx('b1'))), 1, 'B has cars starting from #1');
select ok(tests.notified(pg_temp.fx('a'), 'booking_confirmed') = 1, 'A notified about confirmation');

-- ---------------------------------------------------------------- free cancel >= 72h (BR-18) and reserve offer (BR-16)
select tests.as_user(pg_temp.fx('a'));
select is((public.driver_cancel_preview(pg_temp.fx('a1')) ->> 'refundable')::boolean, true, 'preview: refundable 5 days before loading');
select is(public.driver_cancel_booking(pg_temp.fx('a1'), 'changed plans') ->> 'deposit_status', 'to_refund', 'A cancels >=72h: deposit to refund');
reset role;
select is(tests.booking_status(pg_temp.fx('a1')), 'cancelled_by_driver', 'A booking cancelled');
select is((select status::text from trips where id = tests.trip_of(pg_temp.fx('a1'))), 'cancelled', 'A trip cancelled');
select is(tests.booking_status(pg_temp.fx('c1')), 'reserve_offered', 'first in reserve (C) gets the offer');
select is(tests.booking_status(pg_temp.fx('e1')), 'reserve', 'E stays in reserve');
select ok(tests.notified(pg_temp.fx('c'), 'reserve_offer') = 1, 'C notified about the offer');
select ok(tests.notified(pg_temp.fx('staff'), 'booking_cancelled') = 1, 'staff notified about cancellation');
select is((select count(*)::int from cars where order_id = pg_temp.fx('o1') and trip_id is null), 2, '2 cars unassigned after cancel');

select tests.as_user(pg_temp.fx('c'));
select lives_ok($$ select public.driver_submit_receipt(pg_temp.fx('c1'), pg_temp.fx('c')::text || '/c1/r.jpg') $$, 'C pays within the offer window');
reset role;
select tests.as_user(pg_temp.fx('staff'));
select lives_ok($$ select public.staff_review_receipt(pg_temp.fx('c1'), true) $$, 'staff confirms C');
reset role;
select is(tests.trip_cars(tests.trip_of(pg_temp.fx('c1'))), 2, 'C gets the 2 freed cars');

-- ---------------------------------------------------------------- late cancel < 72h => forfeited (BR-19)
select tests.set_loading(pg_temp.fx('o1'), '2 days');
select tests.as_user(pg_temp.fx('c'));
select is((public.driver_cancel_preview(pg_temp.fx('c1')) ->> 'refundable')::boolean, false, 'preview: not refundable 2 days before');
select is(public.driver_cancel_booking(pg_temp.fx('c1')) ->> 'deposit_status', 'forfeited', 'C cancels <72h: deposit forfeited');
reset role;
select is(tests.booking_status(pg_temp.fx('e1')), 'reserve_offered', 'next reservist (E) gets the offer');

-- ---------------------------------------------------------------- offer timeout => next / staff notified (BR-16, BR-17)
update bookings set offer_expires_at = now() - interval '1 minute' where id = pg_temp.fx('e1');
select app.tick();
select is(tests.booking_status(pg_temp.fx('e1')), 'offer_expired', 'E did not pay in time');
select ok(tests.notified(pg_temp.fx('staff'), 'slot_free') >= 1, 'staff notified that a place is free and reserve is empty');
select is(tests.order_status(pg_temp.fx('o1')), 'published', 'order 1 open again');

-- ---------------------------------------------------------------- hold timeout (BR-10)
select tests.as_user(pg_temp.fx('d'));
select lives_ok($$ select public.driver_book(pg_temp.fx('o1')) $$, 'D books');
reset role;
insert into fx values ('d1', tests.booking_of(pg_temp.fx('o1'), pg_temp.fx('d')));
update bookings set hold_expires_at = now() - interval '1 minute' where id = pg_temp.fx('d1');
select app.tick();
select is(tests.booking_status(pg_temp.fx('d1')), 'expired', 'hold expired after 30 minutes without receipt');
select ok(tests.notified(pg_temp.fx('d'), 'hold_expired') = 1, 'D notified about expiry');
select tests.as_user(pg_temp.fx('d'));
select throws_ok($$ select public.driver_submit_receipt(pg_temp.fx('d1'), pg_temp.fx('d')::text || '/d1/r.jpg') $$, 'P0001', 'BOOKING_EXPIRED', 'no receipt after expiry');

-- ---------------------------------------------------------------- receipt rejection (BR-12)
select lives_ok($$ select public.driver_book(pg_temp.fx('o1')) $$, 'D books again');
reset role;
delete from fx where k = 'd1';
insert into fx values ('d2', tests.booking_of(pg_temp.fx('o1'), pg_temp.fx('d')));
select tests.as_user(pg_temp.fx('d'));
select lives_ok($$ select public.driver_submit_receipt(pg_temp.fx('d2'), pg_temp.fx('d')::text || '/d2/r.jpg') $$, 'D uploads a receipt');
reset role;
select tests.as_user(pg_temp.fx('staff'));
select lives_ok($$ select public.staff_review_receipt(pg_temp.fx('d2'), false, 'Сумма не поступила') $$, 'staff rejects D');
reset role;
select is(tests.booking_status(pg_temp.fx('d2')), 'rejected', 'D booking rejected');
select is(tests.deposit_status(pg_temp.fx('d2')), 'rejected', 'D deposit rejected');

-- ---------------------------------------------------------------- reschedule => free cancel (BR-20)
select tests.as_user(pg_temp.fx('staff'));
select lives_ok($$ select public.staff_reschedule_order(pg_temp.fx('o1'), now() + interval '30 hours') $$, 'staff moves loading date');
reset role;
select ok((select free_cancel from bookings where id = pg_temp.fx('b1')), 'existing booking gets free cancel');
select tests.as_user(pg_temp.fx('b'));
select is((public.driver_cancel_preview(pg_temp.fx('b1')) ->> 'refundable')::boolean, true, 'B may cancel with refund after reschedule even <72h');
reset role;
select ok(tests.notified(tests.client_user(pg_temp.fx('client')), 'order_rescheduled') = 1, 'client notified about new date');

-- ---------------------------------------------------------------- company cancels order (BR-20)
select tests.as_user(pg_temp.fx('e'));
select lives_ok($$ select public.driver_book(pg_temp.fx('o2')) $$, 'E books order 2');
reset role;
insert into fx values ('e2', tests.booking_of(pg_temp.fx('o2'), pg_temp.fx('e')));
select tests.as_user(pg_temp.fx('e'));
select lives_ok($$ select public.driver_submit_receipt(pg_temp.fx('e2'), pg_temp.fx('e')::text || '/e2/r.jpg') $$, 'E pays for order 2');
reset role;
select tests.as_user(pg_temp.fx('staff'));
select throws_ok($$ select public.staff_cancel_order(pg_temp.fx('o2'), '') $$, 'P0001', 'REASON_REQUIRED', 'cancel needs a reason');
select lives_ok($$ select public.staff_cancel_order(pg_temp.fx('o2'), 'Клиент отменил') $$, 'staff cancels order 2');
reset role;
select is(tests.order_status(pg_temp.fx('o2')), 'cancelled', 'order 2 cancelled');
select is(tests.booking_status(pg_temp.fx('e2')), 'cancelled_by_company', 'E booking cancelled by company');
select is(tests.deposit_status(pg_temp.fx('e2')), 'to_refund', 'E deposit to refund');
select ok(tests.notified(pg_temp.fx('e'), 'order_cancelled') = 1, 'E notified');

-- ---------------------------------------------------------------- deposit refund mark
select tests.as_user(pg_temp.fx('staff'));
select lives_ok($$ select public.staff_mark_deposit_refunded((select id from deposits where booking_id = pg_temp.fx('a1')), 'Kaspi') $$,
                'staff marks A deposit refunded');
select throws_ok($$ select public.staff_mark_deposit_refunded((select id from deposits where booking_id = pg_temp.fx('c1'))) $$,
                 'P0001', 'INVALID_STATE', 'forfeited deposit cannot be refunded');
reset role;
select is(tests.deposit_status(pg_temp.fx('a1')), 'refunded', 'A deposit refunded');
select ok(tests.notified(pg_temp.fx('a'), 'deposit_refunded') = 1, 'A notified about refund');

-- ---------------------------------------------------------------- guards
select tests.as_user(pg_temp.fx('staff'));
select throws_ok($$ update orders set status = 'completed' where id = pg_temp.fx('o1') $$, 'P0001', 'USE_RPC', 'status changes only via RPC');
select throws_ok($$ update orders set loading_at = now() + interval '9 days' where id = pg_temp.fx('o1') $$, 'P0001', 'ORDER_LOCKED_FIELDS', 'loading date only via reschedule');
reset role;

select * from finish();
rollback;
