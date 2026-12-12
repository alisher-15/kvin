-- Any cargo (docs/MULTICARGO_DESIGN.md): acceptance criteria 2..8, BR-37..BR-44.
begin;
select * from no_plan();
-- Legacy order mode (queue by receipt time, reserve, 72 h rule): still supported via settings.order_mode.
-- First-come mode (the default since 20261211000100) is tested in 08_first_come.
select tests.set_setting('order_mode', '"queue"');

create temp table fx (k text primary key, v uuid) on commit drop;
grant all on fx to authenticated;
create or replace function pg_temp.fx(p text) returns uuid language sql as $$ select v from fx where k = p $$;

insert into fx values
  ('staff',   tests.staff('mc_staff')),
  ('admin',   tests.staff('mc_admin', 'admin')),
  ('client',  tests.client('mc_client', 'Cement Buyer')),
  ('client2', tests.client('mc_client2', 'Other Client')),
  ('t1', tests.verified_body_driver('77600000011', 'tent', 22, 82, 33)),
  ('t2', tests.verified_body_driver('77600000012', 'tent', 22, 82, 33)),
  ('t3', tests.verified_body_driver('77600000013', 'tent', 20, 82, 33)),
  ('t4', tests.verified_body_driver('77600000014', 'tent', 25, 90, 34)),
  ('t5', tests.verified_body_driver('77600000015', 'tent', 22, 82, 33)),
  ('t6', tests.verified_body_driver('77600000016', 'tent', 20, 82, 33)),
  ('rf', tests.verified_body_driver('77600000021', 'reefer', 20, 80, 33)),
  ('cc', tests.verified_driver('77600000031', 8));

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
  return tests.trip_of(v_b);
end $$;

create or replace function pg_temp.plan(p_trip uuid) returns numeric language sql as $$
  select planned_qty from public.trips where id = p_trip
$$;

-- ---------------------------------------------------------------- BR-37, BR-38: dictionary and truck profile
select is((select count(*)::int from body_types where code in ('car_carrier', 'tent', 'reefer', 'isotherm', 'container', 'flatbed')),
          6, 'BR-37: six body types in the dictionary');
select is((select verification_status::text from driver_profiles where driver_id = pg_temp.fx('t1')), 'verified',
          'tent driver verified with the documents of his body type');
select ok(not exists (select 1 from driver_documents d join document_types dt on dt.id = d.type_id
                      where d.driver_id = pg_temp.fx('t1') and dt.code = 'trailer_registration'),
          'tent driver does not need the car-carrier trailer registration');
select ok(not exists (select 1 from driver_documents d join document_types dt on dt.id = d.type_id
                      where d.driver_id = pg_temp.fx('cc') and dt.code = 'semitrailer_registration'),
          'car carrier does not need the semi-trailer registration');
-- a tent driver who has not uploaded the semi-trailer registration is incomplete
update driver_documents set status = 'pending' where driver_id = pg_temp.fx('t6')
   and type_id = (select id from document_types where code = 'semitrailer_registration');
select is(app.refresh_driver_verification(pg_temp.fx('t6'))::text, 'pending', 'body-specific document is required');
update driver_documents set status = 'approved' where driver_id = pg_temp.fx('t6');
select is(app.refresh_driver_verification(pg_temp.fx('t6'))::text, 'verified', 'and verified again once approved');

select tests.as_user(pg_temp.fx('t1'));
select throws_ok($$ select public.driver_save_truck('T77600000011', 'P77600000011', null, null,
                    (select id from body_types where code = 'tent'), null, 82, 33) $$,
                 'P0001', 'VALIDATION', 'BR-38: a tent truck needs its payload');
select lives_ok($$ select public.driver_save_truck('T77600000011', 'P77600000011', 'MAN', null,
                   (select id from body_types where code = 'tent'), 22, 82, 33) $$, 'tent truck saved with t / m3 / pallets');
