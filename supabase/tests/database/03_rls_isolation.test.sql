-- Acceptance criterion 5: clients see only their orders, drivers only cars of their own trip,
-- driver documents never reach clients, anon sees nothing.
begin;
select * from no_plan();
-- Legacy order mode (queue by receipt time, reserve, 72 h rule): still supported via settings.order_mode.
-- First-come mode (the default since 20261211000100) is tested in 08_first_come.
select tests.set_setting('order_mode', '"queue"');

create temp table fx (k text primary key, v uuid) on commit drop;
grant all on fx to authenticated, anon;
create or replace function pg_temp.fx(p text) returns uuid language sql as $$ select v from fx where k = p $$;

insert into fx values
  ('staff', tests.staff('77300000001')),
  ('c1', tests.client('77300000002', 'Client A')),
  ('c2', tests.client('77300000003', 'Client B')),
  ('a', tests.verified_driver('77300000011', 8)),
  ('b', tests.verified_driver('77300000012', 8));
insert into fx values ('o1', tests.order_with_cars(pg_temp.fx('c1'), 4));
insert into fx values ('o2', tests.order_with_cars(pg_temp.fx('c2'), 4));

select tests.as_user(pg_temp.fx('staff'));
select public.staff_publish_order(pg_temp.fx('o1'));
reset role;
select tests.as_user(pg_temp.fx('a'));
select public.driver_book(pg_temp.fx('o1'));
reset role;
insert into fx values ('ba', tests.booking_of(pg_temp.fx('o1'), pg_temp.fx('a')));
select tests.as_user(pg_temp.fx('a'));
select public.driver_submit_receipt(pg_temp.fx('ba'), pg_temp.fx('a')::text || '/r.jpg');
reset role;
select tests.as_user(pg_temp.fx('staff'));
select public.staff_review_receipt(pg_temp.fx('ba'), true);
reset role;

-- ---------------------------------------------------------------- client isolation
select tests.as_user(tests.client_user(pg_temp.fx('c1')));
select is((select count(*)::int from orders), 1, 'client A sees exactly its order');
select is((select count(*)::int from cars), 4, 'client A sees its cars');
select is((select count(*)::int from v_trips), 1, 'client A sees its trip');
select ok((select rate is null from v_trips limit 1), 'client does not see the driver pay');
select is((select count(*)::int from profiles where id = pg_temp.fx('a')), 0, 'client cannot read driver profiles (R-3)');
select ok((select driver_name is not null and driver_phone is null from v_trips limit 1),
          'client sees the driver name, the phone only from "Arrived" (R-3)');
select is((select count(*)::int from trucks), 1, 'client sees truck plates of its trip');
select is((select count(*)::int from driver_documents), 0, 'client never sees driver documents');
select is((select count(*)::int from bookings), 0, 'client does not see bookings');
select is((select count(*)::int from deposits), 0, 'client does not see deposits');
reset role;

select tests.as_user(tests.client_user(pg_temp.fx('c2')));
select is((select count(*)::int from orders where id = pg_temp.fx('o1')), 0, 'client B cannot see client A order');
select is((select count(*)::int from v_trips), 0, 'client B sees no foreign trips');
select is((select count(*)::int from profiles where id = pg_temp.fx('a')), 0, 'client B cannot see the driver');
select is((select count(*)::int from cars where order_id = pg_temp.fx('o1')), 0, 'client B cannot see foreign cars');
reset role;

-- ---------------------------------------------------------------- driver isolation
select tests.as_user(pg_temp.fx('b'));
select is((select count(*)::int from cars where order_id = pg_temp.fx('o1')), 0, 'driver B cannot see cars of A trip (BR-25)');
select is((select count(*)::int from bookings where driver_id = pg_temp.fx('a')), 0, 'driver B cannot see A bookings');
select is((select count(*)::int from driver_documents where driver_id = pg_temp.fx('a')), 0, 'driver B cannot see A documents');
select is((select count(*)::int from v_trips), 0, 'driver B sees no trips');
select is((select count(*)::int from orders where id = pg_temp.fx('o2')), 0, 'drafts are invisible to drivers');
select is((select count(*)::int from public.orders_feed()), 1, 'feed shows the published order');
select is((select count(*)::int from clients), 0, 'drivers do not see clients');
select throws_ok($$ insert into cars (order_id, seq, vin) values (pg_temp.fx('o1'), 99, 'LVVDB11B0RD999999') $$, '42501', null, 'driver cannot insert cars');
select throws_ok($$ select public.staff_review_receipt(pg_temp.fx('ba'), true) $$, 'P0001', 'NOT_ALLOWED', 'driver cannot call staff RPC');
update orders set notes = 'hacked' where id = pg_temp.fx('o1');
reset role;
select is((select notes from orders where id = pg_temp.fx('o1')), null, 'driver update of orders has no effect');

select tests.as_user(pg_temp.fx('a'));
select is((select count(*)::int from cars where order_id = pg_temp.fx('o1')), 4, 'driver A sees cars of own trip');
select is((select count(*)::int from v_trips), 1, 'driver A sees own trip');
select ok((select rate is not null from v_trips limit 1), 'driver sees own rate');
select is((select count(*)::int from driver_documents), 6, 'driver A sees own documents');
select throws_ok($$ select public.client_decide_trip(tests.trip_of(pg_temp.fx('ba')), true) $$, 'P0001', 'NOT_ALLOWED', 'driver cannot accept trips');
reset role;

-- ---------------------------------------------------------------- client cannot touch staff functions
select tests.as_user(tests.client_user(pg_temp.fx('c1')));
select throws_ok($$ select public.staff_dashboard() $$, 'P0001', 'NOT_ALLOWED', 'client cannot call staff RPC');
select throws_ok($$ select public.driver_book(pg_temp.fx('o1')) $$, 'P0001', 'NOT_ALLOWED', 'client cannot book');
reset role;

-- ---------------------------------------------------------------- staff sees all
select tests.as_user(pg_temp.fx('staff'));
select ok((select count(*)::int from orders) >= 2, 'staff sees all orders');
select ok((select count(*)::int from driver_documents) >= 12, 'staff sees driver documents');
reset role;

-- ---------------------------------------------------------------- anon
set local role anon;
select throws_ok($$ select count(*) from orders $$, '42501', null, 'anon has no access to tables');
select throws_ok($$ select public.orders_feed() $$, '42501', null, 'anon cannot call RPC');
reset role;

-- ---------------------------------------------------------------- blocked users lose access
select tests.as_user(pg_temp.fx('staff'));
select lives_ok($$ select public.staff_set_user_block(pg_temp.fx('b'), true, 'Фальшивые документы') $$, 'staff blocks driver B');
reset role;
select tests.as_user(pg_temp.fx('b'));
select throws_ok($$ select public.orders_feed() $$, 'P0001', 'NOT_ALLOWED', 'blocked driver cannot use RPC');
reset role;

select * from finish();
rollback;
