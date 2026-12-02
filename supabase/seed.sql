-- =============================================================================
-- Reference data + demo accounts (local/dev). Production: run only the
-- "reference data" part, then `select app.bootstrap_admin('<phone>', '<name>')`.
-- =============================================================================

-- ---------------------------------------------------------------- settings
insert into public.settings (key, value) values
  ('deposit_default', '5000'),
  ('free_cancel_hours', '72'),
  ('hold_minutes', '30'),
  ('reserve_offer_hours', '3'),
  ('video_retention_months', '12'),
  ('dispatcher_phone', '"77000000002"'),
  ('prices_enabled', 'true'),
  ('waybill_photos_max', '4'),
  ('payment_details', '{
     "ru": "Kaspi Gold: +7 700 000 00 02 (ТОО «Демо Логистик»). В комментарии укажите номер заказа.",
     "kk": "Kaspi Gold: +7 700 000 00 02 («Демо Логистик» ЖШС). Түсініктемеде тапсырыс нөмірін көрсетіңіз.",
     "en": "Kaspi Gold: +7 700 000 00 02 (Demo Logistics LLP). Put the order number in the comment.",
     "fa": "Kaspi Gold: +7 700 000 00 02 (Demo Logistics LLP). شماره سفارش را در توضیحات بنویسید."
   }')
on conflict (key) do nothing;

-- ---------------------------------------------------------- document types
insert into public.document_types (code, name, applies_to, required, has_expiry, pages, sort) values
  ('id_card', '{"ru":"Удостоверение личности / паспорт","kk":"Жеке куәлік / төлқұжат","en":"ID card / passport","fa":"کارت شناسایی / گذرنامه"}', 'driver', true, true, 2, 10),
  ('driving_license', '{"ru":"Водительское удостоверение (C/CE)","kk":"Жүргізуші куәлігі (C/CE)","en":"Driving licence (C/CE)","fa":"گواهینامه رانندگی (C/CE)"}', 'driver', true, true, 2, 20),
  ('tractor_registration', '{"ru":"Техпаспорт тягача","kk":"Тартқыштың техпаспорты","en":"Tractor unit registration","fa":"سند خودروی کشنده"}', 'truck', true, false, 2, 30),
  ('trailer_registration', '{"ru":"Техпаспорт прицепа-автовоза","kk":"Автовоз тіркемесінің техпаспорты","en":"Car-carrier trailer registration","fa":"سند تریلر خودروبر"}', 'truck', true, false, 2, 40),
  ('owner_documents', '{"ru":"Документ владельца ТС / доверенность","kk":"Көлік иесінің құжаты / сенімхат","en":"Vehicle owner document / power of attorney","fa":"مدرک مالک خودرو / وکالت‌نامه"}', 'truck', true, false, 2, 50),
  ('international_permit', '{"ru":"Допуск к международным перевозкам / страховка","kk":"Халықаралық тасымалға рұқсат / сақтандыру","en":"International transport permit / insurance","fa":"مجوز حمل بین‌المللی / بیمه"}', 'truck', true, true, 1, 60)
on conflict (code) do nothing;

-- documents by truck body (docs/MULTICARGO_DESIGN.md): the car-carrier trailer vs. any other semi-trailer; ADR
insert into public.document_types (code, name, applies_to, required, has_expiry, pages, sort, for_dangerous) values
  ('semitrailer_registration', '{"ru":"Техпаспорт полуприцепа","kk":"Жартылай тіркеменің техпаспорты","en":"Semi-trailer registration","fa":"سند نیمه‌تریلر"}', 'truck', true, false, 2, 41, false),
  ('adr_certificate', '{"ru":"Свидетельство ДОПОГ (ADR)","kk":"ДОПОГ (ADR) куәлігі","en":"ADR certificate (dangerous goods)","fa":"گواهی ADR (کالای خطرناک)"}', 'driver', false, true, 1, 70, true)