select throws_ok($$ select public.driver_save_truck('T77600000011', 'P77600000011', null, null,
                    (select id from body_types where code = 'container'), 25) $$,
                 'P0001', 'VALIDATION', 'container truck needs 20 / 40 ft');
reset role;

-- ---------------------------------------------------------------- criterion 2: 100 t, 22+22+20+25+22 => 22/22/20/25/11
insert into fx values ('cem', tests.general_order(pg_temp.fx('client'), 100, 't', 'Цемент М500', '{tent}'));
select tests.as_user(pg_temp.fx('staff'));
select lives_ok($$ select public.staff_publish_order(pg_temp.fx('cem')) $$, 'general order published');
reset role;
select is(app.order_quantity(pg_temp.fx('cem')), 100::numeric, 'order quantity = 100 t');
select ok(tests.notified(pg_temp.fx('t1'), 'order_published') = 1 and tests.notified(pg_temp.fx('cc'), 'order_published') = 0,
          'only drivers whose truck fits are told about the new order');

insert into fx values ('c1', pg_temp.confirm(pg_temp.fx('cem'), pg_temp.fx('t1')));
insert into fx values ('c2', pg_temp.confirm(pg_temp.fx('cem'), pg_temp.fx('t2')));
insert into fx values ('c3', pg_temp.confirm(pg_temp.fx('cem'), pg_temp.fx('t3')));
insert into fx values ('c4', pg_temp.confirm(pg_temp.fx('cem'), pg_temp.fx('t4')));
select is(app.order_free_capacity(pg_temp.fx('cem')), 11::numeric, '22+22+20+25 = 89 t, 11 t free');
select is(tests.order_status(pg_temp.fx('cem')), 'published', 'not staffed yet');
insert into fx values ('c5', pg_temp.confirm(pg_temp.fx('cem'), pg_temp.fx('t5')));
select is((select capacity from bookings where id = (select booking_id from trips where id = pg_temp.fx('c4'))), 25::numeric,
          'BR-41: booking capacity = truck payload in tonnes');
select is(tests.order_status(pg_temp.fx('cem')), 'staffed', 'BR-13: staffed once capacity (111 t) >= 100 t');
select is(app.order_free_capacity(pg_temp.fx('cem')), 0::numeric, 'no free capacity');
select is(array[pg_temp.plan(pg_temp.fx('c1')), pg_temp.plan(pg_temp.fx('c2')), pg_temp.plan(pg_temp.fx('c3')),
                pg_temp.plan(pg_temp.fx('c4')), pg_temp.plan(pg_temp.fx('c5'))],
          array[22, 22, 20, 25, 11]::numeric[], 'BR-23: plans 22/22/20/25/11 in queue order');

select tests.as_user(pg_temp.fx('t6'));
select throws_ok($$ select public.driver_book(pg_temp.fx('cem')) $$, 'P0001', 'NO_CAPACITY', 'sixth tent: no capacity');
select lives_ok($$ select public.driver_join_reserve(pg_temp.fx('cem')) $$, 'sixth tent joins the reserve');
reset role;

-- BR-24 (rev.): the dispatcher edits the plan
select tests.as_user(pg_temp.fx('staff'));
select throws_ok($$ select public.staff_set_trip_plan(pg_temp.fx('c5'), 30) $$, 'P0001', 'CAPACITY_EXCEEDED', 'plan <= truck capacity');
select lives_ok($$ select public.staff_set_trip_plan(pg_temp.fx('c1'), 12) $$, 'plan of truck 1 set to 12 t');
reset role;
select is(pg_temp.plan(pg_temp.fx('c1')), 12::numeric, 'manual plan kept');
select is(pg_temp.plan(pg_temp.fx('c5')), 11::numeric, 'other plans are not taken away in manual mode');
select ok((select manual_distribution from orders where id = pg_temp.fx('cem')), 'order switched to manual distribution');
select tests.as_user(pg_temp.fx('staff'));
select lives_ok($$ select public.staff_reset_distribution(pg_temp.fx('cem')) $$, 'back to auto distribution');
reset role;
select is(array[pg_temp.plan(pg_temp.fx('c1')), pg_temp.plan(pg_temp.fx('c5'))], array[22, 11]::numeric[], 'auto plans restored');

