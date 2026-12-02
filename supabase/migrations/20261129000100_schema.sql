-- =============================================================================
-- Avtovoz MVP — base schema
-- Terms follow docs/TZ.md (section 2 "Глоссарий", section 8 "Модель данных").
-- =============================================================================

create extension if not exists pg_cron;
create extension if not exists pg_net with schema extensions;

-- Internal helpers live in schema `app` (NOT exposed through the API).
create schema if not exists app;
grant usage on schema app to authenticated, service_role;

-- -----------------------------------------------------------------------------
-- Enums
-- -----------------------------------------------------------------------------
create type public.user_role as enum ('driver', 'client', 'dispatcher', 'admin');
create type public.user_status as enum ('active', 'blocked');
create type public.verification_status as enum ('incomplete', 'pending', 'rejected', 'expired', 'verified');
create type public.doc_applies_to as enum ('driver', 'truck');
create type public.doc_status as enum ('pending', 'approved', 'rejected');
create type public.order_status as enum ('draft', 'published', 'staffed', 'in_progress', 'completed', 'cancelled');
create type public.booking_status as enum (
  'hold',                 -- место забронировано на N минут, ждём чек
  'on_review',            -- чек загружен, номер в очереди зафиксирован
  'confirmed',            -- диспетчер подтвердил залог
  'completed',            -- рейс закрыт
  'rejected',             -- чек отклонён
  'expired',              -- бронь истекла без чека
  'cancelled_by_driver',
  'cancelled_by_company',
  'no_show',
  'reserve',              -- лист ожидания (бесплатно)
  'reserve_offered',      -- резервисту предложено место, идёт таймер
  'offer_expired',        -- резервист не успел
  'reserve_left'          -- вышел из резерва / резерв снят
);
create type public.deposit_status as enum ('pending', 'confirmed', 'to_refund', 'refunded', 'forfeited', 'settled', 'rejected');
create type public.trip_status as enum (
  'formed', 'to_loading', 'at_loading', 'in_transit', 'arrived', 'unloaded', 'disputed', 'closed', 'cancelled'
);
create type public.media_kind as enum ('loading_video', 'unloading_video', 'dispute_photo');
create type public.payout_status as enum ('to_pay', 'paid');

-- -----------------------------------------------------------------------------
-- Generic helpers
-- -----------------------------------------------------------------------------
create or replace function app.touch_updated_at() returns trigger
language plpgsql as $$
begin
  new.updated_at := now();
  return new;
end $$;

-- -----------------------------------------------------------------------------
-- Settings (visible to every signed-in user) and server-only config
-- -----------------------------------------------------------------------------
create table public.settings (
  key        text primary key,
  value      jsonb not null,
  updated_at timestamptz not null default now()
);

create table app.config (
  key   text primary key,
  value text not null
);

