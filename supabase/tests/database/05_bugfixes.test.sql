-- B-1..B-4 from docs/GRILL_REVIEW.md
begin;
select * from no_plan();
-- Legacy order mode (queue by receipt time, reserve, 72 h rule): still supported via settings.order_mode.
-- First-come mode (the default since 20261211000100) is tested in 08_first_come.
select tests.set_setting('order_mode', '"queue"');

create temp table fx (k text primary key, v uuid) on commit drop;
grant all on fx to authenticated;
create or replace function pg_temp.fx(p text) returns uuid language sql as $$ select v from fx where k = p $$;

insert into fx values
  ('staff',  tests.staff('b5staff')),
  ('client', tests.client('b5client', 'Client B5')),
  ('a', tests.verified_driver('77500000011', 8)),
  ('b', tests.verified_driver('77500000012', 8)),
  ('r', tests.verified_driver('77500000013', 8));

create or replace function pg_temp.confirm(p_order uuid, p_driver uuid) returns uuid language plpgsql as $$
declare v_b uuid;
begin
  perform tests.as_user(p_driver);
  perform public.driver_book(p_order);
  v_b := tests.booking_of(p_order, p_driver);
  perform public.driver_submit_receipt(v_b, p_driver::text || '/' || v_b::text || '/r.jpg');
  perform tests.as_user(pg_temp.fx('staff'));
  perform public.staff_review_receipt(v_b, true);
  perform set_config('role', 'postgres', true);
  return v_b;
end $$;

-- ---------------------------------------------------------------- B-1
select is((select count(*)::int from pg_policies where schemaname = 'storage' and policyname = 'driver_docs_update'), 0,
          'B-1: drivers cannot overwrite document files (no UPDATE policy on driver-docs)');

-- ---------------------------------------------------------------- B-2: offer never outlives loading - 1 h
insert into fx values ('o1', tests.order_with_cars(pg_temp.fx('client'), 8));
select tests.as_user(pg_temp.fx('staff'));
select public.staff_publish_order(pg_temp.fx('o1'));
reset role;
insert into fx values ('a1', pg_temp.confirm(pg_temp.fx('o1'), pg_temp.fx('a')));
reset role;
select tests.as_user(pg_temp.fx('r'));
select public.driver_join_reserve(pg_temp.fx('o1'));
reset role;
insert into fx values ('r1', tests.booking_of(pg_temp.fx('o1'), pg_temp.fx('r')));
select tests.set_loading(pg_temp.fx('o1'), '2 hours');
select tests.as_user(pg_temp.fx('a'));
select public.driver_cancel_booking(pg_temp.fx('a1'));
reset role;
select is(tests.booking_status(pg_temp.fx('r1')), 'reserve_offered', 'B-2: reservist gets the place 2 h before loading');
select ok((select offer_expires_at between now() + interval '59 minutes' and now() + interval '61 minutes'
           from bookings where id = pg_temp.fx('r1')),
          'B-2: offer expires 1 h before loading, not after 3 h');

-- 40 minutes before loading: nobody is offered, dispatcher is told
insert into fx values ('o2', tests.order_with_cars(pg_temp.fx('client'), 8));
select tests.as_user(pg_temp.fx('staff'));
select public.staff_publish_order(pg_temp.fx('o2'));
reset role;
update bookings set status = 'reserve_left' where id = pg_temp.fx('r1');   -- free R for the next order
insert into fx values ('b2', pg_temp.confirm(pg_temp.fx('o2'), pg_temp.fx('b')));
reset role;
select tests.as_user(pg_temp.fx('r'));
select public.driver_join_reserve(pg_temp.fx('o2'));
reset role;
insert into fx values ('r2', tests.booking_of(pg_temp.fx('o2'), pg_temp.fx('r')));
select tests.set_loading(pg_temp.fx('o2'), '40 minutes');
delete from notifications where type = 'slot_free';
select tests.as_user(pg_temp.fx('b'));
select public.driver_cancel_booking(pg_temp.fx('b2'));
reset role;
select is(tests.booking_status(pg_temp.fx('r2')), 'reserve', 'B-2: 40 min before loading the reservist is not offered');
select ok(tests.notified(pg_temp.fx('staff'), 'slot_free') >= 1, 'B-2: dispatcher is told that a place is free');