-- ---------------------------------------------------------------- criterion 3: reefer vs tent order; temperature
select tests.as_user(pg_temp.fx('rf'));
select ok(not exists (select 1 from public.orders_feed() where id = pg_temp.fx('cem')), 'reefer does not see the tent-only order');
select throws_ok($$ select public.driver_book(pg_temp.fx('cem')) $$, 'P0001', 'BODY_NOT_ALLOWED', 'reefer cannot book a tent order');
reset role;

insert into fx values ('cold', tests.general_order(pg_temp.fx('client'), 66, 'pallet', 'Молочная продукция', '{}', false, 2, 6));
select tests.as_user(pg_temp.fx('staff'));
select public.staff_publish_order(pg_temp.fx('cold'));
select tests.as_user(pg_temp.fx('rf'));
select ok(exists (select 1 from public.orders_feed() where id = pg_temp.fx('cold') and my_capacity = 33),
          'reefer sees the +2..+6 °C order: "your truck takes 33 pallets"');
select tests.as_user(pg_temp.fx('t6'));
select ok(not exists (select 1 from public.orders_feed() where id = pg_temp.fx('cold')), 'tent does not see a temperature order');
reset role;

-- ---------------------------------------------------------------- criterion 4: dangerous needs ADR
insert into fx values ('adr', tests.general_order(pg_temp.fx('client'), 20, 't', 'Краска (класс 3)', '{reefer}', true));
select tests.as_user(pg_temp.fx('staff'));
select public.staff_publish_order(pg_temp.fx('adr'));
select tests.as_user(pg_temp.fx('rf'));
select ok(not exists (select 1 from public.orders_feed() where id = pg_temp.fx('adr')), 'dangerous order hidden without ADR');
select throws_ok($$ select public.driver_book(pg_temp.fx('adr')) $$, 'P0001', 'ADR_REQUIRED', 'dangerous without ADR => ADR_REQUIRED');
reset role;
select tests.give_adr(pg_temp.fx('rf'));
select tests.as_user(pg_temp.fx('rf'));
select ok(exists (select 1 from public.orders_feed() where id = pg_temp.fx('adr') and dangerous), 'with ADR the order is visible');
reset role;

-- ---------------------------------------------------------------- criterion 5: car carrier
select tests.as_user(pg_temp.fx('cc'));
select ok(not exists (select 1 from public.orders_feed() where unit = 't'), 'car carrier without payload sees no orders in tonnes');
select throws_ok($$ select public.driver_book(pg_temp.fx('cem')) $$, 'P0001', 'BODY_NOT_ALLOWED', 'car carrier cannot book tonnes');
reset role;
insert into fx values ('tr', tests.general_order(pg_temp.fx('client'), 3, 'truck', 'Спецтехника', '{car_carrier,flatbed}'));
select tests.as_user(pg_temp.fx('staff'));
select public.staff_publish_order(pg_temp.fx('tr'));
select tests.as_user(pg_temp.fx('cc'));
select ok(exists (select 1 from public.orders_feed() where id = pg_temp.fx('tr') and my_capacity = 1),
          'order in trucks with an allowed car carrier is visible (capacity 1 truck)');
reset role;
insert into fx values ('ctr', pg_temp.confirm(pg_temp.fx('tr'), pg_temp.fx('cc')));
select is(pg_temp.plan(pg_temp.fx('ctr')), 1::numeric, 'one truck of three planned');

select tests.as_user(pg_temp.fx('staff'));
select throws_ok($$ insert into cars (order_id, vin) values (pg_temp.fx('cem'), 'LVVDB11B0RD999999') $$,
                 'P0001', 'NOT_CARS_ORDER', 'general order has no VIN list');
reset role;