on conflict (code) do nothing;
update public.document_types set body_type_ids = array[(select id from public.body_types where code = 'car_carrier')]
 where code = 'trailer_registration' and body_type_ids = '{}';
update public.document_types
   set body_type_ids = (select array_agg(id order by sort) from public.body_types where code <> 'car_carrier')
 where code = 'semitrailer_registration' and body_type_ids = '{}';

-- ---------------------------------------------------------------- locations
insert into public.locations (name, country_code, lat, lon) values
  ('{"ru":"Хоргос","kk":"Қорғас","en":"Khorgos","fa":"خورگوس"}', 'KZ', 44.2147, 80.4064),
  ('{"ru":"Алматы","kk":"Алматы","en":"Almaty","fa":"آلماتی"}', 'KZ', 43.2389, 76.8897),
  ('{"ru":"Тегеран","kk":"Тегеран","en":"Tehran","fa":"تهران"}', 'IR', 35.6892, 51.3890),
  ('{"ru":"Мешхед","kk":"Мешхед","en":"Mashhad","fa":"مشهد"}', 'IR', 36.2605, 59.6168),
  ('{"ru":"Бендер-Аббас","kk":"Бендер-Аббас","en":"Bandar Abbas","fa":"بندرعباس"}', 'IR', 27.1832, 56.2666),
  ('{"ru":"Ташкент","kk":"Ташкент","en":"Tashkent","fa":"تاشکند"}', 'UZ', 41.2995, 69.2401),
  ('{"ru":"Бишкек","kk":"Бішкек","en":"Bishkek","fa":"بیشکک"}', 'KG', 42.8746, 74.5698),
  ('{"ru":"Ашхабад","kk":"Ашхабад","en":"Ashgabat","fa":"عشق‌آباد"}', 'TM', 37.9601, 58.3261),
  ('{"ru":"Москва","kk":"Мәскеу","en":"Moscow","fa":"مسکو"}', 'RU', 55.7558, 37.6173);

-- =============================================================================
-- DEMO accounts (local/dev only)
--   clients & staff: email + password Demo12345
--     admin@avtovoz.demo       admin
--     dispatcher@avtovoz.demo  dispatcher
--     client@avtovoz.demo      client (ТОО «Демо Импорт»)
--   drivers: phone + SMS code 123456 (+7 700 000 00 11..13), they sign up in the app themselves
-- =============================================================================
create or replace function pg_temp.demo_user(p_email text) returns void
language plpgsql as $$
declare v_id uuid := gen_random_uuid();
begin
  insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
                          raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
                          confirmation_token, recovery_token, email_change_token_new, email_change)
  values ('00000000-0000-0000-0000-000000000000', v_id, 'authenticated', 'authenticated', p_email,
          extensions.crypt('Demo12345', extensions.gen_salt('bf')), now(),
          '{"provider":"email","providers":["email"]}', '{"lang":"ru"}', now(), now(), '', '', '', '');
  insert into auth.identities (id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at)
  values (gen_random_uuid(), v_id, v_id::text, jsonb_build_object('sub', v_id::text, 'email', p_email), 'email',
          now(), now(), now());
end $$;

do $$
declare v_client uuid;
begin
  perform app.bootstrap_admin('admin@avtovoz.demo', 'Администратор (демо)');
  insert into public.invitations (email, role, full_name) values ('dispatcher@avtovoz.demo', 'dispatcher', 'Диспетчер (демо)');
  insert into public.clients (company_name, contact_name, phone, email, language)
  values ('ТОО «Демо Импорт»', 'Клиент (демо)', '77000000003', 'client@avtovoz.demo', 'ru') returning id into v_client;
  insert into public.invitations (email, role, full_name, client_id)
  values ('client@avtovoz.demo', 'client', 'Клиент (демо)', v_client);
  perform pg_temp.demo_user('admin@avtovoz.demo');
  perform pg_temp.demo_user('dispatcher@avtovoz.demo');
  perform pg_temp.demo_user('client@avtovoz.demo');
end $$;