-- ---------------------------------------------------------------- B-3: truck left without cars
update bookings set status = 'reserve_left' where id = pg_temp.fx('r2');
insert into fx values ('o3', tests.order_with_cars(pg_temp.fx('client'), 10));
select tests.as_user(pg_temp.fx('staff'));
select public.staff_publish_order(pg_temp.fx('o3'));
reset role;
insert into fx values ('a3', pg_temp.confirm(pg_temp.fx('o3'), pg_temp.fx('a')));
reset role;
insert into fx values ('r3', pg_temp.confirm(pg_temp.fx('o3'), pg_temp.fx('r')));
reset role;
select is(tests.trip_cars(tests.trip_of(pg_temp.fx('r3'))), 2, 'second truck has 2 of 10 cars');
select tests.as_user(pg_temp.fx('staff'));
delete from cars where order_id = pg_temp.fx('o3') and seq > 8;
reset role;
select is(tests.trip_cars(tests.trip_of(pg_temp.fx('r3'))), 0, 'after deleting 2 cars the second truck is empty');
select ok(tests.notified(pg_temp.fx('staff'), 'trip_without_cars') >= 1, 'B-3: dispatcher is told about the empty truck');
select tests.as_user(pg_temp.fx('staff'));
select ok((public.staff_dashboard() ->> 'empty_trips')::int >= 1, 'B-3: dashboard counts empty trucks');
select lives_ok($$ select public.staff_remove_booking(pg_temp.fx('r3'), 'Авто стало меньше') $$, 'dispatcher removes the driver');
reset role;
select is(tests.deposit_status(pg_temp.fx('r3')), 'to_refund', 'B-3: removed driver gets the full deposit back');

-- ---------------------------------------------------------------- B-4: clients never see money
select tests.as_user(tests.client_user(pg_temp.fx('client')));
select throws_ok($$ select rate_per_unit from orders limit 1 $$, '42501', null, 'B-4: client cannot read rate_per_unit (ex rate_per_car) from orders');
select throws_ok($$ select deposit_amount from orders limit 1 $$, '42501', null, 'B-4: client cannot read deposit_amount');
select throws_ok($$ select notes from orders limit 1 $$, '42501', null, 'B-4: client cannot read internal notes');
select throws_ok($$ select rate_override from trips limit 1 $$, '42501', null, 'B-4: client cannot read trip rate override');
select ok((select count(*) from v_orders) >= 3, 'client still sees its orders');
select ok((select bool_and(rate_per_car is null and deposit_amount is null and notes is null) from v_orders),
          'B-4: v_orders hides money and notes from the client');
select ok((select bool_and(rate is null) from v_trips), 'B-4: v_trips hides the driver pay from the client');
reset role;

select tests.as_user(pg_temp.fx('staff'));
select is((select rate_per_car from v_orders where id = pg_temp.fx('o3')), 50000.00::numeric, 'staff sees the rate');
select throws_ok($$ select rate_per_unit from orders limit 1 $$, '42501', null, 'staff reads money only through v_orders');
reset role;

select tests.as_user(pg_temp.fx('a'));
select is((select rate_per_car from public.orders_feed() where id = pg_temp.fx('o3')), 50000.00::numeric, 'drivers still see the rate in the order feed');
select is((select rate_per_car from v_orders where id = pg_temp.fx('o3')), 50000.00::numeric, 'driver of the order sees the rate per car');
select is((select client_name from v_orders where id = pg_temp.fx('o3')), null, 'driver does not see the client company');
reset role;

insert into fx values ('draft', tests.order_with_cars(pg_temp.fx('client'), 3));
select tests.as_user(pg_temp.fx('b'));
select is((select count(*)::int from v_orders where id = pg_temp.fx('draft')), 0, 'v_orders keeps row-level visibility (drafts hidden from drivers)');
reset role;
insert into fx values ('other', tests.client('b5other', 'Other Co'));
select tests.as_user(tests.client_user(pg_temp.fx('other')));
select is((select count(*)::int from v_orders), 0, 'v_orders keeps row-level visibility (foreign client sees nothing)');
reset role;

select * from finish();
rollback;