-- ---------------------------------------------------------------- criterion 6: loaded / unloaded need video AND waybill photo
select tests.as_user(pg_temp.fx('t1'));
select lives_ok($$ select public.driver_set_trip_status(pg_temp.fx('c1'), 'to_loading') $$, 'to_loading');
select lives_ok($$ select public.driver_set_trip_status(pg_temp.fx('c1'), 'at_loading') $$, 'at_loading');
select tests.put_media(pg_temp.fx('c1')::text || '/loading/v.mp4');
select lives_ok($$ select public.driver_add_media(pg_temp.fx('c1'), 'loading_video', pg_temp.fx('c1')::text || '/loading/v.mp4', now(), null, null, 15) $$,
                'loading video');
select throws_ok($$ select public.driver_set_trip_status(pg_temp.fx('c1'), 'in_transit') $$, 'P0001', 'WAYBILL_REQUIRED',
                 'video without a waybill photo is rejected');
reset role;

-- storage: the driver uploads the photo into his trip folder (same RLS as the video)
select tests.as_user(pg_temp.fx('t1'));
select lives_ok($$ insert into storage.objects (bucket_id, name, owner) values ('trip-media', pg_temp.fx('c1')::text || '/loading/waybill_1.jpg', auth.uid()) $$,
                'driver uploads a waybill photo to trip-media');
select throws_ok($$ insert into storage.objects (bucket_id, name, owner) values ('trip-media', pg_temp.fx('c2')::text || '/loading/waybill_1.jpg', auth.uid()) $$,
                 '42501', null, 'not into someone else''s trip');
-- offline queue: the same file is registered twice (retry) => one row
select tests.put_media(pg_temp.fx('c1')::text || '/loading/waybill_1.jpg');
select lives_ok($$ select public.driver_add_media(pg_temp.fx('c1'), 'loading_waybill', pg_temp.fx('c1')::text || '/loading/waybill_1.jpg', now() - interval '20 minutes') $$,
                'waybill photo registered (taken 20 min ago offline)');
select tests.put_media(pg_temp.fx('c1')::text || '/loading/waybill_1.jpg');
select lives_ok($$ select public.driver_add_media(pg_temp.fx('c1'), 'loading_waybill', pg_temp.fx('c1')::text || '/loading/waybill_1.jpg', now()) $$,
                'offline retry of the same photo is harmless');
reset role;
select is((select count(*)::int from trip_media where trip_id = pg_temp.fx('c1') and kind = 'loading_waybill'), 1, 'one waybill photo stored');
select tests.as_user(pg_temp.fx('t1'));
select tests.put_media(pg_temp.fx('c1')::text || '/loading/waybill_' || g || '.jpg') from generate_series(2, 5) g;
select public.driver_add_media(pg_temp.fx('c1'), 'loading_waybill', pg_temp.fx('c1')::text || '/loading/waybill_' || g || '.jpg', now())
  from generate_series(2, 4) g;
select throws_ok($$ select public.driver_add_media(pg_temp.fx('c1'), 'loading_waybill', pg_temp.fx('c1')::text || '/loading/waybill_5.jpg', now()) $$,
                 'P0001', 'TOO_MANY_PHOTOS', 'at most 4 waybill photos');
select throws_ok($$ select public.driver_set_trip_status(pg_temp.fx('c1'), 'in_transit', null, null, null, -1) $$,
                 'P0001', 'VALIDATION', 'fact quantity must be positive');
select lives_ok($$ select public.driver_set_trip_status(pg_temp.fx('c1'), 'in_transit', null, 43.2, 76.9, 21.5, 'KZ 004512') $$,
                'loaded with video + waybill, fact 21.5 t, seal');
reset role;
select is((select array[loaded_qty::text, seal_no] from trips where id = pg_temp.fx('c1')), array['21.50', 'KZ 004512'],
          'BR-42: fact quantity and seal number stored');
select is(pg_temp.plan(pg_temp.fx('c5')), 11.5::numeric, 'fact 21.5 instead of 22 => the last truck is re-planned to 11.5 t');