create or replace function app.setting_num(p_key text, p_default numeric) returns numeric
language sql stable security definer set search_path = '' as $$
  select coalesce((select (s.value #>> '{}')::numeric from public.settings s where s.key = p_key), p_default)
$$;

-- -----------------------------------------------------------------------------
-- Clients, profiles, invitations
-- -----------------------------------------------------------------------------
create table public.clients (
  id           uuid primary key default gen_random_uuid(),
  company_name text not null check (length(trim(company_name)) > 0),
  contact_name text,
  phone        text not null,
  language     text not null default 'ru' check (language in ('ru', 'kk', 'en', 'fa')),
  notes        text,
  created_by   uuid,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);

create table public.profiles (
  id             uuid primary key references auth.users (id) on delete cascade,
  role           public.user_role not null,
  phone          text not null unique,
  full_name      text,
  language       text not null default 'ru' check (language in ('ru', 'kk', 'en', 'fa')),
  status         public.user_status not null default 'active',
  blocked_reason text,
  client_id      uuid references public.clients (id),
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  constraint client_role_has_client check (role <> 'client' or client_id is not null)
);
create index profiles_client_idx on public.profiles (client_id) where client_id is not null;

-- Staff and clients are created by invitation (phone). Drivers sign up by themselves.
create table public.invitations (
  id          uuid primary key default gen_random_uuid(),
  phone       text not null check (phone ~ '^[0-9]{10,15}$'),
  role        public.user_role not null check (role <> 'driver'),
  full_name   text,
  client_id   uuid references public.clients (id) on delete cascade,
  created_by  uuid,
  created_at  timestamptz not null default now(),
  accepted_at timestamptz,
  accepted_by uuid,
  constraint client_invite_has_client check (role <> 'client' or client_id is not null)
);
create unique index invitations_open_phone_uniq on public.invitations (phone) where accepted_at is null;

-- -----------------------------------------------------------------------------
-- Drivers, trucks, documents
-- -----------------------------------------------------------------------------
create table public.driver_profiles (
  driver_id           uuid primary key references public.profiles (id) on delete cascade,
  citizenship         text,
  extra_contact       text,
  verification_status public.verification_status not null default 'incomplete',
  verified_at         timestamptz,
  offer_accepted_at   timestamptz,
  pd_consent_at       timestamptz,
  updated_at          timestamptz not null default now()
);

create table public.trucks (
  id            uuid primary key default gen_random_uuid(),
  driver_id     uuid not null unique references public.profiles (id) on delete cascade,
  tractor_plate text not null check (length(trim(tractor_plate)) > 0),
  trailer_plate text not null check (length(trim(trailer_plate)) > 0),
  model         text,
  capacity_cars smallint not null check (capacity_cars between 1 and 12),
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);

create table public.document_types (
  id         uuid primary key default gen_random_uuid(),
  code       text not null unique,
  name       jsonb not null check (name ? 'ru'),
  applies_to public.doc_applies_to not null,
  required   boolean not null default true,
  has_expiry boolean not null default false,
  pages      smallint not null default 1 check (pages between 1 and 10),
  sort       int not null default 100,
  active     boolean not null default true,
  created_at timestamptz not null default now()
);

create table public.driver_documents (
  id                 uuid primary key default gen_random_uuid(),
  driver_id          uuid not null references public.profiles (id) on delete cascade,
  type_id            uuid not null references public.document_types (id),
  files              text[] not null check (cardinality(files) between 1 and 10),
  expires_at         date,
  status             public.doc_status not null default 'pending',
  reject_reason      text,
  reviewed_by        uuid references public.profiles (id),
  reviewed_at        timestamptz,
  expiry_notified_at timestamptz,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  unique (driver_id, type_id)
);
create index driver_documents_pending_idx on public.driver_documents (status) where status = 'pending';

-- -----------------------------------------------------------------------------
-- Locations dictionary
-- -----------------------------------------------------------------------------
create table public.locations (
  id           uuid primary key default gen_random_uuid(),
  name         jsonb not null check (name ? 'ru'),
  country_code char(2) not null,
  lat          double precision not null check (lat between -90 and 90),
  lon          double precision not null check (lon between -180 and 180),
  active       boolean not null default true,
  created_at   timestamptz not null default now()
);

-- -----------------------------------------------------------------------------
-- Orders, bookings, trips, cars
-- -----------------------------------------------------------------------------
create table public.orders (
  id                uuid primary key default gen_random_uuid(),
  number            bigint generated always as identity (start with 1001) unique,
  client_id         uuid not null references public.clients (id),
  origin_id         uuid not null references public.locations (id),
  destination_id    uuid not null references public.locations (id),
  transit_countries text[] not null default '{}',
  loading_at        timestamptz not null,
  rate_per_car      numeric(14, 2) not null default 0 check (rate_per_car >= 0),
  deposit_amount    numeric(14, 2) not null default app.setting_num('deposit_default', 5000) check (deposit_amount >= 0),
  currency          text not null default 'KZT',
  status            public.order_status not null default 'draft',
  notes             text,
  created_by        uuid references public.profiles (id),
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now(),
  published_at      timestamptz,
  cancelled_at      timestamptz,
  cancel_reason     text,
  rescheduled_at    timestamptz,
  -- BR-24: after the first manual car move the order switches to manual distribution
  -- (auto only fills free places, never takes cars away from trucks)
  manual_distribution boolean not null default false,
  constraint origin_ne_destination check (origin_id <> destination_id)
);
create index orders_status_idx on public.orders (status, loading_at);
create index orders_client_idx on public.orders (client_id);

create table public.bookings (
  id                  uuid primary key default gen_random_uuid(),
  order_id            uuid not null references public.orders (id) on delete cascade,
  driver_id           uuid not null references public.profiles (id),
  truck_id            uuid references public.trucks (id) on delete set null,
  capacity            smallint not null check (capacity between 1 and 12),
  status              public.booking_status not null,
  hold_expires_at     timestamptz,
  offer_expires_at    timestamptz,
  receipt_path        text,
  receipt_uploaded_at timestamptz,
  queue_sort          double precision,
  reserve_sort        timestamptz,
  reviewed_by         uuid references public.profiles (id),
  reviewed_at         timestamptz,
  reject_reason       text,
  free_cancel         boolean not null default false,
  cancelled_at        timestamptz,
  cancel_reason       text,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now()
);
-- BR-14: one active booking/trip (or reserve entry) per driver.
create unique index bookings_one_active_per_driver on public.bookings (driver_id)
  where status in ('hold', 'on_review', 'confirmed', 'reserve', 'reserve_offered');
create index bookings_order_idx on public.bookings (order_id, status);

create table public.deposits (
  id          uuid primary key default gen_random_uuid(),
  booking_id  uuid not null unique references public.bookings (id) on delete cascade,
  order_id    uuid not null references public.orders (id) on delete cascade,
  driver_id   uuid not null references public.profiles (id),
  amount      numeric(14, 2) not null check (amount >= 0),
  status      public.deposit_status not null default 'pending',
  refunded_at timestamptz,
  refunded_by uuid references public.profiles (id),
  comment     text,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);
create index deposits_status_idx on public.deposits (status);

create table public.trips (
  id                 uuid primary key default gen_random_uuid(),
  order_id           uuid not null references public.orders (id) on delete cascade,
  booking_id         uuid not null unique references public.bookings (id) on delete cascade,
  driver_id          uuid not null references public.profiles (id),
  truck_id           uuid references public.trucks (id) on delete set null,
  capacity           smallint not null,
  status             public.trip_status not null default 'formed',
  rate_override      numeric(14, 2) check (rate_override >= 0),
  client_decision    text check (client_decision in ('accepted', 'rejected')),
  client_comment     text,
  decided_at         timestamptz,
  decided_by         uuid references public.profiles (id),
  dispute_resolution text,
  closed_at          timestamptz,
  closed_by          uuid references public.profiles (id),
  cancel_reason      text,
  loaded_at          timestamptz,
  unloaded_at        timestamptz,
  last_lat           double precision,
  last_lon           double precision,
  last_point_at      timestamptz,
  last_battery       smallint,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now()
);
create index trips_order_idx on public.trips (order_id);
create index trips_driver_idx on public.trips (driver_id, status);
create index trips_active_idx on public.trips (status) where status in ('to_loading', 'at_loading', 'in_transit', 'arrived');

create table public.cars (
  id         uuid primary key default gen_random_uuid(),
  order_id   uuid not null references public.orders (id) on delete cascade,
  seq        int not null,
  vin        text not null check (vin ~ '^[A-HJ-NPR-Z0-9]{17}$'),
  make       text,
  model      text,
  year       smallint check (year between 1950 and 2100),
  color      text,
  notes      text,
  trip_id    uuid references public.trips (id) on delete set null,
  pinned     boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (order_id, vin)
);
create index cars_trip_idx on public.cars (trip_id);
create index cars_order_idx on public.cars (order_id, seq);

create table public.car_documents (
  id           uuid primary key default gen_random_uuid(),
  car_id       uuid not null references public.cars (id) on delete cascade,
  title        text,
  storage_path text not null unique,
  created_by   uuid references public.profiles (id),
  created_at   timestamptz not null default now()
);
create index car_documents_car_idx on public.car_documents (car_id);

-- -----------------------------------------------------------------------------
-- Trip timeline, media, GPS track, payouts
-- -----------------------------------------------------------------------------
create table public.trip_events (
  id           bigint generated always as identity primary key,
  trip_id      uuid not null references public.trips (id) on delete cascade,
  type         text not null check (type in ('status', 'border', 'manual', 'note')),
  status       public.trip_status,
  country_code char(2),
  at           timestamptz not null,
  lat          double precision,
  lon          double precision,
  by_user      uuid references public.profiles (id),
  note         text,
  created_at   timestamptz not null default now()
);
-- Offline clients retry: identical events are ignored.
create unique index trip_events_dedupe on public.trip_events (trip_id, type, status, country_code, at) nulls not distinct;
create index trip_events_trip_idx on public.trip_events (trip_id, at);

create table public.trip_media (
  id           uuid primary key default gen_random_uuid(),
  trip_id      uuid not null references public.trips (id) on delete cascade,
  kind         public.media_kind not null,
  storage_path text not null unique,
  recorded_at  timestamptz not null,
  lat          double precision,
  lon          double precision,
  duration_s   numeric(5, 2),
  size_bytes   bigint,
  uploaded_by  uuid references public.profiles (id),
  created_at   timestamptz not null default now()
);
create index trip_media_trip_idx on public.trip_media (trip_id, kind);

create table public.location_points (
  id          bigint generated always as identity primary key,
  trip_id     uuid not null references public.trips (id) on delete cascade,
  recorded_at timestamptz not null,
  lat         double precision not null check (lat between -90 and 90),
  lon         double precision not null check (lon between -180 and 180),
  accuracy    real,
  speed       real,
  heading     real,
  battery     smallint,
  received_at timestamptz not null default now(),
  unique (trip_id, recorded_at)
);

create table public.payouts (
  id             uuid primary key default gen_random_uuid(),
  trip_id        uuid not null unique references public.trips (id) on delete cascade,
  driver_id      uuid not null references public.profiles (id),
  rate_amount    numeric(14, 2) not null,
  deposit_amount numeric(14, 2) not null default 0,
  total          numeric(14, 2) generated always as (rate_amount + deposit_amount) stored,
  status         public.payout_status not null default 'to_pay',
  paid_at        timestamptz,
  paid_by        uuid references public.profiles (id),
  comment        text,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now()
);

-- -----------------------------------------------------------------------------
-- Notifications, device tokens, audit, dev SMS outbox
-- -----------------------------------------------------------------------------
create table public.notifications (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid not null references public.profiles (id) on delete cascade,
  type         text not null,
  params       jsonb not null default '{}',
  created_at   timestamptz not null default now(),
  read_at      timestamptz,
  push_sent_at timestamptz
);
create index notifications_user_idx on public.notifications (user_id, created_at desc);

create table public.device_tokens (
  token      text primary key,
  user_id    uuid not null references public.profiles (id) on delete cascade,
  platform   text not null check (platform in ('android', 'ios', 'web')),
  updated_at timestamptz not null default now()
);
create index device_tokens_user_idx on public.device_tokens (user_id);

create table public.audit_log (
  id        bigint generated always as identity primary key,
  actor_id  uuid,
  entity    text not null,
  entity_id text,
  action    text not null,
  details   jsonb not null default '{}',
  at        timestamptz not null default now()
);
create index audit_log_entity_idx on public.audit_log (entity, entity_id);
create index audit_log_at_idx on public.audit_log (at desc);

create table public.dev_sms_outbox (
  id         bigint generated always as identity primary key,
  phone      text not null,
  otp        text not null,
  created_at timestamptz not null default now()
);

-- -----------------------------------------------------------------------------
-- updated_at triggers
-- -----------------------------------------------------------------------------
do $$
declare t text;
begin
  foreach t in array array['clients', 'profiles', 'driver_profiles', 'trucks', 'driver_documents', 'orders',
                           'bookings', 'deposits', 'trips', 'cars', 'payouts']
  loop
    execute format('create trigger touch_updated_at before update on public.%I
                    for each row execute function app.touch_updated_at()', t);
  end loop;
end $$;
