-- backward_compatible: true
-- =============================================================================
-- Tracking and borders (docs/TRACKING_DESIGN.md, «База»; review items T-1…T-10, K-1…K-5, A-4, A-5)
--
--   * checkpoints       — border crossing points (КПП), seeded with approximate coordinates
--   * border_crossings  — arrived / left times at a checkpoint per trip (auto, driver or staff)
--   * cities            — ~160 towns along the corridors for «where now» (nearest city)
--   * tracking_links    — revocable links for the public tracking page (/t/:token)
--   * orders.checkpoint_ids — the order's route as a list of checkpoints (empty = picked automatically)
--   * trip_events       — + checkpoint_id, from_country, source
--   * auto-detection of borders inside ingest_locations (setting border_autodetect, default on)
--   * ETA (setting trip_eta_enabled, numeric, default 0 = off: outside the TZ, the customer decides)
--
-- Setting keys are shared with the review-fixes branch (trip_eta_enabled, alert_no_gps_hours): both insert
-- them with the same defaults and «on conflict do nothing», so the branches merge without a second switch.
-- Our ETA is app.trip_eta (border-aware); public.trip_eta (straight line) belongs to that branch.
--
-- Everything is additive: old app builds keep working (driver_log_border keeps its 5-argument
-- call, views only get new columns at the end).
-- =============================================================================

-- -----------------------------------------------------------------------------
-- Settings
-- -----------------------------------------------------------------------------
insert into public.settings (key, value) values
  ('border_autodetect', 'true'),          -- T-2 auto marks at checkpoints
  ('trip_eta_enabled', '0'),              -- T-5 ETA: numeric, 0 = off, 1 = on (admin switch writes 1/0)
  ('eta_avg_kmh', '45'),
  ('eta_road_factor', '1.25'),
  ('eta_border_default_hours', '6'),
  ('alert_no_gps_hours', '2')             -- K-5 «no connection» after N hours without GPS (client and staff)
on conflict (key) do nothing;