-- photo without video is rejected as well
select tests.as_user(pg_temp.fx('t2'));
select public.driver_set_trip_status(pg_temp.fx('c2'), 'to_loading');
select public.driver_set_trip_status(pg_temp.fx('c2'), 'at_loading');
select tests.put_media(pg_temp.fx('c2')::text || '/loading/w.jpg');
select lives_ok($$ select public.driver_add_media(pg_temp.fx('c2'), 'loading_waybill', pg_temp.fx('c2')::text || '/loading/w.jpg', now()) $$, 'photo only');
select throws_ok($$ select public.driver_set_trip_status(pg_temp.fx('c2'), 'in_transit') $$, 'P0001', 'VIDEO_REQUIRED',
                 'waybill photo without video is rejected');
reset role;

-- trips formed before the change keep the old rule
update trips set waybill_required = false where id = pg_temp.fx('c3');
select tests.as_user(pg_temp.fx('t3'));
select public.driver_set_trip_status(pg_temp.fx('c3'), 'to_loading');
select public.driver_set_trip_status(pg_temp.fx('c3'), 'at_loading');
select tests.put_media(pg_temp.fx('c3')::text || '/loading/v.mp4');
select public.driver_add_media(pg_temp.fx('c3'), 'loading_video', pg_temp.fx('c3')::text || '/loading/v.mp4', now());
select lives_ok($$ select public.driver_set_trip_status(pg_temp.fx('c3'), 'in_transit') $$, 'old trip: video is enough');
reset role;

-- unloading
select tests.as_user(pg_temp.fx('t1'));
select public.driver_set_trip_status(pg_temp.fx('c1'), 'arrived');
select tests.put_media(pg_temp.fx('c1')::text || '/unloading/v.mp4');
select public.driver_add_media(pg_temp.fx('c1'), 'unloading_video', pg_temp.fx('c1')::text || '/unloading/v.mp4', now());
select throws_ok($$ select public.driver_set_trip_status(pg_temp.fx('c1'), 'unloaded') $$, 'P0001', 'WAYBILL_REQUIRED',
                 'unloaded needs the waybill photo too');
select tests.put_media(pg_temp.fx('c1')::text || '/unloading/cmr.jpg');
select public.driver_add_media(pg_temp.fx('c1'), 'unloading_waybill', pg_temp.fx('c1')::text || '/unloading/cmr.jpg', now());
select lives_ok($$ select public.driver_set_trip_status(pg_temp.fx('c1'), 'unloaded') $$, 'unloaded with video + CMR photo');
reset role;

-- ---------------------------------------------------------------- criterion 8: client progress and photos
select tests.as_user(tests.client_user(pg_temp.fx('client')));
select is((select array[trips_moving, trips_count] from v_orders where id = pg_temp.fx('cem')), array[2, 5],
          'client: 2 of 5 trucks on the way');
select is((select array[qty_moving, quantity] from v_orders where id = pg_temp.fx('cem')), array[41.5, 100]::numeric[],
          'client: 41.5 of 100 t on the way (fact 21.5 + plan 20)');
select is((select count(*)::int from trip_media where trip_id = pg_temp.fx('c1') and kind::text like '%waybill'), 5,
          'client sees the waybill photos of his trip');
select is((select count(*)::int from storage.objects where bucket_id = 'trip-media'
           and name = pg_temp.fx('c1')::text || '/loading/waybill_1.jpg'), 1, 'client can download the photo');
select is((select cargo_name from v_trips where id = pg_temp.fx('c1')), 'Цемент М500', 'client trip shows the cargo');
select tests.as_user(tests.client_user(pg_temp.fx('client2')));
select is((select count(*)::int from trip_media where trip_id = pg_temp.fx('c1')), 0, 'another client sees no photos');
select is((select count(*)::int from storage.objects where bucket_id = 'trip-media'
           and name like pg_temp.fx('c1')::text || '%'), 0, 'another client cannot download them');
reset role;

-- rate with sums on: 10 000 per t x fact 21.5
select is(app.trip_rate(pg_temp.fx('c1')), 215000::numeric, 'rate = rate per unit x fact quantity');

-- ---------------------------------------------------------------- criterion 7: sums off
select tests.as_user(pg_temp.fx('admin'));
select lives_ok($$ update settings set value = 'false' where key = 'prices_enabled' $$, 'admin switches sums off');
select tests.as_user(pg_temp.fx('staff'));
select throws_ok($$ select public.staff_set_trip_rate(pg_temp.fx('c2'), 1000) $$, 'P0001', 'PRICES_DISABLED', 'rate override rejected');
select throws_ok($$ insert into orders (client_id, origin_id, destination_id, loading_at, rate_per_unit, cargo_kind, unit, quantity, cargo_name)
                    values (pg_temp.fx('client'), (select id from locations limit 1), (select id from locations offset 1 limit 1),
                            now() + interval '3 days', 5000, 'general', 't', 10, 'X') $$,
                 'P0001', 'PRICES_DISABLED', 'order with a rate rejected');
select lives_ok($$ insert into orders (client_id, origin_id, destination_id, loading_at, cargo_kind, unit, quantity, cargo_name)
                   values (pg_temp.fx('client'), (select id from locations limit 1), (select id from locations offset 1 limit 1),
                           now() + interval '3 days', 'general', 't', 10, 'X') $$, 'order without a rate is fine');
reset role;

select tests.as_user(pg_temp.fx('t1'));
select ok((select rate_per_unit is null and rate_per_car is null and deposit_amount = 5000 from v_orders where id = pg_temp.fx('cem')),
          'driver: no rate in v_orders, deposit still visible');
select ok((select rate is null from v_trips where id = pg_temp.fx('c1')), 'driver: no rate in v_trips');
select ok((select rate is null and deposit_amount = 5000 from public.driver_my_bookings() where trip_id = pg_temp.fx('c1')),
          'driver: no rate in my bookings, deposit visible');
select tests.as_user(pg_temp.fx('rf'));
select ok((select bool_and(rate_per_unit is null and rate_per_car is null and deposit_amount is not null) from public.orders_feed()),
          'feed: no rates, deposit visible');
select tests.as_user(tests.client_user(pg_temp.fx('client')));
select ok((select bool_and(rate_per_unit is null and deposit_amount is null) from v_orders), 'client: never rates nor deposit');
select ok((select bool_and(rate is null) from v_trips), 'client: no trip rate');
reset role;

select tests.as_user(tests.client_user(pg_temp.fx('client')));
select lives_ok($$ select public.client_decide_trip(pg_temp.fx('c1'), true) $$, 'client accepts the trip');
reset role;
select ok((select rate_amount is null and total = 5000 from payouts where trip_id = pg_temp.fx('c1')),
          'payout without an amount: only the deposit is returned');
select tests.as_user(pg_temp.fx('staff'));
select ok((public.staff_trip_report(pg_temp.fx('c1')) ->> 'prices_enabled')::boolean = false
          and public.staff_trip_report(pg_temp.fx('c1')) -> 'trip' ->> 'rate' is null
          and public.staff_trip_report(pg_temp.fx('c1')) -> 'order' ->> 'rate_per_unit' is null, 'PDF data has no rate');
select lives_ok($$ select public.staff_mark_payout_settled((select id from payouts where trip_id = pg_temp.fx('c1'))) $$,
                'payout marked "settled"');
reset role;
select ok((select status = 'paid' and settled_at is not null and settled_by = pg_temp.fx('staff') from payouts where trip_id = pg_temp.fx('c1')),
          'settled mark stored');
select ok(tests.notified(pg_temp.fx('t1'), 'payout_settled') = 1, 'driver told "settled"');

select tests.set_setting('prices_enabled', 'true');
select tests.as_user(pg_temp.fx('t1'));
select ok((select rate_per_unit = 10000 from v_orders where id = pg_temp.fx('cem')), 'sums back on: driver sees the rate again');
reset role;

select * from finish();
rollback;