-- A switch stored as a number (1/0, like trip_eta_enabled) or as a boolean: never fails on either,
-- because v_trips reads it for every row.
create or replace function app.setting_flag(p_key text, p_default boolean) returns boolean
language sql stable security definer set search_path = '' as $$
  select coalesce((
    select case jsonb_typeof(s.value)
             when 'boolean' then (s.value #>> '{}')::boolean
             when 'number' then (s.value #>> '{}')::numeric <> 0
             when 'string' then lower(trim(s.value #>> '{}')) in ('1', 'true', 'on', 'yes')
           end
    from public.settings s where s.key = p_key), p_default)
$$;

-- -----------------------------------------------------------------------------
-- Tables
-- -----------------------------------------------------------------------------
create table public.checkpoints (
  id         uuid primary key default gen_random_uuid(),
  code       text not null unique check (code ~ '^[a-z0-9_]+$'),
  name       jsonb not null check (jsonb_typeof(name) = 'object' and length(trim(coalesce(name ->> 'ru', ''))) > 0),
  -- country_a: the side a truck coming from Kazakhstan usually enters from (default direction a -> b)
  country_a  char(2) not null check (country_a ~ '^[A-Z]{2}$'),
  country_b  char(2) not null check (country_b ~ '^[A-Z]{2}$'),
  lat        double precision not null check (lat between -90 and 90),
  lon        double precision not null check (lon between -180 and 180),
  radius_km  numeric(5, 2) not null default 5 check (radius_km between 0.5 and 30),
  active     boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint checkpoint_two_countries check (country_a <> country_b)
);
create trigger touch_updated_at before update on public.checkpoints
  for each row execute function app.touch_updated_at();
create trigger audit_row after insert or update or delete on public.checkpoints
  for each row execute function app.audit_row();

create table public.border_crossings (
  id            uuid primary key default gen_random_uuid(),
  trip_id       uuid not null references public.trips (id) on delete cascade,
  checkpoint_id uuid not null references public.checkpoints (id),
  arrived_at    timestamptz not null,
  left_at       timestamptz,                    -- null = the truck stands at the checkpoint
  from_country  char(2),
  to_country    char(2),
  source        text not null check (source in ('auto', 'driver', 'staff')),
  event_id      bigint references public.trip_events (id) on delete set null,
  created_at    timestamptz not null default now(),
  unique (trip_id, checkpoint_id, arrived_at),
  constraint crossing_times check (left_at is null or left_at >= arrived_at)
);
create index border_crossings_open_idx on public.border_crossings (trip_id) where left_at is null;
create index border_crossings_trip_idx on public.border_crossings (trip_id, arrived_at);
create index border_crossings_checkpoint_idx on public.border_crossings (checkpoint_id, left_at);

create table public.cities (
  id           uuid primary key default gen_random_uuid(),
  name         jsonb not null check (name ? 'ru'),
  country_code char(2) not null,
  lat          double precision not null check (lat between -90 and 90),
  lon          double precision not null check (lon between -180 and 180),
  population   int,
  created_at   timestamptz not null default now()
);
create index cities_lat_idx on public.cities (lat, lon);

create table public.tracking_links (
  token      text primary key check (length(token) >= 24),
  order_id   uuid not null references public.orders (id) on delete cascade,
  created_by uuid references public.profiles (id) on delete set null,
  created_at timestamptz not null default now(),
  revoked_at timestamptz
);
create index tracking_links_order_idx on public.tracking_links (order_id) where revoked_at is null;

-- the order's route: list of checkpoints; empty = picked automatically (app.order_route_checkpoints)
alter table public.orders add column checkpoint_ids uuid[] not null default '{}';
grant select (checkpoint_ids) on public.orders to authenticated;

-- M3: the trip's ETA as last computed ({from, to, km, border_hours}; null = off or not on the road). Written by
-- ingest_locations (with the position, one row update per batch), on status changes, border marks, route and
-- ETA settings changes; v_trips / trip_route / order_route only read it (app.eta_now), never recompute.
alter table public.trips add column eta_cache jsonb;
grant select (eta_cache) on public.trips to authenticated;

alter table public.trip_events
  add column checkpoint_id uuid references public.checkpoints (id) on delete set null,
  add column from_country  char(2),
  add column source        text check (source in ('auto', 'driver', 'staff'));

-- -----------------------------------------------------------------------------
-- RLS: read by policy, write only through the functions below
-- -----------------------------------------------------------------------------
create or replace function app.owns_order(p_order uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.orders o where o.id = p_order and o.client_id = app.current_client_id())
$$;
grant execute on function app.owns_order(uuid) to authenticated, service_role;

alter table public.checkpoints enable row level security;
alter table public.border_crossings enable row level security;
alter table public.cities enable row level security;
alter table public.tracking_links enable row level security;
revoke all on public.checkpoints, public.border_crossings, public.cities, public.tracking_links from anon;
revoke insert, update, delete, truncate
  on public.checkpoints, public.border_crossings, public.cities, public.tracking_links from authenticated;

create policy checkpoints_read on public.checkpoints for select to authenticated using (true);
create policy cities_read on public.cities for select to authenticated using (true);
create policy border_crossings_read on public.border_crossings for select to authenticated
  using (app.can_view_trip(trip_id));
create policy tracking_links_read on public.tracking_links for select to authenticated
  using (app.is_staff() or app.owns_order(order_id));

-- live «at the border» on the client's and dispatcher's map
do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
     and not exists (select 1 from pg_publication_tables
                     where pubname = 'supabase_realtime' and tablename = 'border_crossings') then
    alter publication supabase_realtime add table public.border_crossings;
  end if;
end $$;

-- -----------------------------------------------------------------------------
-- Reference data: checkpoints (APPROXIMATE coordinates: to be checked with the customer;
-- the admin corrects them in «Справочник КПП»)
-- -----------------------------------------------------------------------------
insert into public.checkpoints (code, name, country_a, country_b, lat, lon, radius_km) values
  ('kz_cn_nur_zholy',
   '{"ru":"Нур Жолы – Хоргос","kk":"Нұр Жолы – Қорғас","en":"Nur Zholy – Khorgos","fa":"نورژولی – خورگوس"}',
   'KZ', 'CN', 44.2085, 80.3420, 4),
  ('kz_kg_korday',
   '{"ru":"Кордай – Ак-Жол","kk":"Қордай – Ақ-Жол","en":"Korday – Ak-Zhol","fa":"کوردای – آق‌ژول"}',
   'KZ', 'KG', 43.0260, 74.7140, 4),
  ('kz_uz_zhibek_zholy',
   '{"ru":"Жибек Жолы – Гишт-Куприк","kk":"Жібек Жолы – Гишткөпір","en":"Zhibek Zholy – Gisht Kuprik","fa":"ژیبک ژولی – گیشت کوپریک"}',
   'KZ', 'UZ', 41.3890, 69.3420, 4),
  ('kz_uz_kaplanbek',
   '{"ru":"Капланбек","kk":"Қапланбек","en":"Kaplanbek","fa":"کاپلانبک"}',
   'KZ', 'UZ', 41.3360, 69.0480, 4),
  ('kz_uz_yallama',
   '{"ru":"Атамекен – Яллама","kk":"Атамекен – Яллама","en":"Atameken – Yallama","fa":"آتامکن – یالاما"}',
   'KZ', 'UZ', 41.0700, 68.7400, 4),
  ('uz_tm_alat_farap',
   '{"ru":"Алат – Фарап","kk":"Алат – Фарап","en":"Alat – Farap","fa":"آلات – فاراب"}',
   'UZ', 'TM', 39.3000, 63.7200, 5),
  ('uz_tm_shavat_dashoguz',
   '{"ru":"Шават – Дашогуз","kk":"Шават – Дашоғыз","en":"Shovot – Dashoguz","fa":"شاوات – داشوغوز"}',
   'UZ', 'TM', 41.7400, 60.1600, 5),
  ('tm_ir_sarakhs',
   '{"ru":"Серахс – Сарахс","kk":"Серахс – Сарахс","en":"Saragt – Sarakhs","fa":"سرخس"}',
   'TM', 'IR', 36.5350, 61.1850, 5),
  ('tm_ir_artyk_lotfabad',
   '{"ru":"Артык – Лотфабад","kk":"Артық – Лотфабад","en":"Artyk – Lotfabad","fa":"آرتیک – لطف‌آباد"}',
   'TM', 'IR', 37.5350, 59.3300, 5),
  ('tm_ir_bajgiran',
   '{"ru":"Гаудан – Баджгиран","kk":"Гаудан – Бажгиран","en":"Gaudan – Bajgiran","fa":"گودان – باجگیران"}',
   'TM', 'IR', 37.6450, 58.4050, 5)
on conflict (code) do nothing;

-- -----------------------------------------------------------------------------
-- Reference data: towns along the corridors (approximate centres; kk / fa where known,
-- otherwise the app falls back to ru / en)
-- -----------------------------------------------------------------------------
insert into public.cities (name, country_code, lat, lon, population)
select v.name::jsonb, v.cc, v.lat, v.lon, v.pop
from (values
  -- Kazakhstan
  ('{"ru":"Алматы","kk":"Алматы","en":"Almaty","fa":"آلماتی"}', 'KZ', 43.2389, 76.8897, 2200000),
  ('{"ru":"Хоргос","kk":"Қорғас","en":"Khorgos","fa":"خورگوس"}', 'KZ', 44.2147, 80.4064, 5000),
  ('{"ru":"Жаркент","kk":"Жаркент","en":"Zharkent"}', 'KZ', 44.1628, 80.0000, 45000),
  ('{"ru":"Чунджа","kk":"Шонжы","en":"Shonzhy"}', 'KZ', 43.5330, 79.4670, 25000),
  ('{"ru":"Шелек","kk":"Шелек","en":"Shelek"}', 'KZ', 43.5980, 78.2500, 35000),
  ('{"ru":"Конаев","kk":"Қонаев","en":"Konaev"}', 'KZ', 43.8660, 77.0690, 60000),
  ('{"ru":"Талдыкорган","kk":"Талдықорған","en":"Taldykorgan"}', 'KZ', 45.0170, 78.3730, 150000),
  ('{"ru":"Текели","kk":"Текелі","en":"Tekeli"}', 'KZ', 44.8300, 78.8200, 25000),
  ('{"ru":"Уштобе","kk":"Үштөбе","en":"Ushtobe"}', 'KZ', 45.2500, 77.9800, 23000),
  ('{"ru":"Сарыозек","kk":"Сарыөзек","en":"Saryozek"}', 'KZ', 44.3600, 77.9700, 12000),
  ('{"ru":"Ушарал","kk":"Үшарал","en":"Usharal"}', 'KZ', 46.1700, 80.9400, 17000),
  ('{"ru":"Достык","kk":"Достық","en":"Dostyk"}', 'KZ', 45.2500, 82.4800, 4000),
  ('{"ru":"Есик","kk":"Есік","en":"Yesik"}', 'KZ', 43.3560, 77.4520, 40000),
  ('{"ru":"Талгар","kk":"Талғар","en":"Talgar"}', 'KZ', 43.3030, 77.2400, 50000),
  ('{"ru":"Каскелен","kk":"Қаскелең","en":"Kaskelen"}', 'KZ', 43.2000, 76.6200, 70000),
  ('{"ru":"Узынагаш","kk":"Ұзынағаш","en":"Uzynagash"}', 'KZ', 43.2230, 76.3120, 30000),
  ('{"ru":"Кордай","kk":"Қордай","en":"Korday"}', 'KZ', 43.0430, 74.7100, 30000),
  ('{"ru":"Шу","kk":"Шу","en":"Shu"}', 'KZ', 43.5980, 73.7610, 37000),
  ('{"ru":"Мерке","kk":"Мерке","en":"Merke"}', 'KZ', 42.8700, 73.1800, 30000),
  ('{"ru":"Тараз","kk":"Тараз","en":"Taraz","fa":"طراز"}', 'KZ', 42.9000, 71.3670, 360000),
  ('{"ru":"Каратау","kk":"Қаратау","en":"Karatau"}', 'KZ', 43.1770, 70.4620, 28000),
  ('{"ru":"Шымкент","kk":"Шымкент","en":"Shymkent","fa":"شیمکنت"}', 'KZ', 42.3150, 69.5860, 1100000),
  ('{"ru":"Ленгер","kk":"Ленгір","en":"Lenger"}', 'KZ', 42.1820, 69.8850, 25000),
  ('{"ru":"Арыс","kk":"Арыс","en":"Arys"}', 'KZ', 42.4300, 68.8100, 45000),
  ('{"ru":"Туркестан","kk":"Түркістан","en":"Turkistan","fa":"ترکستان"}', 'KZ', 43.2970, 68.2700, 180000),
  ('{"ru":"Кентау","kk":"Кентау","en":"Kentau"}', 'KZ', 43.5170, 68.5050, 70000),
  ('{"ru":"Сарыагаш","kk":"Сарыағаш","en":"Saryagash"}', 'KZ', 41.4520, 69.1700, 40000),
  ('{"ru":"Шардара","kk":"Шардара","en":"Shardara"}', 'KZ', 41.2500, 67.9700, 30000),
  ('{"ru":"Жетысай","kk":"Жетісай","en":"Zhetysay"}', 'KZ', 40.7760, 68.3270, 30000),
  ('{"ru":"Атакент","kk":"Атакент","en":"Atakent"}', 'KZ', 40.8600, 68.5000, 15000),
  ('{"ru":"Кызылорда","kk":"Қызылорда","en":"Kyzylorda"}', 'KZ', 44.8530, 65.5090, 300000),
  ('{"ru":"Байконыр","kk":"Байқоңыр","en":"Baikonur"}', 'KZ', 45.6200, 63.3200, 70000),
  ('{"ru":"Аральск","kk":"Арал","en":"Aral"}', 'KZ', 46.8000, 61.6700, 30000),
  ('{"ru":"Балхаш","kk":"Балқаш","en":"Balkhash"}', 'KZ', 46.8500, 74.9800, 70000),
  ('{"ru":"Аягоз","kk":"Аягөз","en":"Ayagoz"}', 'KZ', 47.9700, 80.4400, 40000),
  ('{"ru":"Караганда","kk":"Қарағанды","en":"Karaganda"}', 'KZ', 49.8000, 73.1000, 500000),
  ('{"ru":"Астана","kk":"Астана","en":"Astana","fa":"آستانه"}', 'KZ', 51.1300, 71.4300, 1300000),
  ('{"ru":"Бейнеу","kk":"Бейнеу","en":"Beyneu"}', 'KZ', 45.3200, 55.2000, 35000),
  ('{"ru":"Жанаозен","kk":"Жаңаөзен","en":"Zhanaozen"}', 'KZ', 43.3400, 52.8600, 150000),
  ('{"ru":"Актау","kk":"Ақтау","en":"Aktau","fa":"آکتائو"}', 'KZ', 43.6500, 51.1700, 260000),
  ('{"ru":"Атырау","kk":"Атырау","en":"Atyrau"}', 'KZ', 47.1000, 51.9000, 300000),
  ('{"ru":"Актобе","kk":"Ақтөбе","en":"Aktobe"}', 'KZ', 50.2800, 57.1700, 500000),
  -- Uzbekistan
  ('{"ru":"Ташкент","kk":"Ташкент","en":"Tashkent","fa":"تاشکند"}', 'UZ', 41.2995, 69.2401, 2900000),
  ('{"ru":"Чирчик","kk":"Шыршық","en":"Chirchiq"}', 'UZ', 41.4690, 69.5820, 160000),
  ('{"ru":"Янгиюль","kk":"Янгиюль","en":"Yangiyul"}', 'UZ', 41.1120, 69.0470, 70000),
  ('{"ru":"Чиназ","kk":"Чиназ","en":"Chinaz"}', 'UZ', 40.9370, 68.7650, 30000),
  ('{"ru":"Алмалык","kk":"Алмалық","en":"Olmaliq"}', 'UZ', 40.8440, 69.5980, 130000),
  ('{"ru":"Ангрен","kk":"Ангрен","en":"Angren"}', 'UZ', 41.0170, 70.1440, 180000),
  ('{"ru":"Бекабад","kk":"Бекабад","en":"Bekabad"}', 'UZ', 40.2210, 69.2700, 90000),
  ('{"ru":"Гулистан","kk":"Гүлстан","en":"Guliston"}', 'UZ', 40.4890, 68.7840, 80000),
  ('{"ru":"Джизак","kk":"Жизақ","en":"Jizzakh"}', 'UZ', 40.1160, 67.8420, 180000),
  ('{"ru":"Самарканд","kk":"Самарқанд","en":"Samarkand","fa":"سمرقند"}', 'UZ', 39.6540, 66.9760, 550000),
  ('{"ru":"Каттакурган","kk":"Каттакурган","en":"Kattakurgan"}', 'UZ', 39.8990, 66.2570, 80000),
  ('{"ru":"Навои","kk":"Науаи","en":"Navoiy"}', 'UZ', 40.1030, 65.3740, 140000),
  ('{"ru":"Бухара","kk":"Бұхара","en":"Bukhara","fa":"بخارا"}', 'UZ', 39.7680, 64.4210, 280000),
  ('{"ru":"Каган","kk":"Каган","en":"Kagan"}', 'UZ', 39.7220, 64.5520, 60000),
  ('{"ru":"Алат","kk":"Алат","en":"Olot","fa":"آلات"}', 'UZ', 39.4200, 63.8000, 15000),
  ('{"ru":"Газли","kk":"Газли","en":"Gazli"}', 'UZ', 40.1300, 63.4500, 13000),
  ('{"ru":"Зарафшан","kk":"Зарафшан","en":"Zarafshan"}', 'UZ', 41.5700, 64.2000, 75000),
  ('{"ru":"Карши","kk":"Қарши","en":"Qarshi"}', 'UZ', 38.8610, 65.7900, 280000),
  ('{"ru":"Шахрисабз","kk":"Шахрисабз","en":"Shahrisabz"}', 'UZ', 39.0570, 66.8340, 100000),
  ('{"ru":"Термез","kk":"Термез","en":"Termez","fa":"ترمذ"}', 'UZ', 37.2240, 67.2780, 180000),
  ('{"ru":"Денау","kk":"Денау","en":"Denov"}', 'UZ', 38.2720, 67.8980, 90000),
  ('{"ru":"Коканд","kk":"Қоқан","en":"Kokand"}', 'UZ', 40.5290, 70.9430, 250000),
  ('{"ru":"Маргилан","kk":"Марғұлан","en":"Margilan"}', 'UZ', 40.4700, 71.7200, 230000),
  ('{"ru":"Фергана","kk":"Ферғана","en":"Fergana"}', 'UZ', 40.3840, 71.7860, 300000),
  ('{"ru":"Наманган","kk":"Наманган","en":"Namangan"}', 'UZ', 40.9980, 71.6720, 650000),
  ('{"ru":"Андижан","kk":"Әндіжан","en":"Andijan"}', 'UZ', 40.7830, 72.3440, 450000),
  ('{"ru":"Ургенч","kk":"Үргеніш","en":"Urgench"}', 'UZ', 41.5500, 60.6310, 150000),
  ('{"ru":"Хива","kk":"Хиуа","en":"Khiva","fa":"خیوه"}', 'UZ', 41.3780, 60.3640, 95000),
  ('{"ru":"Нукус","kk":"Нөкіс","en":"Nukus"}', 'UZ', 42.4610, 59.6170, 330000),
  ('{"ru":"Шават","kk":"Шават","en":"Shovot"}', 'UZ', 41.6550, 60.3020, 20000),
  -- Kyrgyzstan
  ('{"ru":"Бишкек","kk":"Бішкек","en":"Bishkek","fa":"بیشکک"}', 'KG', 42.8746, 74.5698, 1100000),
  ('{"ru":"Кант","kk":"Кант","en":"Kant"}', 'KG', 42.8910, 74.8510, 25000),
  ('{"ru":"Токмок","kk":"Тоқмақ","en":"Tokmok"}', 'KG', 42.8420, 75.3000, 70000),
  ('{"ru":"Кара-Балта","kk":"Қарабалта","en":"Kara-Balta"}', 'KG', 42.8140, 73.8490, 50000),
  ('{"ru":"Балыкчы","kk":"Балықшы","en":"Balykchy"}', 'KG', 42.4600, 76.1870, 45000),
  ('{"ru":"Чолпон-Ата","kk":"Шолпан-Ата","en":"Cholpon-Ata"}', 'KG', 42.6490, 77.0810, 15000),
  ('{"ru":"Каракол","kk":"Қарақол","en":"Karakol"}', 'KG', 42.4910, 78.3930, 80000),
  ('{"ru":"Нарын","kk":"Нарын","en":"Naryn"}', 'KG', 41.4280, 75.9910, 40000),
  ('{"ru":"Талас","kk":"Талас","en":"Talas"}', 'KG', 42.5220, 72.2430, 40000),
  ('{"ru":"Ош","kk":"Ош","en":"Osh"}', 'KG', 40.5130, 72.8160, 320000),
  ('{"ru":"Джалал-Абад","kk":"Жалалабад","en":"Jalal-Abad"}', 'KG', 40.9330, 73.0000, 120000),
  ('{"ru":"Кара-Суу","kk":"Қарасу","en":"Kara-Suu"}', 'KG', 40.7000, 72.8700, 25000),
  ('{"ru":"Узген","kk":"Өзген","en":"Uzgen"}', 'KG', 40.7700, 73.3000, 55000),
  ('{"ru":"Баткен","kk":"Баткен","en":"Batken"}', 'KG', 40.0600, 70.8200, 30000),
  -- Turkmenistan
  ('{"ru":"Ашхабад","kk":"Ашхабад","en":"Ashgabat","fa":"عشق‌آباد"}', 'TM', 37.9601, 58.3261, 1000000),
  ('{"ru":"Анау","kk":"Анау","en":"Anau"}', 'TM', 37.8800, 58.5200, 35000),
  ('{"ru":"Абадан","kk":"Абадан","en":"Abadan"}', 'TM', 38.0500, 58.2100, 40000),
  ('{"ru":"Гёкдепе","kk":"Гөктепе","en":"Gokdepe"}', 'TM', 38.1500, 57.9700, 25000),
  ('{"ru":"Бахарлы","kk":"Бахарлы","en":"Baharly"}', 'TM', 38.4300, 57.4300, 25000),
  ('{"ru":"Балканабат","kk":"Балқанабат","en":"Balkanabat"}', 'TM', 39.5110, 54.3670, 90000),
  ('{"ru":"Туркменбаши","kk":"Түрікменбашы","en":"Turkmenbashi"}', 'TM', 40.0220, 52.9550, 70000),
  ('{"ru":"Каахка","kk":"Каахка","en":"Kaka"}', 'TM', 37.3500, 59.6100, 20000),
  ('{"ru":"Душак","kk":"Душак","en":"Duşak"}', 'TM', 37.2200, 60.0300, 15000),
  ('{"ru":"Теджен","kk":"Тежен","en":"Tejen"}', 'TM', 37.3850, 60.5080, 75000),
  ('{"ru":"Серахс","kk":"Серахс","en":"Saragt","fa":"سرخس ترکمنستان"}', 'TM', 36.5300, 61.2100, 15000),
  ('{"ru":"Мары","kk":"Мары","en":"Mary","fa":"مرو"}', 'TM', 37.5940, 61.8310, 130000),
  ('{"ru":"Байрамали","kk":"Байрамали","en":"Bayramaly"}', 'TM', 37.6170, 62.1670, 90000),
  ('{"ru":"Мургап","kk":"Мұрғап","en":"Murgap"}', 'TM', 37.4990, 61.9700, 20000),
  ('{"ru":"Туркменабат","kk":"Түрікменабат","en":"Turkmenabat"}', 'TM', 39.0730, 63.5780, 250000),
  ('{"ru":"Фарап","kk":"Фарап","en":"Farap"}', 'TM', 39.1700, 63.6100, 15000),
  ('{"ru":"Сейди","kk":"Сейди","en":"Seydi"}', 'TM', 39.4000, 62.9100, 20000),
  ('{"ru":"Атамурат","kk":"Атамұрат","en":"Atamyrat"}', 'TM', 37.8300, 65.2100, 40000),
  ('{"ru":"Дашогуз","kk":"Дашоғыз","en":"Dashoguz"}', 'TM', 41.8360, 59.9660, 230000),
  ('{"ru":"Кёнеургенч","kk":"Көнеүргеніш","en":"Konye-Urgench"}', 'TM', 42.3300, 59.1500, 35000),
  -- Iran
  ('{"ru":"Мешхед","kk":"Мешхед","en":"Mashhad","fa":"مشهد"}', 'IR', 36.2605, 59.6168, 3300000),
  ('{"ru":"Сарахс","kk":"Сарахс","en":"Sarakhs","fa":"سرخس"}', 'IR', 36.5450, 61.1580, 45000),
  ('{"ru":"Лотфабад","kk":"Лотфабад","en":"Lotfabad","fa":"لطف‌آباد"}', 'IR', 37.5100, 59.3400, 5000),
  ('{"ru":"Даргяз","kk":"Даргяз","en":"Dargaz","fa":"درگز"}', 'IR', 37.4440, 59.1080, 40000),
  ('{"ru":"Баджгиран","kk":"Бажгиран","en":"Bajgiran","fa":"باجگیران"}', 'IR', 37.6000, 58.4200, 1000),
  ('{"ru":"Кучан","kk":"Кучан","en":"Quchan","fa":"قوچان"}', 'IR', 37.1060, 58.5090, 100000),
  ('{"ru":"Ширван","kk":"Ширван","en":"Shirvan","fa":"شیروان"}', 'IR', 37.4100, 57.9300, 90000),
  ('{"ru":"Боджнурд","kk":"Бұжнұрд","en":"Bojnurd","fa":"بجنورد"}', 'IR', 37.4750, 57.3330, 230000),
  ('{"ru":"Чинаран","kk":"Чинаран","en":"Chenaran","fa":"چناران"}', 'IR', 36.6450, 59.1210, 50000),
  ('{"ru":"Нишапур","kk":"Нишапур","en":"Nishapur","fa":"نیشابور"}', 'IR', 36.2140, 58.7960, 260000),
  ('{"ru":"Сабзевар","kk":"Сабзевар","en":"Sabzevar","fa":"سبزوار"}', 'IR', 36.2150, 57.6780, 240000),
  ('{"ru":"Фариман","kk":"Фариман","en":"Fariman","fa":"فریمان"}', 'IR', 35.7070, 59.8500, 40000),
  ('{"ru":"Торбете-Джам","kk":"Торбете-Джам","en":"Torbat-e Jam","fa":"تربت جام"}', 'IR', 35.2440, 60.6220, 100000),
  ('{"ru":"Тайебад","kk":"Тайебад","en":"Taybad","fa":"تایباد"}', 'IR', 34.7400, 60.7760, 60000),
  ('{"ru":"Торбете-Хейдарие","kk":"Торбете-Хейдарие","en":"Torbat-e Heydarieh","fa":"تربت حیدریه"}', 'IR', 35.2740, 59.2190, 140000),
  ('{"ru":"Кашмар","kk":"Кашмар","en":"Kashmar","fa":"کاشمر"}', 'IR', 35.2380, 58.4650, 100000),
  ('{"ru":"Шахруд","kk":"Шахруд","en":"Shahrud","fa":"شاهرود"}', 'IR', 36.4180, 54.9760, 150000),
  ('{"ru":"Дамган","kk":"Дамган","en":"Damghan","fa":"دامغان"}', 'IR', 36.1680, 54.3480, 60000),
  ('{"ru":"Семнан","kk":"Семнан","en":"Semnan","fa":"سمنان"}', 'IR', 35.5780, 53.3970, 190000),
  ('{"ru":"Гонбеде-Кавус","kk":"Гонбеде-Кавус","en":"Gonbad-e Kavus","fa":"گنبد کاووس"}', 'IR', 37.2500, 55.1670, 150000),
  ('{"ru":"Горган","kk":"Горган","en":"Gorgan","fa":"گرگان"}', 'IR', 36.8410, 54.4440, 350000),
  ('{"ru":"Сари","kk":"Сари","en":"Sari","fa":"ساری"}', 'IR', 36.5630, 53.0600, 300000),
  ('{"ru":"Тегеран","kk":"Тегеран","en":"Tehran","fa":"تهران"}', 'IR', 35.6892, 51.3890, 9000000),
  ('{"ru":"Казвин","kk":"Қазвин","en":"Qazvin","fa":"قزوین"}', 'IR', 36.2690, 50.0040, 400000),
  ('{"ru":"Решт","kk":"Решт","en":"Rasht","fa":"رشت"}', 'IR', 37.2810, 49.5830, 680000),
  ('{"ru":"Зенджан","kk":"Зенджан","en":"Zanjan","fa":"زنجان"}', 'IR', 36.6760, 48.4790, 430000),
  ('{"ru":"Тебриз","kk":"Тебриз","en":"Tabriz","fa":"تبریز"}', 'IR', 38.0800, 46.2920, 1600000),
  ('{"ru":"Кум","kk":"Құм","en":"Qom","fa":"قم"}', 'IR', 34.6400, 50.8760, 1200000),
  ('{"ru":"Исфахан","kk":"Исфахан","en":"Isfahan","fa":"اصفهان"}', 'IR', 32.6540, 51.6680, 2000000),
  ('{"ru":"Йезд","kk":"Йезд","en":"Yazd","fa":"یزد"}', 'IR', 31.8970, 54.3570, 530000),
  ('{"ru":"Керман","kk":"Керман","en":"Kerman","fa":"کرمان"}', 'IR', 30.2830, 57.0830, 540000),
  ('{"ru":"Бендер-Аббас","kk":"Бендер-Аббас","en":"Bandar Abbas","fa":"بندرعباس"}', 'IR', 27.1832, 56.2666, 530000),
  -- China, Xinjiang
  ('{"ru":"Кульджа (Инин)","kk":"Құлжа","en":"Yining","fa":"ییننگ"}', 'CN', 43.9170, 81.3240, 500000),
  ('{"ru":"Урумчи","kk":"Үрімші","en":"Urumqi","fa":"ارومچی"}', 'CN', 43.8250, 87.6170, 4000000),
  ('{"ru":"Шихэцзы","kk":"Шихэцзы","en":"Shihezi"}', 'CN', 44.3060, 86.0800, 600000),
  ('{"ru":"Куйтун","kk":"Күйтүн","en":"Kuytun"}', 'CN', 44.4260, 84.9030, 300000),
  ('{"ru":"Карамай","kk":"Қарамай","en":"Karamay"}', 'CN', 45.5790, 84.8890, 400000),
  ('{"ru":"Бортала","kk":"Бөрталә","en":"Bole"}', 'CN', 44.9060, 82.0720, 250000),
  ('{"ru":"Алашанькоу","kk":"Алатау","en":"Alashankou"}', 'CN', 45.1700, 82.5650, 20000),
  ('{"ru":"Чугучак","kk":"Шәуешек","en":"Tacheng"}', 'CN', 46.7460, 82.9790, 150000),
  ('{"ru":"Турфан","kk":"Тұрпан","en":"Turpan"}', 'CN', 42.9510, 89.1900, 300000),
  ('{"ru":"Корла","kk":"Корла","en":"Korla"}', 'CN', 41.7260, 86.1740, 550000),
  ('{"ru":"Аксу","kk":"Ақсу","en":"Aksu"}', 'CN', 41.1680, 80.2630, 600000),
  ('{"ru":"Кашгар","kk":"Қашқар","en":"Kashgar","fa":"کاشغر"}', 'CN', 39.4700, 75.9900, 700000),
  ('{"ru":"Артуш","kk":"Артуш","en":"Artux"}', 'CN', 39.7160, 76.1680, 250000),
  ('{"ru":"Хотан","kk":"Хотан","en":"Hotan"}', 'CN', 37.1140, 79.9220, 400000),
  -- Tajikistan
  ('{"ru":"Душанбе","kk":"Душанбе","en":"Dushanbe","fa":"دوشنبه"}', 'TJ', 38.5600, 68.7740, 900000),
  ('{"ru":"Худжанд","kk":"Ходжент","en":"Khujand","fa":"خجند"}', 'TJ', 40.2830, 69.6220, 180000),
  ('{"ru":"Истаравшан","kk":"Истаравшан","en":"Istaravshan","fa":"استروشن"}', 'TJ', 39.9100, 69.0060, 65000),
  ('{"ru":"Пенджикент","kk":"Пенджикент","en":"Panjakent","fa":"پنجکنت"}', 'TJ', 39.4950, 67.6090, 45000),
  ('{"ru":"Турсунзаде","kk":"Турсунзаде","en":"Tursunzoda"}', 'TJ', 38.5120, 68.2310, 55000),
  ('{"ru":"Бохтар","kk":"Бохтар","en":"Bokhtar"}', 'TJ', 37.8360, 68.7800, 110000),
  ('{"ru":"Куляб","kk":"Күләб","en":"Kulob","fa":"کولاب"}', 'TJ', 37.9140, 69.7840, 105000),
  ('{"ru":"Исфара","kk":"Исфара","en":"Isfara"}', 'TJ', 40.1260, 70.6250, 50000),
  ('{"ru":"Канибадам","kk":"Канибадам","en":"Konibodom"}', 'TJ', 40.2900, 70.4200, 50000),
  -- South of Russia
  ('{"ru":"Астрахань","kk":"Астрахан","en":"Astrakhan","fa":"آستاراخان"}', 'RU', 46.3480, 48.0330, 470000),
  ('{"ru":"Волгоград","kk":"Волгоград","en":"Volgograd","fa":"ولگوگراد"}', 'RU', 48.7080, 44.5130, 1000000),
  ('{"ru":"Саратов","kk":"Саратов","en":"Saratov"}', 'RU', 51.5330, 46.0340, 830000),
  ('{"ru":"Самара","kk":"Самара","en":"Samara"}', 'RU', 53.1950, 50.1010, 1150000),
  ('{"ru":"Оренбург","kk":"Орынбор","en":"Orenburg"}', 'RU', 51.7680, 55.0970, 560000),
  ('{"ru":"Махачкала","kk":"Махачкала","en":"Makhachkala","fa":"ماخاچ‌قلعه"}', 'RU', 42.9830, 47.5040, 600000),
  ('{"ru":"Москва","kk":"Мәскеу","en":"Moscow","fa":"مسکو"}', 'RU', 55.7558, 37.6173, 13000000)
) as v(name, cc, lat, lon, pop)
where not exists (select 1 from public.cities);

-- -----------------------------------------------------------------------------
-- Geometry helpers (no PostGIS)
-- -----------------------------------------------------------------------------
create or replace function app.distance_km(p_lat1 double precision, p_lon1 double precision,
                                           p_lat2 double precision, p_lon2 double precision)
returns double precision
language sql immutable strict parallel safe as $$
  select 2 * 6371.0 * asin(least(1.0, sqrt(
           power(sin(radians(p_lat2 - p_lat1) / 2), 2)
           + cos(radians(p_lat1)) * cos(radians(p_lat2)) * power(sin(radians(p_lon2 - p_lon1) / 2), 2))))
$$;

-- Nearest town within 150 km: {name, country_code, km}; null when nothing is near (desert, sea).
create or replace function app.nearest_city(p_lat double precision, p_lon double precision) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('name', c.name, 'country_code', c.country_code, 'km', round(x.km::numeric))
  from public.cities c
  cross join lateral (select app.distance_km(p_lat, p_lon, c.lat, c.lon) as km) x
  where p_lat is not null and p_lon is not null
    and c.lat between p_lat - 1.4 and p_lat + 1.4
    and c.lon between p_lon - 2.5 and p_lon + 2.5
    and x.km <= 150
  order by x.km
  limit 1
$$;

-- Countries of an order in travel order: loading country, transit countries, unloading country.
create or replace function app.country_chain(p_origin text, p_transit text[], p_dest text) returns text[]
language sql immutable as $$
  select coalesce(array_agg(s.c order by s.n), '{}')
  from (
    select u.c, u.n, lag(u.c) over (order by u.n) as prev
    from unnest(array[upper(trim(p_origin))]
                || coalesce((select array_agg(upper(trim(x))) from unnest(p_transit) x), '{}'::text[])
                || array[upper(trim(p_dest))]) with ordinality as u(c, n)
    where u.c is not null and u.c <> ''
  ) s
  where s.prev is distinct from s.c
$$;

-- The order's route as checkpoints: orders.checkpoint_ids, or, when empty, for each pair of neighbour
-- countries of the chain the active checkpoint(s) with the shortest «previous point -> checkpoint ->
-- unloading place». A pair without a common checkpoint is bridged through other countries (up to 4 hops),
-- so «Хоргос → Мешхед» without transit countries still gets KZ–UZ, UZ–TM, TM–IR.
create or replace function app.order_route_checkpoints(p_order uuid) returns uuid[]
language plpgsql stable security definer set search_path = '' as $$
declare
  o record;
  v_chain text[];
  v_res uuid[] := '{}';
  v_lat double precision;
  v_lon double precision;
  v_path uuid[];
  i int;
begin
  select ord.checkpoint_ids, ord.transit_countries,
         lo.country_code::text as oc, lo.lat as olat, lo.lon as olon,
         ld.country_code::text as dc, ld.lat as dlat, ld.lon as dlon
    into o
  from public.orders ord
  join public.locations lo on lo.id = ord.origin_id
  join public.locations ld on ld.id = ord.destination_id
  where ord.id = p_order;
  if not found then
    return '{}';
  end if;

  if cardinality(o.checkpoint_ids) > 0 then
    return array(select u.id from unnest(o.checkpoint_ids) with ordinality as u(id, n)
                 join public.checkpoints c on c.id = u.id order by u.n);
  end if;

  v_chain := app.country_chain(o.oc, o.transit_countries, o.dc);
  v_lat := o.olat;
  v_lon := o.olon;
  for i in 1 .. coalesce(cardinality(v_chain), 0) - 1 loop
    v_path := null;
    with recursive paths (country, cps, visited, lat, lon, len) as (
      select v_chain[i], '{}'::uuid[], array[v_chain[i]], v_lat, v_lon, 0::double precision
      union all
      select nx.country, p.cps || c.id, p.visited || nx.country, c.lat, c.lon,
             p.len + app.distance_km(p.lat, p.lon, c.lat, c.lon)
      from paths p
      join public.checkpoints c on c.active and p.country in (c.country_a::text, c.country_b::text)
      cross join lateral (select case when c.country_a::text = p.country then c.country_b::text
                                      else c.country_a::text end as country) nx
      where cardinality(p.cps) < 4
        and p.country <> v_chain[i + 1]
        and not (nx.country = any (p.visited))
    )
    select p.cps into v_path
    from paths p
    where p.country = v_chain[i + 1] and cardinality(p.cps) > 0
    order by p.len + app.distance_km(p.lat, p.lon, o.dlat, o.dlon), cardinality(p.cps)
    limit 1;

    if v_path is not null then
      v_res := v_res || v_path;
      select c.lat, c.lon into v_lat, v_lon from public.checkpoints c where c.id = v_path[cardinality(v_path)];
    end if;
  end loop;
  return v_res;
end $$;

-- Countries along a route of checkpoints, starting with the loading country.
create or replace function app.route_countries(p_order uuid, p_route uuid[]) returns text[]
language plpgsql stable security definer set search_path = '' as $$
declare
  v_cur text;
  v_dest text;
  v_res text[];
  c record;
begin
  select lo.country_code::text, ld.country_code::text into v_cur, v_dest
  from public.orders o
  join public.locations lo on lo.id = o.origin_id
  join public.locations ld on ld.id = o.destination_id
  where o.id = p_order;
  if v_cur is null then
    return '{}';
  end if;
  v_res := array[v_cur];
  for c in select x.country_a::text as a, x.country_b::text as b
           from unnest(coalesce(p_route, '{}')) with ordinality as u(id, n)
           join public.checkpoints x on x.id = u.id order by u.n loop
    if v_cur = c.a then
      v_cur := c.b;
    elsif v_cur = c.b then
      v_cur := c.a;
    else
      if not (c.a = any (v_res)) then
        v_res := v_res || c.a;
      end if;
      v_cur := case when c.a = any (v_res) then c.b else c.a end;
    end if;
    if v_res[cardinality(v_res)] is distinct from v_cur then
      v_res := v_res || v_cur;
    end if;
  end loop;
  if v_res[cardinality(v_res)] is distinct from v_dest then
    v_res := v_res || v_dest;
  end if;
  return v_res;
end $$;

-- The side of a checkpoint a truck enters when it follows the route (later in the route countries).
create or replace function app.route_to_side(p_a text, p_b text, p_countries text[]) returns text
language sql immutable as $$
  select case when coalesce(array_position(p_countries, p_b), 0) >= coalesce(array_position(p_countries, p_a), 0)
              then p_b else p_a end
$$;

-- Direction of a crossing: the country before = to_country of the latest crossing / border mark of the
-- trip before p_at, otherwise the loading country; after = the other side. If the country before is not
-- a side of this checkpoint (missed crossing), the route order decides.
create or replace function app.crossing_direction(p_trip uuid, p_checkpoint uuid, p_at timestamptz, p_countries text[])
returns table (from_country text, to_country text)
language plpgsql stable security definer set search_path = '' as $$
declare
  v_a text;
  v_b text;
  v_before text;
  v_to text;
begin
  select c.country_a::text, c.country_b::text into v_a, v_b from public.checkpoints c where c.id = p_checkpoint;
  select x.country into v_before from (
    select b.to_country::text as country, b.arrived_at as at from public.border_crossings b
     where b.trip_id = p_trip and b.arrived_at < p_at and b.checkpoint_id <> p_checkpoint and b.to_country is not null
    union all
    select e.country_code::text, e.at from public.trip_events e
     where e.trip_id = p_trip and e.type = 'border' and e.at < p_at and e.country_code is not null
  ) x order by x.at desc limit 1;
  if v_before is null then
    select lo.country_code::text into v_before
    from public.trips t join public.orders o on o.id = t.order_id join public.locations lo on lo.id = o.origin_id
    where t.id = p_trip;
  end if;
  v_to := case when v_before = v_a then v_b
               when v_before = v_b then v_a
               else app.route_to_side(v_a, v_b, p_countries) end;
  return query select case when v_to = v_a then v_b else v_a end, v_to;
end $$;

-- Average hours at a checkpoint over the last p_days (driver's instant marks without a wait are not counted).
create or replace function app.checkpoint_avg_hours(p_checkpoint uuid, p_days int default 60) returns numeric
language sql stable security definer set search_path = '' as $$
  select round(avg(extract(epoch from (b.left_at - b.arrived_at)) / 3600)::numeric, 1)
  from public.border_crossings b
  where b.checkpoint_id = p_checkpoint and b.left_at is not null and b.left_at > b.arrived_at
    and b.left_at > now() - make_interval(days => p_days)
    and b.left_at - b.arrived_at < interval '7 days'
$$;

create or replace function app.hours_between(p_from timestamptz, p_to timestamptz) returns numeric
language sql immutable as $$
  select case when p_from is not null and p_to is not null and p_to > p_from
              then round((extract(epoch from (p_to - p_from)) / 3600)::numeric, 1) end
$$;

-- -----------------------------------------------------------------------------
-- Notifications about borders
-- -----------------------------------------------------------------------------
-- "{plate}: {country}{checkpoint}": the checkpoint part carries its own words and comma, so old events
-- without a checkpoint render exactly as before («777ABC02: Узбекистан»).
create or replace function app.checkpoint_suffix(p_name jsonb) returns jsonb
language sql immutable as $$
  select case when p_name is null then null else jsonb_build_object(
    'ru', ', КПП ' || (p_name ->> 'ru'),
    'kk', ', ' || coalesce(p_name ->> 'kk', p_name ->> 'ru') || ' өткізу пункті',
    'en', ', ' || coalesce(p_name ->> 'en', p_name ->> 'ru') || ' checkpoint',
    'fa', '، گذرگاه ' || coalesce(p_name ->> 'fa', p_name ->> 'en', p_name ->> 'ru')) end
$$;

create or replace function app.border_params(p_trip uuid, p_country text, p_from text, p_checkpoint uuid)
returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_strip_nulls(jsonb_build_object(
    'trip_id', t.id, 'order_id', t.order_id, 'order_number', app.order_number(t.order_id),
    'plate', app.trip_plate(t.id), 'country', p_country, 'from_country', p_from,
    'checkpoint_id', c.id, 'checkpoint_name', c.name, 'checkpoint', app.checkpoint_suffix(c.name)))
  from public.trips t left join public.checkpoints c on c.id = p_checkpoint
  where t.id = p_trip
$$;

-- -----------------------------------------------------------------------------
-- Closing a crossing: left_at + one border event (an event for the same country within 12 h, e.g. the
-- driver's own mark, is reused instead of writing a second one)
-- -----------------------------------------------------------------------------
create or replace function app.close_crossing(p_crossing uuid, p_at timestamptz, p_lat double precision,
                                              p_lon double precision, p_source text, p_by uuid default null)
returns bigint
language plpgsql security definer set search_path = '' as $$
declare
  b public.border_crossings;
  v_at timestamptz;
  v_event bigint;
  v_order uuid;
begin
  select * into b from public.border_crossings where id = p_crossing for update;
  if b.id is null then
    return null;
  end if;
  v_at := least(greatest(p_at, b.arrived_at), now());
  update public.border_crossings set left_at = v_at where id = b.id;

  select e.id into v_event from public.trip_events e
   where e.trip_id = b.trip_id and e.type = 'border' and e.country_code = b.to_country
     and e.at between v_at - interval '12 hours' and v_at + interval '12 hours'
   order by abs(extract(epoch from (e.at - v_at))) limit 1;

  if v_event is not null then
    update public.trip_events
       set checkpoint_id = coalesce(checkpoint_id, b.checkpoint_id),
           from_country = coalesce(from_country, b.from_country)
     where id = v_event;
  else
    insert into public.trip_events (trip_id, type, country_code, at, lat, lon, by_user, checkpoint_id, from_country, source)
    values (b.trip_id, 'border', b.to_country, v_at, p_lat, p_lon, p_by, b.checkpoint_id, b.from_country, p_source)
    on conflict do nothing
    returning id into v_event;
    if v_event is not null then
      select t.order_id into v_order from public.trips t where t.id = b.trip_id;
      perform app.notify_order_client(v_order, 'trip_border',
                                      app.border_params(b.trip_id, b.to_country, b.from_country, b.checkpoint_id));
    end if;
  end if;

  update public.border_crossings set event_id = coalesce(v_event, event_id) where id = b.id;
  return v_event;
end $$;

-- M5: crossings still open when the truck is no longer on the road (GPS stopped inside the geofence, or the
-- unloading place is within radius × 1.5 of the checkpoint). Arrived / unloaded / disputed / closed: left_at is
-- the trip's last GPS point (never before arrival, never after now) and the border event is written as usual
-- (or the driver's event of the same border is reused). Cancelled: only left_at, no event and no push.
create or replace function app.close_open_crossings(p_trip uuid, p_status public.trip_status) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_last timestamptz;
  b record;
begin
  select l.recorded_at into v_last from public.location_points l
   where l.trip_id = p_trip order by l.recorded_at desc limit 1;
  for b in
    select bc.id, bc.arrived_at, c.lat, c.lon
    from public.border_crossings bc join public.checkpoints c on c.id = bc.checkpoint_id
    where bc.trip_id = p_trip and bc.left_at is null
    order by bc.arrived_at
  loop
    if p_status = 'cancelled' then
      update public.border_crossings
         set left_at = least(greatest(coalesce(v_last, now()), arrived_at), now())
       where id = b.id;
    else
      perform app.close_crossing(b.id, coalesce(v_last, now()), b.lat, b.lon, 'auto');
    end if;
  end loop;
end $$;

-- -----------------------------------------------------------------------------
-- T-2: auto-detection from GPS points. Called by ingest_locations with the points stored by that call.
--   inside radius_km of an active checkpoint, no open crossing  -> border_crossings (source auto)
--   farther than radius_km * 1.5 while a crossing is open        -> left_at + border event + push
--   S1: only checkpoints whose both countries are on the order's route (a point in Korday town on an
--       Almaty → Tashkent trip is not a KZ → KG crossing); another checkpoint of a route border still counts
--   a checkpoint next to the loading place counts only if its far side is on the route
--   (a truck loading at Khorgos is not «crossing into China»)
--   M5: a checkpoint next to the unloading place (within 2 radii, at least 10 km) counts only once the truck
--       is past it on the far side, towards the unloading place across the border; standing inside its radius
--       may simply be the unloading. The crossing is then recorded closed (arrived = first point of that stay
--       inside the radius, left = the point past it)
--   M6: the trip row is locked, so two concurrent batches of one trip never open two crossings
-- -----------------------------------------------------------------------------
create or replace function app.process_geofence(p_trip uuid, p_points jsonb) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_t public.trips;
  v_o record;
  v_countries text[];
  p record;
  v_open public.border_crossings;
  v_cp public.checkpoints;
  v_from text;
  v_to text;
  v_id uuid;
  v_arr timestamptz;
  v_near_dest boolean;
  v_new uuid[] := '{}';
  b record;
begin
  if not app.setting_flag('border_autodetect', true) then
    return;
  end if;
  select * into v_t from public.trips where id = p_trip for update;
  if v_t.id is null or v_t.status not in ('in_transit', 'arrived') then
    return;
  end if;
  select lo.lat as olat, lo.lon as olon, ld.lat as dlat, ld.lon as dlon, ld.country_code::text as dc into v_o
  from public.orders o
  join public.locations lo on lo.id = o.origin_id
  join public.locations ld on ld.id = o.destination_id
  where o.id = v_t.order_id;
  v_countries := app.route_countries(v_t.order_id, app.order_route_checkpoints(v_t.order_id));

  for p in
    select x.t, x.lat, x.lon
    from jsonb_to_recordset(coalesce(p_points, '[]')) as x(t timestamptz, lat double precision, lon double precision)
    where x.t is not null and x.lat is not null and x.lon is not null
      and x.t >= coalesce(v_t.loaded_at, '-infinity'::timestamptz)
    order by x.t
  loop
    -- 1. left the open checkpoint?
    select * into v_open from public.border_crossings bc
     where bc.trip_id = p_trip and bc.left_at is null order by bc.arrived_at desc limit 1;
    if v_open.id is not null then
      select * into v_cp from public.checkpoints c where c.id = v_open.checkpoint_id;
      if p.t > v_open.arrived_at and app.distance_km(p.lat, p.lon, v_cp.lat, v_cp.lon) > v_cp.radius_km * 1.5 then
        perform app.close_crossing(v_open.id, p.t, p.lat, p.lon, 'auto');
        v_open := null;
      end if;
    end if;

    -- 2. arrived at a checkpoint of a route border?
    if v_open.id is null then
      select c.* into v_cp from public.checkpoints c
       where c.active
         and c.country_a::text = any (v_countries) and c.country_b::text = any (v_countries)
         and c.lat between p.lat - 0.3 and p.lat + 0.3 and c.lon between p.lon - 0.5 and p.lon + 0.5
         and app.distance_km(p.lat, p.lon, c.lat, c.lon) <= c.radius_km
       order by app.distance_km(p.lat, p.lon, c.lat, c.lon)
       limit 1;
      if v_cp.id is not null then
        select d.from_country, d.to_country into v_from, v_to
        from app.crossing_direction(p_trip, v_cp.id, p.t, v_countries) d;
        v_near_dest := app.distance_km(v_o.dlat, v_o.dlon, v_cp.lat, v_cp.lon) <= greatest(v_cp.radius_km * 2, 10);
        if (app.distance_km(v_o.olat, v_o.olon, v_cp.lat, v_cp.lon) <= greatest(v_cp.radius_km * 2, 10) or v_near_dest)
           and not (v_to = any (v_countries)) then
          continue;
        end if;
        -- next to the unloading place: only a point past the checkpoint, on its far side (the unloading country),
        -- closer to the unloading place than the checkpoint is (0.5 km margin for GPS noise at the gate)
        if v_near_dest
           and (v_to is distinct from v_o.dc
                or app.distance_km(p.lat, p.lon, v_o.dlat, v_o.dlon)
                   >= app.distance_km(v_cp.lat, v_cp.lon, v_o.dlat, v_o.dlon) - 0.5) then
          continue;
        end if;
        -- recorded already around this time (driver's mark, or the truck came back to the gate)
        if exists (select 1 from public.border_crossings bc
                   where bc.trip_id = p_trip and bc.checkpoint_id = v_cp.id
                     and p.t between bc.arrived_at - interval '12 hours'
                                 and coalesce(bc.left_at, bc.arrived_at) + interval '12 hours') then
          continue;
        end if;
        v_arr := p.t;
        if v_near_dest then
          -- the stay inside the radius started with the first point after the last one outside radius × 1.5
          select coalesce(min(l.recorded_at), p.t) into v_arr
          from public.location_points l
          where l.trip_id = p_trip and l.recorded_at <= p.t
            and l.recorded_at >= coalesce(v_t.loaded_at, '-infinity'::timestamptz)
            and app.distance_km(l.lat, l.lon, v_cp.lat, v_cp.lon) <= v_cp.radius_km
            and l.recorded_at > coalesce((
                  select max(l2.recorded_at) from public.location_points l2
                  where l2.trip_id = p_trip and l2.recorded_at < p.t
                    and l2.recorded_at >= coalesce(v_t.loaded_at, '-infinity'::timestamptz)
                    and app.distance_km(l2.lat, l2.lon, v_cp.lat, v_cp.lon) > v_cp.radius_km * 1.5),
                  '-infinity'::timestamptz);
        end if;
        v_id := null;
        insert into public.border_crossings (trip_id, checkpoint_id, arrived_at, from_country, to_country, source)
        values (p_trip, v_cp.id, v_arr, v_from, v_to, 'auto')
        on conflict do nothing
        returning id into v_id;
        if v_id is not null then
          if v_near_dest then
            perform app.close_crossing(v_id, p.t, p.lat, p.lon, 'auto');
          else
            v_new := v_new || v_id;
          end if;
        end if;
      end if;
    end if;
  end loop;

  -- M5: late points of a trip that has already arrived must not leave it «at the border»
  if v_t.status = 'arrived' then
    perform app.close_open_crossings(p_trip, v_t.status);
  end if;

  -- pushes only for crossings still open after this batch (a batch that both arrives and leaves
  -- only tells the client the border is passed); none if the driver has already marked this border
  for b in
    select bc.* from public.border_crossings bc
    where bc.id = any (v_new) and bc.left_at is null
      and not exists (select 1 from public.trip_events e
                      where e.trip_id = bc.trip_id and e.type = 'border' and e.country_code = bc.to_country
                        and e.at between bc.arrived_at - interval '12 hours' and bc.arrived_at + interval '12 hours')
  loop
    if b.arrived_at > now() - interval '2 hours' then
      perform app.notify(v_t.driver_id, 'border_near',
                         app.border_params(p_trip, b.to_country, b.from_country, b.checkpoint_id));
    end if;
    perform app.notify_order_client(v_t.order_id, 'trip_at_border',
                                    app.border_params(p_trip, b.to_country, b.from_country, b.checkpoint_id));
  end loop;
end $$;

-- BR-27, BR-28: batched GPS points from the offline buffer (signature and behaviour unchanged;
-- + border auto-detection on the points stored by this call, + the ETA stored with the position).
-- M6: the trip row is locked first, so concurrent batches of one trip run one after the other.
create or replace function public.ingest_locations(p_trip uuid, p_points jsonb) returns int
language plpgsql security definer set search_path = '' as $$
declare
  v_t public.trips;
  v_count int;
  v_new jsonb;
  v_last record;
  v_eta jsonb;
  v_reason text;
  v_max numeric := app.setting_num('gps_max_speed_kmh', 200);
begin
  perform app.require_role('driver');
  select * into v_t from public.trips where id = p_trip and driver_id = auth.uid() for update;
  if v_t.id is null then perform app.fail('NOT_FOUND'); end if;
  if v_t.status in ('formed', 'cancelled') then perform app.fail('TRACKING_INACTIVE'); end if;
  if jsonb_typeof(p_points) <> 'array' or jsonb_array_length(p_points) > 5000 then
    perform app.fail('VALIDATION', 'points');
  end if;

  with pts as (
    select x.t, x.lat, x.lon, x.acc, x.spd, x.hdg, x.bat, x.mck
    from jsonb_to_recordset(p_points) as x(t timestamptz, lat double precision, lon double precision,
                                           acc real, spd real, hdg real, bat smallint, mck boolean)
  ), ins as (
    insert into public.location_points (trip_id, recorded_at, lat, lon, accuracy, speed, heading, battery, mocked)
    select p_trip, least(pts.t, now()), pts.lat, pts.lon, pts.acc, pts.spd, pts.hdg, pts.bat, pts.mck
    from pts
    where pts.t is not null and pts.lat between -90 and 90 and pts.lon between -180 and 180
      and (v_t.unloaded_at is null or pts.t <= v_t.unloaded_at + interval '5 minutes')
    on conflict (trip_id, recorded_at) do nothing
    returning recorded_at, lat, lon
  )
  select count(*), coalesce(jsonb_agg(jsonb_build_object('t', ins.recorded_at, 'lat', ins.lat, 'lon', ins.lon)), '[]')
    into v_count, v_new
  from ins;

  -- S-7 (20261213000200_review_security): kept as is
  -- A mock-location app, or a jump faster than a truck can go, between neighbouring points of this trip.
  if v_t.gps_suspect_at is null and v_count > 0 then
    if exists (select 1 from public.location_points lp
               where lp.trip_id = p_trip and lp.received_at = now() and lp.mocked) then
      v_reason := 'mocked';
    else
      select 'speed ' || round(max(s.kmh)) || ' km/h' into v_reason
      from (
        select app.km_between(l.prev_lat, l.prev_lon, l.lat, l.lon)
               / greatest(extract(epoch from l.recorded_at - l.prev_at) / 3600, 1.0 / 60) as kmh
        from (
          select lp.recorded_at, lp.received_at, lp.lat, lp.lon,
                 lag(lp.lat) over w as prev_lat, lag(lp.lon) over w as prev_lon, lag(lp.recorded_at) over w as prev_at
          from public.location_points lp
          where lp.trip_id = p_trip
            -- coarse network fixes (accuracy in km) jump around: they say nothing about speed
            and coalesce(lp.accuracy, 0) <= 500
            -- only this batch and the day before it, not the whole trip's track
            and lp.recorded_at >= (select min(n.recorded_at) - interval '1 day' from public.location_points n
                                    where n.trip_id = p_trip and n.received_at = now())
          window w as (order by lp.recorded_at)
        ) l
        where l.prev_at is not null
          and l.received_at = now()
          -- short hops are GPS noise, not driving
          and app.km_between(l.prev_lat, l.prev_lon, l.lat, l.lon) > 5
      ) s
      having max(s.kmh) > v_max;
    end if;
    if v_reason is not null then
      update public.trips set gps_suspect_at = now(), gps_suspect_reason = v_reason where id = p_trip;
      perform app.notify_staff('gps_suspect', jsonb_build_object(
        'trip_id', p_trip, 'order_id', v_t.order_id, 'order_number', app.order_number(v_t.order_id),
        'plate', app.trip_plate(p_trip)));
      perform app.audit('trip', p_trip::text, 'gps_suspect', jsonb_build_object('reason', v_reason));
    end if;
  end if;

  if v_count > 0 then
    perform app.process_geofence(p_trip, v_new);
  end if;

  select l.lat, l.lon, l.recorded_at, l.battery into v_last
  from public.location_points l where l.trip_id = p_trip order by l.recorded_at desc limit 1;
  if v_last.recorded_at is not null and (v_t.last_point_at is null or v_last.recorded_at > v_t.last_point_at) then
    -- new position: one row update with the ETA from it (M3)
    v_eta := case when v_t.status = 'in_transit'
                  then app.trip_eta_calc(p_trip, v_last.lat, v_last.lon, v_last.recorded_at) end;
    update public.trips
       set last_lat = v_last.lat, last_lon = v_last.lon, last_point_at = v_last.recorded_at,
           last_battery = v_last.battery, eta_cache = v_eta
     where id = p_trip;
  elsif v_count > 0 and v_t.status = 'in_transit' then
    -- older points from the offline queue: the position stays, crossings may have changed the ETA
    perform app.refresh_trip_eta(p_trip);
  end if;
  return v_count;
end $$;

-- -----------------------------------------------------------------------------
-- D-10 / V-1: the driver marks a border. The old 5-argument call keeps working; p_checkpoint closes
-- the open crossing (or records a closed one). Offline retries and auto-detected borders are not
-- written twice (same country within 12 h = the same border).
-- -----------------------------------------------------------------------------
drop function public.driver_log_border(uuid, text, timestamptz, double precision, double precision);
create function public.driver_log_border(
  p_trip uuid, p_country text, p_at timestamptz default null,
  p_lat double precision default null, p_lon double precision default null,
  p_checkpoint uuid default null
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_t public.trips;
  v_at timestamptz := least(coalesce(p_at, now()), now());
  v_to text := upper(nullif(trim(coalesce(p_country, '')), ''));
  v_from text;
  v_cp public.checkpoints;
  v_cross public.border_crossings;
  v_event bigint;
  v_near uuid;
begin
  perform app.require_role('driver');
  -- M6: one writer per trip (a mark racing a GPS batch must not open or close a crossing twice)
  select * into v_t from public.trips where id = p_trip and driver_id = auth.uid() for update;
  if v_t.id is null then perform app.fail('NOT_FOUND'); end if;
  if v_t.status not in ('in_transit', 'arrived') then perform app.fail('INVALID_STATE', v_t.status::text); end if;
  if v_to is not null and v_to !~ '^[A-Z]{2}$' then perform app.fail('VALIDATION', 'country'); end if;
  if v_to is null and p_checkpoint is null then perform app.fail('VALIDATION', 'country'); end if;

  if p_checkpoint is not null then
    select * into v_cp from public.checkpoints c where c.id = p_checkpoint;
    if v_cp.id is null then perform app.fail('NOT_FOUND'); end if;
    if v_to is not null and v_to not in (v_cp.country_a::text, v_cp.country_b::text) then
      perform app.fail('VALIDATION', 'checkpoint');
    end if;
  else
    -- old builds: the truck stands at an auto-detected checkpoint of this border
    select c.* into v_cp from public.border_crossings bc join public.checkpoints c on c.id = bc.checkpoint_id
     where bc.trip_id = p_trip and bc.left_at is null and v_to in (c.country_a::text, c.country_b::text)
     order by bc.arrived_at desc limit 1;
  end if;

  if v_cp.id is not null then
    select * into v_cross from public.border_crossings bc
     where bc.trip_id = p_trip and bc.checkpoint_id = v_cp.id and bc.left_at is null
     order by bc.arrived_at desc limit 1;
    if v_to is null then
      if v_cross.id is not null and v_cross.to_country is not null then
        v_to := v_cross.to_country;
      else
        select d.to_country into v_to
        from app.crossing_direction(p_trip, v_cp.id, v_at,
                                    app.route_countries(v_t.order_id, app.order_route_checkpoints(v_t.order_id))) d;
      end if;
    end if;
    v_from := case when v_to = v_cp.country_a::text then v_cp.country_b::text else v_cp.country_a::text end;
  end if;

  -- the same border logged already (offline retry, auto-detection, a second tap)
  select e.id into v_event from public.trip_events e
   where e.trip_id = p_trip and e.type = 'border' and e.country_code = v_to
     and e.at between v_at - interval '12 hours' and v_at + interval '12 hours'
   order by abs(extract(epoch from (e.at - v_at))) limit 1;

  if v_event is not null then
    if v_cp.id is not null then
      update public.trip_events
         set checkpoint_id = coalesce(checkpoint_id, v_cp.id), from_country = coalesce(from_country, v_from)
       where id = v_event;
    end if;
  else
    insert into public.trip_events (trip_id, type, country_code, at, lat, lon, by_user, checkpoint_id, from_country, source)
    values (p_trip, 'border', v_to, v_at, p_lat, p_lon, auth.uid(), v_cp.id, v_from, 'driver')
    on conflict do nothing
    returning id into v_event;
    if v_event is not null then
      perform app.notify_order_client(v_t.order_id, 'trip_border', app.border_params(p_trip, v_to, v_from, v_cp.id));
    end if;
  end if;

  if v_cp.id is not null then
    if v_cross.id is not null then
      update public.border_crossings
         set left_at = least(greatest(v_at, arrived_at), now()), event_id = coalesce(v_event, event_id),
             from_country = v_from, to_country = v_to
       where id = v_cross.id;
    else
      select bc.id into v_near from public.border_crossings bc
       where bc.trip_id = p_trip and bc.checkpoint_id = v_cp.id
         and v_at between bc.arrived_at - interval '12 hours' and coalesce(bc.left_at, bc.arrived_at) + interval '12 hours'
       order by bc.arrived_at desc limit 1;
      if v_near is not null then
        update public.border_crossings set event_id = coalesce(event_id, v_event) where id = v_near;
      else
        insert into public.border_crossings (trip_id, checkpoint_id, arrived_at, left_at, from_country, to_country,
                                             source, event_id)
        values (p_trip, v_cp.id, v_at, v_at, v_from, v_to, 'driver', v_event)
        on conflict do nothing;
      end if;
    end if;
  end if;

  -- the driver says this border is passed: an auto-detected crossing of the same border at another
  -- checkpoint must not keep the truck «at the border»
  update public.border_crossings
     set left_at = least(greatest(v_at, arrived_at), now()), event_id = coalesce(event_id, v_event)
   where trip_id = p_trip and left_at is null and to_country = v_to
     and checkpoint_id is distinct from v_cp.id;

  -- the border behind the truck changes the ETA (M3)
  if v_t.status = 'in_transit' then
    perform app.refresh_trip_eta(p_trip);
  end if;
end $$;

-- -----------------------------------------------------------------------------
-- Per-trip helpers (cheap: one row by primary key / index each; used by v_trips for every active trip)
-- -----------------------------------------------------------------------------
-- G-2: what the client sees. searching · found · to_loading · in_transit · at_border · unloading ·
-- delivered · cancelled
create or replace function app.trip_stage(p_status public.trip_status, p_trip uuid) returns text
language sql stable security definer set search_path = '' as $$
  select case p_status
    when 'cancelled' then 'cancelled'
    when 'formed' then 'found'
    when 'to_loading' then 'to_loading'
    when 'at_loading' then 'to_loading'
    when 'in_transit' then case when exists (select 1 from public.border_crossings b
                                             where b.trip_id = p_trip and b.left_at is null)
                                then 'at_border' else 'in_transit' end
    when 'arrived' then 'unloading'
    else 'delivered' end
$$;

create or replace function app.client_trip_stage(p_trip uuid) returns text
language sql stable security definer set search_path = '' as $$
  select app.trip_stage(t.status, t.id) from public.trips t where t.id = p_trip
$$;

-- The order's stage: the «earliest» stage of its trucks still on the way; delivered when all are.
create or replace function app.client_order_stage(p_order uuid) returns text
language sql stable security definer set search_path = '' as $$
  with o as (select ord.status from public.orders ord where ord.id = p_order),
  s as (select app.trip_stage(t.status, t.id) as st from public.trips t
        where t.order_id = p_order and t.status <> 'cancelled')
  select case
    when (select status from o) = 'cancelled' then 'cancelled'
    when not exists (select 1 from s) then
      case when (select status from o) = 'completed' then 'delivered' else 'searching' end
    when not exists (select 1 from s where s.st <> 'delivered') then 'delivered'
    else (select s.st from s where s.st <> 'delivered'
          order by array_position(array['found', 'to_loading', 'at_border', 'in_transit', 'unloading'], s.st)
          limit 1)
  end
$$;

create or replace function app.trip_stale(p_status public.trip_status, p_last_point_at timestamptz,
                                          p_updated_at timestamptz) returns boolean
language sql stable security definer set search_path = '' as $$
  select p_status in ('to_loading', 'at_loading', 'in_transit', 'arrived')
     and coalesce(p_last_point_at, p_updated_at)
         < now() - make_interval(mins => greatest(round(app.setting_num('alert_no_gps_hours', 2) * 60), 1)::int)
$$;

create or replace function app.trip_at_checkpoint(p_trip uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('checkpoint_id', c.id, 'code', c.code, 'name', c.name, 'arrived_at', b.arrived_at,
                            'from_country', b.from_country, 'to_country', b.to_country,
                            'hours', app.hours_between(b.arrived_at, now()),
                            'avg_hours', app.checkpoint_avg_hours(c.id))
  from public.border_crossings b
  join public.trips t on t.id = b.trip_id and t.status in ('in_transit', 'arrived')
  join public.checkpoints c on c.id = b.checkpoint_id
  where b.trip_id = p_trip and b.left_at is null
  order by b.arrived_at desc
  limit 1
$$;

create or replace function app.trip_last_border(p_trip uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('country', e.country_code, 'from_country', e.from_country,
                            'checkpoint_id', e.checkpoint_id, 'checkpoint_name', c.name, 'at', e.at)
  from public.trip_events e
  left join public.checkpoints c on c.id = e.checkpoint_id
  where e.trip_id = p_trip and e.type = 'border'
  order by e.at desc, e.id desc
  limit 1
$$;

-- Actual crossings of a trip: border_crossings + driver marks with a checkpoint but no crossing row.
create or replace function app.trip_crossings(p_trip uuid)
returns table (checkpoint_id uuid, arrived_at timestamptz, left_at timestamptz, from_country text,
               to_country text, source text)
language sql stable security definer set search_path = '' as $$
  select b.checkpoint_id, b.arrived_at, b.left_at, b.from_country::text, b.to_country::text, b.source
  from public.border_crossings b where b.trip_id = p_trip
  union all
  select e.checkpoint_id, e.at, e.at, e.from_country::text, e.country_code::text, coalesce(e.source, 'driver')
  from public.trip_events e
  where e.trip_id = p_trip and e.type = 'border' and e.checkpoint_id is not null
    and not exists (select 1 from public.border_crossings b
                    where b.trip_id = p_trip and (b.event_id = e.id or b.checkpoint_id = e.checkpoint_id))
$$;

-- -----------------------------------------------------------------------------
-- T-5: ETA (null while settings.trip_eta_enabled = 0, and for trips not on the road)
--   distance: last point -> checkpoints still ahead -> unloading place, × eta_road_factor, at eta_avg_kmh
--   borders: average hours at each checkpoint ahead (eta_border_default_hours without history),
--            the rest of the average at the checkpoint the truck stands at
-- M3: computed when the position, the status, a border, the route or an ETA setting changes and kept in
-- trips.eta_cache; readers (v_trips, trip_route, order_route, public page) take it through app.eta_now.
-- app.trip_eta_calc: from a given position (any status; null while the switch is off)
-- -----------------------------------------------------------------------------
create or replace function app.trip_eta_calc(p_trip uuid, p_lat double precision, p_lon double precision,
                                             p_at timestamptz) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  v_t public.trips;
  v_o record;
  v_route uuid[];
  v_countries text[];
  v_entered text[];
  v_open public.border_crossings;
  v_default numeric := app.setting_num('eta_border_default_hours', 6);
  v_kmh numeric := greatest(app.setting_num('eta_avg_kmh', 45), 5);
  v_factor numeric := greatest(app.setting_num('eta_road_factor', 1.25), 1);
  v_lat double precision;
  v_lon double precision;
  v_km double precision := 0;
  v_border numeric := 0;
  v_last int := 0;
  v_hours numeric;
  v_base timestamptz;
  v_from timestamptz;
  v_to timestamptz;
  r record;
begin
  if not app.setting_flag('trip_eta_enabled', false) then
    return null;
  end if;
  select * into v_t from public.trips where id = p_trip;
  if v_t.id is null then
    return null;
  end if;
  select lo.lat as olat, lo.lon as olon, ld.lat as dlat, ld.lon as dlon into v_o
  from public.orders o
  join public.locations lo on lo.id = o.origin_id
  join public.locations ld on ld.id = o.destination_id
  where o.id = v_t.order_id;

  v_lat := coalesce(p_lat, v_o.olat);
  v_lon := coalesce(p_lon, v_o.olon);
  v_route := app.order_route_checkpoints(v_t.order_id);
  v_countries := app.route_countries(v_t.order_id, v_route);
  v_entered := array(select e.country_code::text from public.trip_events e
                     where e.trip_id = p_trip and e.type = 'border' and e.country_code is not null);

  select * into v_open from public.border_crossings b
   where b.trip_id = p_trip and b.left_at is null order by b.arrived_at desc limit 1;
  if v_open.id is not null then
    v_border := greatest(coalesce(app.checkpoint_avg_hours(v_open.checkpoint_id), v_default)
                         - extract(epoch from (now() - v_open.arrived_at)) / 3600, 0.5);
  end if;

  -- route checkpoints behind the truck: crossed, or the truck is already on their far side
  select coalesce(max(u.n), 0) into v_last
  from unnest(v_route) with ordinality as u(id, n)
  join public.checkpoints c on c.id = u.id
  where exists (select 1 from public.border_crossings b where b.trip_id = p_trip and b.checkpoint_id = c.id)
     or app.route_to_side(c.country_a::text, c.country_b::text, v_countries) = any (v_entered);

  for r in
    select c.id, c.lat, c.lon from unnest(v_route) with ordinality as u(id, n)
    join public.checkpoints c on c.id = u.id
    where u.n > v_last
    order by u.n
  loop
    v_km := v_km + app.distance_km(v_lat, v_lon, r.lat, r.lon);
    v_lat := r.lat;
    v_lon := r.lon;
    v_border := v_border + coalesce(app.checkpoint_avg_hours(r.id), v_default);
  end loop;
  v_km := (v_km + app.distance_km(v_lat, v_lon, v_o.dlat, v_o.dlon)) * v_factor;

  v_hours := v_km::numeric / v_kmh + v_border;
  v_base := least(coalesce(p_at, now()), now());
  v_from := greatest(now(), v_base + make_interval(secs => (v_hours * 0.9 * 3600)::double precision));
  v_to := greatest(v_from + interval '1 hour', v_base + make_interval(secs => (v_hours * 1.3 * 3600)::double precision));
  return jsonb_build_object('from', v_from, 'to', v_to, 'km', round(v_km::numeric), 'border_hours', round(v_border, 1));
end $$;

-- Live ETA of a trip on the road from its last position (null otherwise)
create or replace function app.trip_eta(p_trip uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select app.trip_eta_calc(t.id, t.last_lat, t.last_lon, t.last_point_at)
  from public.trips t where t.id = p_trip and t.status = 'in_transit'
$$;

-- Recompute trips.eta_cache (no row update when nothing changed)
create or replace function app.refresh_trip_eta(p_trip uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_eta jsonb;
begin
  v_eta := app.trip_eta(p_trip);
  update public.trips set eta_cache = v_eta where id = p_trip and eta_cache is distinct from v_eta;
end $$;

-- The stored ETA as of now: null unless the trip is on the road and the switch is on; «from» never in the
-- past and «to» at least an hour after it (the same rule as at computation time)
create or replace function app.eta_now(p_eta jsonb, p_status public.trip_status) returns jsonb
language sql stable as $$
  select case when p_status = 'in_transit' and p_eta is not null and app.setting_flag('trip_eta_enabled', false) then
    p_eta || jsonb_build_object(
      'from', greatest(now(), (p_eta ->> 'from')::timestamptz),
      'to', greatest(greatest(now(), (p_eta ->> 'from')::timestamptz) + interval '1 hour', (p_eta ->> 'to')::timestamptz))
  end
$$;

-- Status changes: the ETA goes with the status (computed on the way out to the road, cleared after it) ...
create or replace function app.trips_eta_on_status() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  new.eta_cache := case when new.status = 'in_transit'
                        then app.trip_eta_calc(new.id, new.last_lat, new.last_lon, new.last_point_at) end;
  return new;
end $$;
create trigger trips_eta_on_status before update of status on public.trips
  for each row when (new.status is distinct from old.status) execute function app.trips_eta_on_status();

-- ... and M5: a truck that is no longer on the road does not stand at a border (driver_set_status, the
-- dispatcher's manual status, the offline sync and closing all come through here)
create or replace function app.trips_close_crossings() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  perform app.close_open_crossings(new.id, new.status);
  return null;
end $$;
create trigger trips_close_crossings after update of status on public.trips
  for each row when (new.status is distinct from old.status
                     and new.status in ('arrived', 'unloaded', 'disputed', 'closed', 'cancelled'))
  execute function app.trips_close_crossings();

-- ETA settings changed (switch, speed, road factor, default border hours): recompute trips on the road
create or replace function app.settings_refresh_eta() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  perform app.refresh_trip_eta(t.id) from public.trips t where t.status = 'in_transit';
  return null;
end $$;
create trigger settings_refresh_eta after insert or update on public.settings
  for each row when (new.key in ('trip_eta_enabled', 'eta_avg_kmh', 'eta_road_factor', 'eta_border_default_hours'))
  execute function app.settings_refresh_eta();

-- -----------------------------------------------------------------------------
-- Route of a trip / an order (shared by the RPCs and the public page)
-- -----------------------------------------------------------------------------
-- The track sampled to at most p_max_points points: the time span is cut into p_max_points - 1 equal steps
-- and the first point of each step is taken with one index probe on (trip_id, recorded_at), plus the last
-- point. Cheap for long trips: never reads every point (M4).
create or replace function app.track_points(p_trip uuid, p_max_points int) returns jsonb
language sql stable security definer set search_path = '' as $$
  with span as (
    select (select l.recorded_at from public.location_points l where l.trip_id = p_trip
            order by l.recorded_at limit 1) as a,
           (select l.recorded_at from public.location_points l where l.trip_id = p_trip
            order by l.recorded_at desc limit 1) as z
  ), pick as (
    select lp.recorded_at, lp.lat, lp.lon
    from span
    cross join generate_series(0, greatest(p_max_points, 2) - 2) g
    cross join lateral (
      select l.recorded_at, l.lat, l.lon from public.location_points l
      where l.trip_id = p_trip and l.recorded_at >= span.a + (span.z - span.a) * g / (greatest(p_max_points, 2) - 1)
      order by l.recorded_at limit 1) lp
    where span.a is not null
    union
    select l.recorded_at, l.lat, l.lon
    from span join public.location_points l on l.trip_id = p_trip and l.recorded_at = span.z
  )
  select coalesce(jsonb_agg(jsonb_build_array(pick.lat, pick.lon, pick.recorded_at) order by pick.recorded_at), '[]'::jsonb)
  from pick
$$;

create or replace function app.place_json(p_location uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('id', l.id, 'name', l.name, 'country', l.country_code, 'lat', l.lat, 'lon', l.lon)
  from public.locations l where l.id = p_location
$$;

create or replace function app.trip_route_json(p_trip uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  v_t public.trips;
  v_origin uuid;
  v_dest uuid;
  v_route uuid[];
  v_countries text[];
  v_items jsonb := '[]';
  v_used bigint[] := '{}';
  v_last numeric;
  v_next numeric;
  v_stops jsonb;
  v_active boolean;
  v_done boolean;
  v_to text;
  v_k numeric;
  v_x_cp uuid;
  v_x_arr timestamptz;
  v_x_left timestamptz;
  v_x_from text;
  v_x_to text;
  v_x_src text;
  v_m_id bigint;
  v_m_at timestamptz;
  r record;
  x record;
begin
  select * into v_t from public.trips where id = p_trip;
  if v_t.id is null then
    return null;
  end if;
  select o.origin_id, o.destination_id into v_origin, v_dest from public.orders o where o.id = v_t.order_id;
  v_route := app.order_route_checkpoints(v_t.order_id);
  v_countries := app.route_countries(v_t.order_id, v_route);
  v_active := v_t.status in ('in_transit', 'arrived');
  v_done := v_t.status in ('unloaded', 'disputed', 'closed');

  -- route checkpoints with what actually happened there
  for r in
    select c.*, u.n from unnest(v_route) with ordinality as u(id, n)
    join public.checkpoints c on c.id = u.id order by u.n
  loop
    v_to := app.route_to_side(r.country_a::text, r.country_b::text, v_countries);
    v_x_cp := null; v_x_arr := null; v_x_left := null; v_x_from := null; v_x_to := null; v_x_src := null;
    v_m_id := null; v_m_at := null;
    select tc.checkpoint_id, tc.arrived_at, tc.left_at, tc.from_country, tc.to_country, tc.source
      into v_x_cp, v_x_arr, v_x_left, v_x_from, v_x_to, v_x_src
    from app.trip_crossings(p_trip) tc where tc.checkpoint_id = r.id
    order by tc.arrived_at desc limit 1;
    if v_x_cp is null then
      -- old builds: a mark with the country only stands for the route checkpoint of that border
      select e.id, e.at into v_m_id, v_m_at from public.trip_events e
       where e.trip_id = p_trip and e.type = 'border' and e.checkpoint_id is null and e.country_code = v_to
         and not (e.id = any (v_used))
       order by e.at limit 1;
      if v_m_id is not null then
        v_used := v_used || v_m_id;
      end if;
    end if;
    v_items := v_items || jsonb_build_array(jsonb_build_object(
      'checkpoint_id', r.id, 'code', r.code, 'name', r.name, 'country_a', r.country_a, 'country_b', r.country_b,
      'lat', r.lat, 'lon', r.lon, 'on_route', true, '_k', r.n,
      'arrived_at', coalesce(v_x_arr, v_m_at),
      'left_at', case when v_x_cp is not null then v_x_left else v_m_at end,
      'from_country', coalesce(v_x_from,
                               case when v_to = r.country_a::text then r.country_b::text else r.country_a::text end),
      'to_country', coalesce(v_x_to, v_to),
      'source', coalesce(v_x_src, case when v_m_id is not null then 'driver' end),
      'hours', case when v_x_cp is not null then app.hours_between(v_x_arr, coalesce(v_x_left, now())) end,
      'avg_hours', app.checkpoint_avg_hours(r.id),
      'state', case when v_x_cp is not null and v_x_left is null and v_active then 'at'
                    when v_x_cp is not null or v_m_id is not null then 'passed' end));
  end loop;

  -- crossings off the route: in place of the route checkpoint of the same border the truck did not use
  -- (crossed at Zhibek Zholy instead of Yallama), otherwise after the route checkpoint passed before them
  for x in
    select tc.*, c.country_a::text as ca, c.country_b::text as cb
    from app.trip_crossings(p_trip) tc join public.checkpoints c on c.id = tc.checkpoint_id
    where not (tc.checkpoint_id = any (v_route)) order by tc.arrived_at
  loop
    v_k := null;
    select (i ->> '_k')::numeric into v_k
    from jsonb_array_elements(v_items) i
    where (i ->> 'on_route')::boolean and i ->> 'state' is null
      and array[i ->> 'country_a', i ->> 'country_b'] @> array[x.ca, x.cb]
    order by (i ->> '_k')::numeric limit 1;
    if v_k is not null then
      select coalesce(jsonb_agg(i order by ord), '[]'::jsonb) into v_items
      from jsonb_array_elements(v_items) with ordinality as e(i, ord)
      where not ((i ->> 'on_route')::boolean and (i ->> '_k')::numeric = v_k);
    else
      select coalesce(max((i ->> '_k')::numeric), 0) + 0.5 into v_k
      from jsonb_array_elements(v_items) i
      where (i ->> 'on_route')::boolean and i ->> 'arrived_at' is not null
        and (i ->> 'arrived_at')::timestamptz <= x.arrived_at;
    end if;
    v_items := v_items || (
      select jsonb_build_array(jsonb_build_object(
        'checkpoint_id', c.id, 'code', c.code, 'name', c.name, 'country_a', c.country_a, 'country_b', c.country_b,
        'lat', c.lat, 'lon', c.lon, 'on_route', false, '_k', v_k,
        'arrived_at', x.arrived_at, 'left_at', x.left_at, 'from_country', x.from_country, 'to_country', x.to_country,
        'source', x.source, 'hours', app.hours_between(x.arrived_at, coalesce(x.left_at, now())),
        'avg_hours', app.checkpoint_avg_hours(c.id),
        'state', case when x.left_at is null and v_active then 'at' else 'passed' end))
      from public.checkpoints c where c.id = x.checkpoint_id);
  end loop;

  select max((i ->> '_k')::numeric) into v_last
  from jsonb_array_elements(v_items) i where (i ->> 'on_route')::boolean and i ->> 'state' is not null;
  select min((i ->> '_k')::numeric) into v_next
  from jsonb_array_elements(v_items) i
  where (i ->> 'on_route')::boolean and i ->> 'state' is null and (i ->> '_k')::numeric > coalesce(v_last, 0);

  select coalesce(jsonb_agg(
           (s.i - '_k') || jsonb_build_object('state', coalesce(s.i ->> 'state',
             case when v_done then 'passed'
                  when v_t.status = 'cancelled' then 'ahead'
                  when (s.i ->> '_k')::numeric < coalesce(v_last, 0) then 'passed'
                  when (s.i ->> '_k')::numeric = v_next then 'next'
                  else 'ahead' end))
           order by (s.i ->> '_k')::numeric, (s.i ->> 'arrived_at')::timestamptz nulls last), '[]'::jsonb)
    into v_stops
  from jsonb_array_elements(v_items) as s(i);

  return jsonb_build_object(
    'trip_id', v_t.id, 'order_id', v_t.order_id, 'status', v_t.status,
    'client_stage', app.trip_stage(v_t.status, v_t.id),
    'origin', app.place_json(v_origin), 'destination', app.place_json(v_dest),
    'stops', v_stops,
    'current', case when v_t.last_lat is not null then jsonb_build_object(
                 'lat', v_t.last_lat, 'lon', v_t.last_lon, 'at', v_t.last_point_at,
                 'stale', app.trip_stale(v_t.status, v_t.last_point_at, v_t.updated_at),
                 'city', app.nearest_city(v_t.last_lat, v_t.last_lon)) end,
    'stale', app.trip_stale(v_t.status, v_t.last_point_at, v_t.updated_at),
    'eta', app.eta_now(v_t.eta_cache, v_t.status));
end $$;

-- p_driver: only that driver's trucks (a driver looking at an order); null = all trucks of the order
create or replace function app.order_route_json(p_order uuid, p_driver uuid default null) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  o record;
  v_route uuid[];
  v_countries text[];
begin
  select ord.id, ord.origin_id, ord.destination_id, ord.status into o from public.orders ord where ord.id = p_order;
  if o.id is null then
    return null;
  end if;
  v_route := app.order_route_checkpoints(p_order);
  v_countries := app.route_countries(p_order, v_route);

  return jsonb_build_object(
    'order_id', o.id, 'status', o.status, 'client_stage', app.client_order_stage(o.id),
    'origin', app.place_json(o.origin_id), 'destination', app.place_json(o.destination_id),
    'route_auto', not exists (select 1 from public.orders x where x.id = p_order and cardinality(x.checkpoint_ids) > 0),
    'stops', coalesce((
      select jsonb_agg(jsonb_build_object(
               'checkpoint_id', c.id, 'code', c.code, 'name', c.name, 'country_a', c.country_a, 'country_b', c.country_b,
               'lat', c.lat, 'lon', c.lon,
               'to_country', app.route_to_side(c.country_a::text, c.country_b::text, v_countries),
               'from_country', case when app.route_to_side(c.country_a::text, c.country_b::text, v_countries)
                                         = c.country_a::text then c.country_b else c.country_a end,
               'avg_hours', app.checkpoint_avg_hours(c.id)) order by u.n)
      from unnest(v_route) with ordinality as u(id, n) join public.checkpoints c on c.id = u.id), '[]'::jsonb),
    'trucks', coalesce((
      select jsonb_agg(jsonb_build_object(
               'trip_id', t.id, 'plate', tr.tractor_plate, 'status', t.status,
               'client_stage', app.trip_stage(t.status, t.id),
               'last_lat', t.last_lat, 'last_lon', t.last_lon, 'last_point_at', t.last_point_at,
               'stale', app.trip_stale(t.status, t.last_point_at, t.updated_at),
               'passed', (select count(*)::int from public.trip_events e where e.trip_id = t.id and e.type = 'border'),
               'at_checkpoint_id', (select b.checkpoint_id from public.border_crossings b
                                    where b.trip_id = t.id and b.left_at is null
                                      and t.status in ('in_transit', 'arrived')
                                    order by b.arrived_at desc limit 1),
               'city', app.nearest_city(t.last_lat, t.last_lon),
               'last_border', (select jsonb_build_object('country', lb ->> 'country', 'from_country', lb ->> 'from_country',
                                                         'checkpoint_name', lb -> 'checkpoint_name', 'at', lb ->> 'at')
                               from (select app.trip_last_border(t.id) as lb) z where z.lb is not null),
               'eta', app.eta_now(t.eta_cache, t.status))
             order by t.created_at)
      from public.trips t left join public.trucks tr on tr.id = t.truck_id
      where t.order_id = p_order and t.status <> 'cancelled'
        and (p_driver is null or t.driver_id = p_driver)), '[]'::jsonb));
end $$;

-- -----------------------------------------------------------------------------
-- Public API: route, schema, analytics
-- -----------------------------------------------------------------------------
create or replace function public.trip_route(p_trip uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  if not app.can_view_trip(p_trip) then perform app.fail('NOT_FOUND'); end if;
  return app.trip_route_json(p_trip);
end $$;

create or replace function public.order_route(p_order uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  if not app.can_view_order(p_order) then perform app.fail('NOT_FOUND'); end if;
  return app.order_route_json(p_order, case when app.current_role() = 'driver' then auth.uid() end);
end $$;

-- Dispatcher sets the route (empty array = automatic)
create or replace function public.staff_set_order_route(p_order uuid, p_checkpoints uuid[]) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_status public.order_status;
  v_ids uuid[];
begin
  perform app.require_role('dispatcher', 'admin');
  select o.status into v_status from public.orders o where o.id = p_order for update;
  if v_status is null then perform app.fail('NOT_FOUND'); end if;
  if v_status in ('completed', 'cancelled') then perform app.fail('ORDER_CLOSED'); end if;
  -- keep the given order, drop repeats
  v_ids := coalesce(array(select u.id from (select distinct on (x.id) x.id, x.n
                                            from unnest(coalesce(p_checkpoints, '{}')) with ordinality as x(id, n)
                                            where x.id is not null order by x.id, x.n) u order by u.n), '{}');
  if exists (select 1 from unnest(v_ids) i where not exists (select 1 from public.checkpoints c where c.id = i)) then
    perform app.fail('VALIDATION', 'checkpoint');
  end if;
  perform app.mark_rpc();
  update public.orders set checkpoint_ids = v_ids where id = p_order;
  perform app.unmark_rpc();
  perform app.audit('order', p_order::text, 'set_route', jsonb_build_object('checkpoint_ids', v_ids));
  -- another route, another ETA (M3)
  perform app.refresh_trip_eta(t.id) from public.trips t where t.order_id = p_order and t.status = 'in_transit';
end $$;

-- Admin: «Справочник КПП». p: {id?, code, name: {ru, kk, en, fa}, country_a, country_b, lat, lon, radius_km, active}
create or replace function public.staff_upsert_checkpoint(p jsonb) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  v_id uuid := app.try_uuid(p ->> 'id');
  v_old public.checkpoints;
  v_code text;
  v_name jsonb;
  v_a text;
  v_b text;
  v_lat double precision;
  v_lon double precision;
  v_radius numeric;
  v_active boolean;
begin
  perform app.require_role('admin');
  if p is null or jsonb_typeof(p) <> 'object' then perform app.fail('VALIDATION', 'checkpoint'); end if;
  if v_id is not null then
    select * into v_old from public.checkpoints c where c.id = v_id for update;
    if v_old.id is null then perform app.fail('NOT_FOUND'); end if;
  end if;

  v_code := lower(trim(coalesce(p ->> 'code', v_old.code)));
  v_name := case when p ? 'name' then p -> 'name' else v_old.name end;
  v_a := upper(trim(coalesce(p ->> 'country_a', v_old.country_a)));
  v_b := upper(trim(coalesce(p ->> 'country_b', v_old.country_b)));
  begin
    v_lat := coalesce((p ->> 'lat')::double precision, v_old.lat);
    v_lon := coalesce((p ->> 'lon')::double precision, v_old.lon);
    v_radius := coalesce((p ->> 'radius_km')::numeric, v_old.radius_km, 5);
    v_active := coalesce((p ->> 'active')::boolean, v_old.active, true);
  exception when others then
    perform app.fail('VALIDATION', 'number');
  end;

  if v_code is null or v_code !~ '^[a-z0-9_]+$' then perform app.fail('VALIDATION', 'code'); end if;
  if v_name is null or jsonb_typeof(v_name) <> 'object' or length(trim(coalesce(v_name ->> 'ru', ''))) = 0 then
    perform app.fail('VALIDATION', 'name');
  end if;
  v_name := jsonb_strip_nulls((select jsonb_object_agg(k, nullif(trim(v_name ->> k), ''))
                               from unnest(array['ru', 'kk', 'en', 'fa']) k));
  if v_a is null or v_b is null or v_a !~ '^[A-Z]{2}$' or v_b !~ '^[A-Z]{2}$' or v_a = v_b then
    perform app.fail('VALIDATION', 'country');
  end if;
  if v_lat is null or v_lon is null or v_lat not between -90 and 90 or v_lon not between -180 and 180 then
    perform app.fail('VALIDATION', 'coordinates');
  end if;
  if v_radius not between 0.5 and 30 then perform app.fail('VALIDATION', 'radius_km'); end if;

  perform app.mark_rpc();
  begin
    if v_id is null then
      insert into public.checkpoints (code, name, country_a, country_b, lat, lon, radius_km, active)
      values (v_code, v_name, v_a, v_b, v_lat, v_lon, v_radius, v_active)
      returning id into v_id;
    else
      update public.checkpoints
         set code = v_code, name = v_name, country_a = v_a, country_b = v_b, lat = v_lat, lon = v_lon,
             radius_km = v_radius, active = v_active
       where id = v_id;
    end if;
  exception when unique_violation then
    perform app.fail('VALIDATION', 'code');
  end;
  perform app.unmark_rpc();
  perform app.audit('checkpoint', v_id::text, case when v_old.id is null then 'insert' else 'update' end,
                    jsonb_build_object('old', to_jsonb(v_old), 'new', p));
  return v_id;
end $$;

create or replace function public.staff_set_checkpoint_active(p_id uuid, p_active boolean) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform app.require_role('admin');
  perform app.mark_rpc();
  update public.checkpoints set active = coalesce(p_active, true) where id = p_id;
  if not found then perform app.fail('NOT_FOUND'); end if;
  perform app.unmark_rpc();
  perform app.audit('checkpoint', p_id::text, case when p_active then 'activate' else 'deactivate' end);
end $$;

-- A-5, T-3: trucks standing at a checkpoint now
create or replace function public.staff_border_now()
returns table (
  trip_id uuid, order_id uuid, order_number bigint, plate text, driver_name text, status public.trip_status,
  checkpoint_id uuid, checkpoint_code text, checkpoint_name jsonb, country_a text, country_b text,
  from_country text, to_country text, arrived_at timestamptz, hours numeric, avg_hours numeric,
  last_lat double precision, last_lon double precision, last_point_at timestamptz
)
language plpgsql stable security definer set search_path = '' as $$
begin
  perform app.require_role('dispatcher', 'admin');
  return query
  select t.id, t.order_id, o.number, tr.tractor_plate, p.full_name, t.status,
         c.id, c.code, c.name, c.country_a::text, c.country_b::text,
         b.from_country::text, b.to_country::text, b.arrived_at,
         app.hours_between(b.arrived_at, now()), app.checkpoint_avg_hours(c.id),
         t.last_lat, t.last_lon, t.last_point_at
  from public.border_crossings b
  join public.trips t on t.id = b.trip_id
  join public.orders o on o.id = t.order_id
  join public.checkpoints c on c.id = b.checkpoint_id
  left join public.trucks tr on tr.id = t.truck_id
  left join public.profiles p on p.id = t.driver_id
  where b.left_at is null and t.status in ('in_transit', 'arrived')
  order by b.arrived_at;
end $$;

-- Average / longest wait per checkpoint (every role; no personal data; open_now only for staff, m8)
create or replace function public.checkpoint_stats(p_days int default 7)
returns table (
  checkpoint_id uuid, code text, name jsonb, country_a text, country_b text, lat double precision,
  lon double precision, radius_km numeric, active boolean, crossings int, avg_hours numeric, max_hours numeric,
  open_now int
)
language plpgsql stable security definer set search_path = '' as $$
declare
  v_staff boolean := app.is_staff();
begin
  if auth.uid() is null or app.current_role() is null then perform app.fail('NOT_ALLOWED'); end if;
  if p_days is null or p_days not between 1 and 365 then perform app.fail('VALIDATION', 'days'); end if;
  return query
  select c.id, c.code, c.name, c.country_a::text, c.country_b::text, c.lat, c.lon, c.radius_km, c.active,
         coalesce(s.n, 0)::int, s.avg_h, s.max_h,
         -- m8: trucks standing there now is fleet-wide information: staff only
         case when v_staff then
           (select count(*)::int from public.border_crossings b join public.trips t on t.id = b.trip_id
            where b.checkpoint_id = c.id and b.left_at is null and t.status in ('in_transit', 'arrived')) end
  from public.checkpoints c
  left join lateral (
    select count(*) as n,
           round(avg(extract(epoch from (b.left_at - b.arrived_at)) / 3600)::numeric, 1) as avg_h,
           round(max(extract(epoch from (b.left_at - b.arrived_at)) / 3600)::numeric, 1) as max_h
    from public.border_crossings b
    where b.checkpoint_id = c.id and b.left_at is not null and b.left_at > b.arrived_at
      and b.left_at > now() - make_interval(days => p_days)
  ) s on true
  order by c.active desc, c.country_a, c.country_b, c.code;
end $$;

-- T-10: border waits by week
create or replace function public.staff_border_analytics(p_weeks int default 8)
returns table (
  week date, checkpoint_id uuid, code text, name jsonb, crossings int, avg_hours numeric, median_hours numeric,
  max_hours numeric
)
language plpgsql stable security definer set search_path = '' as $$
begin
  perform app.require_role('dispatcher', 'admin');
  if p_weeks is null or p_weeks not between 1 and 104 then perform app.fail('VALIDATION', 'weeks'); end if;
  return query
  select date_trunc('week', b.left_at)::date, c.id, c.code, c.name, count(*)::int,
         round(avg(x.h), 1), round(percentile_cont(0.5) within group (order by x.h)::numeric, 1), round(max(x.h), 1)
  from public.border_crossings b
  join public.checkpoints c on c.id = b.checkpoint_id
  cross join lateral (select (extract(epoch from (b.left_at - b.arrived_at)) / 3600)::numeric as h) x
  where b.left_at is not null and b.left_at > b.arrived_at
    and b.left_at >= date_trunc('week', now()) - make_interval(weeks => p_weeks - 1)
  group by 1, c.id, c.code, c.name
  order by 1, c.code;
end $$;

-- T-10: trip durations by route (loading place -> unloading place) and week of unloading
create or replace function public.staff_route_analytics(p_weeks int default 8)
returns table (
  week date, origin_id uuid, origin_name jsonb, destination_id uuid, destination_name jsonb, trips int,
  avg_days numeric, min_days numeric, max_days numeric, avg_border_hours numeric
)
language plpgsql stable security definer set search_path = '' as $$
begin
  perform app.require_role('dispatcher', 'admin');
  if p_weeks is null or p_weeks not between 1 and 104 then perform app.fail('VALIDATION', 'weeks'); end if;
  return query
  select date_trunc('week', t.unloaded_at)::date, lo.id, lo.name, ld.id, ld.name, count(*)::int,
         round(avg(x.d), 1), round(min(x.d), 1), round(max(x.d), 1), round(avg(x.bh), 1)
  from public.trips t
  join public.orders o on o.id = t.order_id
  join public.locations lo on lo.id = o.origin_id
  join public.locations ld on ld.id = o.destination_id
  cross join lateral (
    select (extract(epoch from (t.unloaded_at - t.loaded_at)) / 86400)::numeric as d,
           (select coalesce(sum(extract(epoch from (b.left_at - b.arrived_at)) / 3600), 0)::numeric
            from public.border_crossings b where b.trip_id = t.id and b.left_at is not null) as bh
  ) x
  where t.unloaded_at is not null and t.loaded_at is not null and t.unloaded_at > t.loaded_at
    and t.status in ('unloaded', 'disputed', 'closed')
    and t.unloaded_at >= date_trunc('week', now()) - make_interval(weeks => p_weeks - 1)
  group by 1, lo.id, lo.name, ld.id, ld.name
  order by 1, lo.id, ld.id;
end $$;

-- -----------------------------------------------------------------------------
-- T-6: tracking link without login
-- -----------------------------------------------------------------------------
create or replace function public.create_tracking_link(p_order uuid) returns text
language plpgsql security definer set search_path = '' as $$
declare
  v_status public.order_status;
  v_token text;
begin
  if auth.uid() is null or not (app.is_staff() or app.owns_order(p_order)) then
    perform app.fail('NOT_FOUND');
  end if;
  select o.status into v_status from public.orders o where o.id = p_order for update;
  if v_status is null then perform app.fail('NOT_FOUND'); end if;
  if v_status = 'cancelled' then perform app.fail('ORDER_CLOSED'); end if;

  select l.token into v_token from public.tracking_links l
   where l.order_id = p_order and l.revoked_at is null order by l.created_at desc limit 1;
  if v_token is not null then
    return v_token;
  end if;
  -- 24 URL-safe characters (144 random bits)
  v_token := translate(encode(extensions.gen_random_bytes(18), 'base64'), '+/', '-_');
  insert into public.tracking_links (token, order_id, created_by) values (v_token, p_order, auth.uid());
  perform app.audit('order', p_order::text, 'tracking_link_created');
  return v_token;
end $$;

create or replace function public.revoke_tracking_link(p_token text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_order uuid;
begin
  select l.order_id into v_order from public.tracking_links l where l.token = p_token;
  if v_order is null or auth.uid() is null or not (app.is_staff() or app.owns_order(v_order)) then
    perform app.fail('NOT_FOUND');
  end if;
  update public.tracking_links set revoked_at = coalesce(revoked_at, now()) where token = p_token;
  perform app.audit('order', v_order::text, 'tracking_link_revoked');
end $$;

-- Public page /t/:token (anon). Order number, route, schema, trucks (plate, status, stage, position, town,
-- borders), track (<= 300 sampled points per truck), ETA. Never: money, deposit, phones, driver or client names,
-- documents, media.
create or replace function public.public_tracking(p_token text) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  v_link public.tracking_links;
  o record;
  v_route jsonb;
  v_last_done timestamptz;
begin
  select * into v_link from public.tracking_links l where l.token = p_token;
  if v_link.token is null or v_link.revoked_at is not null then perform app.fail('LINK_INVALID'); end if;

  select ord.id, ord.number, ord.status, ord.loading_at, ord.cargo_kind, ord.unit, ord.cargo_name,
         ord.origin_id, ord.destination_id
    into o from public.orders ord where ord.id = v_link.order_id;
  if o.id is null then perform app.fail('LINK_INVALID'); end if;
  if o.status = 'cancelled' then perform app.fail('LINK_EXPIRED'); end if;
  -- M4: every trip (cancelled ones aside) finished more than 7 days ago: delivered (unloaded, disputed — from
  -- the unloading time) or closed (from closing). Only cancelled trips: the order is still looking for trucks.
  if exists (select 1 from public.trips t where t.order_id = o.id and t.status <> 'cancelled')
     and not exists (select 1 from public.trips t where t.order_id = o.id
                     and t.status not in ('unloaded', 'disputed', 'closed', 'cancelled')) then
    select max(case t.status when 'closed' then coalesce(t.closed_at, t.unloaded_at, t.updated_at)
                             else coalesce(t.unloaded_at, t.updated_at) end) into v_last_done
    from public.trips t where t.order_id = o.id and t.status <> 'cancelled';
    if v_last_done < now() - interval '7 days' then perform app.fail('LINK_EXPIRED'); end if;
  end if;

  v_route := app.order_route_json(o.id, null);
  return jsonb_build_object(
    'order', jsonb_build_object(
      'number', o.number, 'status', o.status, 'client_stage', app.client_order_stage(o.id),
      'loading_at', o.loading_at, 'cargo_kind', o.cargo_kind, 'unit', o.unit, 'cargo_name', o.cargo_name,
      'quantity', trim_scale(app.order_quantity(o.id)), 'cars_count', app.order_cars_count(o.id),
      'origin', app.place_json(o.origin_id), 'destination', app.place_json(o.destination_id)),
    'origin', v_route -> 'origin',
    'destination', v_route -> 'destination',
    'stops', v_route -> 'stops',
    'trucks', coalesce((
      select jsonb_agg(tk || jsonb_build_object(
               'borders', coalesce((
                 select jsonb_agg(jsonb_build_object(
                          'checkpoint_id', c.id, 'name', c.name, 'from_country', tc.from_country,
                          'to_country', tc.to_country, 'arrived_at', tc.arrived_at, 'left_at', tc.left_at,
                          'hours', app.hours_between(tc.arrived_at, coalesce(tc.left_at, now())))
                          order by tc.arrived_at)
                 from app.trip_crossings((tk ->> 'trip_id')::uuid) tc
                 join public.checkpoints c on c.id = tc.checkpoint_id), '[]'::jsonb),
               'track', app.track_points((tk ->> 'trip_id')::uuid, 300)))
      from jsonb_array_elements(v_route -> 'trucks') tk), '[]'::jsonb),
    'eta', (select max((tk -> 'eta' ->> 'to')::timestamptz) from jsonb_array_elements(v_route -> 'trucks') tk),
    'generated_at', now());
end $$;

-- -----------------------------------------------------------------------------
-- Views: new columns appended at the end (old columns keep their order and types)
-- -----------------------------------------------------------------------------
create or replace view public.v_trips with (security_invoker = true) as
select t.id, t.order_id, t.booking_id, t.driver_id, t.truck_id, trim_scale(t.capacity) as capacity, t.status,
       t.client_decision, t.client_comment, t.decided_at, t.decided_by, t.dispute_resolution, t.closed_at, t.closed_by,
       t.cancel_reason, t.loaded_at, t.unloaded_at, t.last_lat, t.last_lon, t.last_point_at, t.last_battery,
       t.created_at, t.updated_at,
       trim_scale(t.planned_qty) as planned_qty, trim_scale(t.loaded_qty) as loaded_qty, t.seal_no, t.waybill_required,
       o.number as order_number, o.client_id, o.loading_at, o.currency,
       o.origin_id, o.destination_id, o.transit_countries,
       o.cargo_kind, o.unit, o.cargo_name, o.dangerous, o.temp_min, o.temp_max,
       lo.name as origin_name, ld.name as destination_name,
       app.trip_driver_name(t.id) as driver_name, app.trip_driver_phone(t.id) as driver_phone,
       tr.tractor_plate, tr.trailer_plate, tr.model as truck_model,
       tr.body_type_id, bt.code as body_code, bt.name as body_name,
       (select count(*) from public.cars c where c.trip_id = t.id)::int as cars_count,
       case when app.is_staff() or t.driver_id = auth.uid() then app.trip_rate(t.id) end as rate,
       app.queue_no(t.booking_id) as queue_no,
       app.trip_gps_suspect_at(t.id) as gps_suspect_at,
       app.trip_gps_suspect_reason(t.id) as gps_suspect_reason,
       -- tracking (T-4, K-1, K-5, G-2)
       app.trip_stage(t.status, t.id) as client_stage,
       app.nearest_city(t.last_lat, t.last_lon) as near_city,
       app.trip_at_checkpoint(t.id) as at_checkpoint,
       app.trip_last_border(t.id) as last_border,
       app.trip_stale(t.status, t.last_point_at, t.updated_at) as stale,
       (app.eta_now(t.eta_cache, t.status) ->> 'from')::timestamptz as eta_from,
       (app.eta_now(t.eta_cache, t.status) ->> 'to')::timestamptz as eta_to
from public.trips t
join public.orders o on o.id = t.order_id
join public.locations lo on lo.id = o.origin_id
join public.locations ld on ld.id = o.destination_id
left join public.trucks tr on tr.id = t.truck_id
left join public.body_types bt on bt.id = tr.body_type_id;

create or replace view public.v_orders as
 SELECT o.id,
    o.number,
    o.client_id,
    o.origin_id,
    o.destination_id,
    o.transit_countries,
    o.loading_at,
        CASE
            WHEN app.is_staff() OR app."current_role"() = 'driver'::user_role AND app.prices_enabled() THEN o.rate_per_unit
            ELSE NULL::numeric
        END AS rate_per_unit,
        CASE
            WHEN app.is_staff() OR app."current_role"() = 'driver'::user_role AND app.prices_enabled() THEN o.rate_per_unit
            ELSE NULL::numeric
        END AS rate_per_car,
        CASE
            WHEN app.is_staff() OR app."current_role"() = 'driver'::user_role THEN o.deposit_amount
            ELSE NULL::numeric
        END AS deposit_amount,
    o.currency,
    o.status,
        CASE
            WHEN app.is_staff() THEN o.notes
            ELSE NULL::text
        END AS notes,
    o.created_by,
    o.created_at,
    o.updated_at,
    o.published_at,
    o.cancelled_at,
    o.cancel_reason,
    o.rescheduled_at,
    o.manual_distribution,
    o.cargo_kind,
    o.unit,
    o.cargo_name,
    o.cargo_weight_t,
    o.cargo_volume_m3,
    o.dangerous,
    o.temp_min,
    o.temp_max,
    o.body_type_ids,
    lo.name AS origin_name,
    lo.country_code AS origin_country,
    ld.name AS destination_name,
    ld.country_code AS destination_country,
        CASE
            WHEN app.is_staff() OR o.client_id = app.current_client_id() THEN c.company_name
            ELSE NULL::text
        END AS client_name,
    app.order_cars_count(o.id) AS cars_count,
    trim_scale(app.order_quantity(o.id)) AS quantity,
    app.order_free_capacity(o.id) AS free_capacity,
    app.order_qty_moving(o.id) AS qty_moving,
    (( SELECT count(*) AS count
           FROM trips t
          WHERE t.order_id = o.id AND t.status <> 'cancelled'::trip_status))::integer AS trips_count,
    (( SELECT count(*) AS count
           FROM trips t
          WHERE t.order_id = o.id AND (t.status = ANY (ARRAY['in_transit'::trip_status, 'arrived'::trip_status, 'unloaded'::trip_status, 'disputed'::trip_status, 'closed'::trip_status]))))::integer AS trips_moving,
    (( SELECT count(*) AS count
           FROM trips t
          WHERE t.order_id = o.id AND t.status = 'closed'::trip_status))::integer AS trips_closed,
        CASE
            WHEN app.is_staff() THEN (( SELECT count(*) AS count
               FROM bookings b
              WHERE b.order_id = o.id AND b.status = 'on_review'::booking_status))::integer
            ELSE NULL::integer
        END AS receipts_pending,
    (( SELECT count(*) AS count
           FROM bookings b
          WHERE b.order_id = o.id AND b.status = 'reserve'::booking_status))::integer AS reserve_count,
        CASE WHEN app.is_staff() THEN o.manager_id END AS manager_id,
        CASE WHEN app.is_staff() THEN mp.full_name END AS manager_name,
    -- tracking (G-2, K-4)
    app.client_order_stage(o.id) AS client_stage,
    (( SELECT count(*) AS count
           FROM trips t
          WHERE t.order_id = o.id AND (t.status = ANY (ARRAY['unloaded'::trip_status, 'disputed'::trip_status, 'closed'::trip_status]))))::integer AS trips_delivered,
    o.checkpoint_ids
   FROM orders o
     JOIN locations lo ON lo.id = o.origin_id
     JOIN locations ld ON ld.id = o.destination_id
     LEFT JOIN clients c ON c.id = o.client_id
     LEFT JOIN profiles mp ON mp.id = o.manager_id
  WHERE app.can_view_order(o.id);

-- -----------------------------------------------------------------------------
-- Grants
-- -----------------------------------------------------------------------------
revoke execute on function
  public.trip_route(uuid), public.order_route(uuid), public.staff_set_order_route(uuid, uuid[]),
  public.staff_upsert_checkpoint(jsonb), public.staff_set_checkpoint_active(uuid, boolean),
  public.staff_border_now(), public.checkpoint_stats(int), public.staff_border_analytics(int),
  public.staff_route_analytics(int), public.create_tracking_link(uuid), public.revoke_tracking_link(text),
  public.public_tracking(text),
  public.driver_log_border(uuid, text, timestamptz, double precision, double precision, uuid),
  public.ingest_locations(uuid, jsonb)
  from public, anon;
grant execute on function
  public.trip_route(uuid), public.order_route(uuid), public.staff_set_order_route(uuid, uuid[]),
  public.staff_upsert_checkpoint(jsonb), public.staff_set_checkpoint_active(uuid, boolean),
  public.staff_border_now(), public.checkpoint_stats(int), public.staff_border_analytics(int),
  public.staff_route_analytics(int), public.create_tracking_link(uuid), public.revoke_tracking_link(text),
  public.public_tracking(text),
  public.driver_log_border(uuid, text, timestamptz, double precision, double precision, uuid),
  public.ingest_locations(uuid, jsonb)
  to authenticated, service_role;
grant execute on function public.public_tracking(text) to anon;

-- helpers read by views (security_invoker) and other functions
grant execute on function
  app.setting_flag(text, boolean), app.distance_km(double precision, double precision, double precision, double precision),
  app.nearest_city(double precision, double precision), app.country_chain(text, text[], text),
  app.order_route_checkpoints(uuid), app.route_countries(uuid, uuid[]), app.route_to_side(text, text, text[]),
  app.checkpoint_avg_hours(uuid, int), app.hours_between(timestamptz, timestamptz), app.checkpoint_suffix(jsonb),
  app.trip_stage(public.trip_status, uuid), app.client_trip_stage(uuid), app.client_order_stage(uuid),
  app.trip_stale(public.trip_status, timestamptz, timestamptz), app.trip_at_checkpoint(uuid),
  app.trip_last_border(uuid), app.trip_crossings(uuid), app.trip_eta(uuid), app.place_json(uuid),
  app.eta_now(jsonb, public.trip_status)
  to authenticated, service_role;

-- internal: writes or unfiltered reads, only through the RPCs above
revoke execute on function
  app.process_geofence(uuid, jsonb), app.close_crossing(uuid, timestamptz, double precision, double precision, text, uuid),
  app.crossing_direction(uuid, uuid, timestamptz, text[]), app.border_params(uuid, text, text, uuid),
  app.track_points(uuid, int), app.trip_route_json(uuid), app.order_route_json(uuid, uuid),
  app.close_open_crossings(uuid, public.trip_status),
  app.trip_eta_calc(uuid, double precision, double precision, timestamptz), app.refresh_trip_eta(uuid),
  app.trips_eta_on_status(), app.trips_close_crossings(), app.settings_refresh_eta()
  from public, anon, authenticated;
grant execute on function
  app.process_geofence(uuid, jsonb), app.close_crossing(uuid, timestamptz, double precision, double precision, text, uuid),
  app.crossing_direction(uuid, uuid, timestamptz, text[]), app.border_params(uuid, text, text, uuid),
  app.track_points(uuid, int), app.trip_route_json(uuid), app.order_route_json(uuid, uuid),
  app.close_open_crossings(uuid, public.trip_status),
  app.trip_eta_calc(uuid, double precision, double precision, timestamptz), app.refresh_trip_eta(uuid)
  to service_role;

-- -----------------------------------------------------------------------------
-- One arrival time. public.trip_eta (20261213000300_review_ux, straight line × 1.25) now returns the
-- border-aware estimate above; the signature and the fields an old build reads (eta, km_left, kmh) stay.
-- -----------------------------------------------------------------------------
create or replace function public.trip_eta(p_trip uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  v_t public.trips;
  v_eta jsonb;
begin
  if not app.can_view_trip(p_trip) then perform app.fail('NOT_FOUND'); end if;
  select * into v_t from public.trips where id = p_trip;
  if v_t.status <> 'in_transit' or v_t.last_lat is null then return null; end if;
  v_eta := app.eta_now(coalesce(v_t.eta_cache, app.trip_eta(p_trip)), v_t.status);
  if v_eta is null then return null; end if;
  return v_eta || jsonb_build_object(
    'eta', v_eta -> 'to',
    'km_left', v_eta -> 'km',
    'kmh', app.setting_num('eta_avg_kmh', 45));
end $$;
revoke execute on function public.trip_eta(uuid) from public, anon;
grant execute on function public.trip_eta(uuid) to authenticated, service_role;
