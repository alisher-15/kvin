-- backward_compatible: true
-- New column with a default, new functions; the trigger only refuses NEW self sign-ups by SMS.
-- Old app builds keep working for existing drivers (their SMS login is untouched); a new phone that
-- tries to sign up by SMS now gets SIGNUP_NOT_ALLOWED, which the old build already shows.
-- =============================================================================
-- Driver login by phone + password (customer decision 11.12.2026).
--   The project is internal: only the customer's own drivers. SMS is not used for drivers (cost).
--   A dispatcher or admin creates the driver account in the app (Edge Function driver-account):
--   login = phone number, a temporary password that the driver changes at first sign-in.
--   Auth identity: e-mail <digits>@drivers.kvin.invalid (never mailed; .invalid is a reserved TLD).
--   Nobody can self-register as a driver: such an auth user is accepted only with a one-time token from
--   public.driver_invites, which only staff can create (RPC staff_prepare_driver) and which lives 10 minutes.
--   (app_metadata is not yet set when the insert trigger runs, so the token travels in user_metadata.)
-- =============================================================================

alter table public.profiles add column if not exists must_change_password boolean not null default false;

-- One-time tokens for creating a driver's auth user. Only SECURITY DEFINER functions read or write it.
create table public.driver_invites (
  id          uuid primary key default gen_random_uuid(),
  phone       text not null check (phone ~ '^[0-9]{10,15}$'),
  full_name   text,
  token_hash  text not null,
  created_by  uuid references public.profiles (id) on delete set null,
  created_at  timestamptz not null default now(),
  expires_at  timestamptz not null default now() + interval '10 minutes',
  accepted_at timestamptz,
  accepted_by uuid
);
create index driver_invites_phone_idx on public.driver_invites (phone) where accepted_at is null;
alter table public.driver_invites enable row level security;
revoke all on public.driver_invites from anon, authenticated;

create or replace function app.driver_login_domain() returns text
language sql immutable as $$ select 'drivers.kvin.invalid' $$;

-- +7 (KZ/RU) must have exactly 11 digits: a typo would otherwise create another account.
-- "8 700 ..." (11 digits starting with 8) is the local form of +7 and becomes 7700...
create or replace function app.normalize_driver_phone(p text) returns text
language plpgsql immutable as $$
declare v text := regexp_replace(coalesce(p, ''), '\D', '', 'g');
begin
  if v ~ '^8[0-9]{10}$' then v := '7' || substr(v, 2); end if;
  if v !~ '^[0-9]{10,15}$' or (v like '7%' and length(v) <> 11) then
    perform app.fail('INVALID_PHONE');
  end if;
  return v;
end $$;

-- -----------------------------------------------------------------------------
-- New auth user -> profile
-- -----------------------------------------------------------------------------
create or replace function app.handle_new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  v_email text := app.normalize_email(new.email);
  v_inv_d public.driver_invites;
  v_inv public.invitations;
  v_lang text;
begin
  -- 1. Driver created by staff through Edge Function driver-account with a one-time token.
  if v_email like '%@' || app.driver_login_domain() then
    select * into v_inv_d from public.driver_invites di
     where di.accepted_at is null and di.expires_at > now()
       and di.phone = split_part(v_email, '@', 1)
       and di.token_hash = encode(extensions.digest(coalesce(new.raw_user_meta_data->>'kvin_invite', ''), 'sha256'), 'hex')
     for update;
    if v_inv_d.id is null then
      raise exception using message = 'SIGNUP_NOT_ALLOWED', errcode = 'P0001';
    end if;
    if exists (select 1 from public.profiles p where p.phone = v_inv_d.phone) then
      raise exception using message = 'PHONE_TAKEN', errcode = 'P0001';
    end if;
    insert into public.profiles (id, role, phone, full_name, must_change_password)
    values (new.id, 'driver', v_inv_d.phone, v_inv_d.full_name, true);
    insert into public.driver_profiles (driver_id) values (new.id);
    -- The temporary password staff handed out: me_password_changed refuses it, it expires (app.expire_driver_secrets).
    if new.encrypted_password is not null and new.encrypted_password <> '' then
      insert into app.temp_passwords (user_id, pw_hash) values (new.id, new.encrypted_password);
    end if;
    -- The token is used up: the row (name, phone) is not kept.
    delete from public.driver_invites where id = v_inv_d.id;
    return new;
  end if;

  -- 2. Clients and staff: e-mail accounts exist only by invitation.
  if v_email is not null then
    select * into v_inv from public.invitations i
     where lower(i.email) = v_email and i.accepted_at is null
     order by i.created_at desc limit 1;
    if v_inv.id is null then
      raise exception using message = 'SIGNUP_NOT_ALLOWED', errcode = 'P0001';
    end if;
    select c.language into v_lang from public.clients c where c.id = v_inv.client_id;
    insert into public.profiles (id, role, email, full_name, client_id, language)
    values (new.id, v_inv.role, v_email, v_inv.full_name, v_inv.client_id, coalesce(v_lang, 'ru'));
    update public.invitations set accepted_at = now(), accepted_by = new.id where id = v_inv.id;
    return new;
  end if;

  -- 3. Self sign-up by phone (SMS) is closed: drivers are created by staff.
  raise exception using message = 'SIGNUP_NOT_ALLOWED', errcode = 'P0001';
end $$;

-- Invitations (clients / staff) can never use the drivers' login domain.
create or replace function app.ensure_email_free(p_email text) returns void
language plpgsql stable security definer set search_path = '' as $$
begin
  if not app.valid_email(p_email) or p_email like '%@' || app.driver_login_domain() then
    perform app.fail('INVALID_EMAIL');
  end if;
  if exists (select 1 from public.profiles p where lower(p.email) = p_email)
     or exists (select 1 from public.invitations i where lower(i.email) = p_email and i.accepted_at is null) then
    perform app.fail('EMAIL_TAKEN');
  end if;
end $$;

-- Ends every session of a user: refresh tokens and sessions are dropped (access tokens expire within jwt_expiry).
create or replace function app.revoke_sessions(p_user uuid) returns void
language sql security definer set search_path = '' as $$
  delete from auth.refresh_tokens where user_id::uuid = p_user;
  delete from auth.sessions where user_id = p_user;
$$;
revoke execute on function app.revoke_sessions(uuid) from public;

-- -----------------------------------------------------------------------------
-- RPC used by Edge Function driver-account with the staff member's JWT
-- -----------------------------------------------------------------------------
-- Step 1 of "create driver": checks the role and the phone, stores a one-time token (10 min) and returns it
-- with the normalised phone. The Edge Function passes the token in user_metadata.kvin_invite.
create or replace function public.staff_prepare_driver(p_phone text, p_full_name text default null) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  v_phone text;
  v_token text := encode(extensions.gen_random_bytes(24), 'hex');
begin
  perform app.require_role('dispatcher', 'admin');
  v_phone := app.normalize_driver_phone(p_phone);
  if exists (select 1 from public.profiles p where p.phone = v_phone) then perform app.fail('PHONE_TAKEN'); end if;
  -- Expired tokens of any phone and an older token of this phone are not kept.
  delete from public.driver_invites where phone = v_phone or expires_at < now();
  insert into public.driver_invites (phone, full_name, token_hash, created_by)
  values (v_phone, nullif(left(trim(coalesce(p_full_name, '')), 200), ''),
          encode(extensions.digest(v_token, 'sha256'), 'hex'), auth.uid());
  return jsonb_build_object('phone', v_phone, 'token', v_token);
end $$;

-- Before a password reset: checks the role, returns the driver's login (phone).
create or replace function public.staff_driver_login(p_driver uuid) returns text
language plpgsql stable security definer set search_path = '' as $$
declare v_phone text;
begin
  perform app.require_role('dispatcher', 'admin');
  select p.phone into v_phone from public.profiles p
   where p.id = p_driver and p.role = 'driver' and p.deleted_at is null;
  if v_phone is null then perform app.fail('NOT_FOUND'); end if;
  return v_phone;
end $$;

-- The hash of the temporary password staff handed out, so me_password_changed can check it was replaced.
-- Only SECURITY DEFINER functions read it; deleted when the driver sets their own password.
create table app.temp_passwords (
  user_id    uuid primary key references public.profiles (id) on delete cascade,
  pw_hash    text not null,
  created_at timestamptz not null default now()
);
revoke all on app.temp_passwords from public, anon, authenticated;

-- Step 2: after the auth user was created or its password was reset. Audit; a reset ends the driver's sessions
-- and makes them choose a new password at the next sign-in.
create or replace function public.staff_driver_account_event(p_driver uuid, p_action text) returns void
language plpgsql security definer set search_path = '' as $$
declare v_p public.profiles;
begin
  perform app.require_role('dispatcher', 'admin');
  if p_action not in ('create', 'reset_password') then perform app.fail('VALIDATION', 'action'); end if;
  select * into v_p from public.profiles where id = p_driver and role = 'driver' for update;
  if v_p.id is null then perform app.fail('NOT_FOUND'); end if;
  if p_action = 'reset_password' then
    update public.profiles set must_change_password = true where id = p_driver;
    perform app.revoke_sessions(p_driver);
  end if;
  insert into app.temp_passwords (user_id, pw_hash)
  select u.id, u.encrypted_password from auth.users u where u.id = p_driver and u.encrypted_password is not null
  on conflict (user_id) do update set pw_hash = excluded.pw_hash, created_at = now();
  perform app.audit('profile', p_driver::text, 'driver_' || p_action, jsonb_build_object('phone', v_p.phone));
end $$;

-- Any user, after auth.updateUser({password}): the temporary password is gone.
create or replace function public.me_password_changed() returns void
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then perform app.fail('NOT_ALLOWED'); end if;
  -- Still the temporary password staff handed out: nothing changed, keep asking for a new one.
  if exists (select 1 from app.temp_passwords t join auth.users u on u.id = t.user_id
              where t.user_id = auth.uid() and u.encrypted_password = t.pw_hash) then
    perform app.fail('PASSWORD_NOT_CHANGED');
  end if;
  delete from app.temp_passwords where user_id = auth.uid();
  update public.profiles set must_change_password = false where id = auth.uid();
end $$;

-- Block = no sign-in at all: banned in auth and sessions ended; unblock lifts the ban
-- (but never for an account whose owner asked to delete it, R-5).
create or replace function public.staff_set_user_block(p_user uuid, p_blocked boolean, p_reason text default null)
returns void
language plpgsql security definer set search_path = '' as $$
declare v_target public.profiles;
begin
  perform app.require_role('dispatcher', 'admin');
  select * into v_target from public.profiles where id = p_user for update;
  if v_target.id is null then perform app.fail('NOT_FOUND'); end if;
  if v_target.id = auth.uid() then perform app.fail('NOT_ALLOWED'); end if;
  if v_target.role in ('dispatcher', 'admin') and not app.is_admin() then perform app.fail('NOT_ALLOWED'); end if;
  if p_blocked and coalesce(trim(p_reason), '') = '' then perform app.fail('REASON_REQUIRED'); end if;
  if not p_blocked and v_target.deletion_requested_at is not null then perform app.fail('DELETION_REQUESTED'); end if;
  update public.profiles
     set status = case when p_blocked then 'blocked'::public.user_status else 'active'::public.user_status end,
         blocked_reason = case when p_blocked then trim(p_reason) end
   where id = p_user;
  if p_blocked then
    update auth.users set banned_until = 'infinity' where id = p_user;
    perform app.revoke_sessions(p_user);
  else
    update auth.users set banned_until = null where id = p_user;
  end if;
  perform app.audit('profile', p_user::text, case when p_blocked then 'block' else 'unblock' end,
                    jsonb_build_object('reason', p_reason));
end $$;

-- Staff list of drivers: who has not changed the temporary password yet
create or replace view public.v_drivers with (security_invoker = true) as
select p.id, p.phone, p.full_name, p.status, p.blocked_reason, p.language, p.created_at,
       dp.citizenship, dp.extra_contact, dp.verification_status, dp.verified_at, dp.offer_accepted_at,
       tr.id as truck_id, tr.tractor_plate, tr.trailer_plate, tr.model as truck_model, tr.capacity_cars,
       tr.body_type_id, bt.code as body_code, bt.name as body_name,
       tr.payload_t, tr.volume_m3, tr.pallets, tr.container_ft,
       (select count(*) from public.driver_documents d where d.driver_id = p.id and d.status = 'pending')::int as docs_pending,
       app.driver_has_adr(p.id) as has_adr,
       p.deletion_requested_at, p.deleted_at,
       p.must_change_password
from public.profiles p
join public.driver_profiles dp on dp.driver_id = p.id
left join public.trucks tr on tr.driver_id = p.id
left join public.body_types bt on bt.id = tr.body_type_id
where p.role = 'driver';

revoke execute on function public.staff_prepare_driver(text, text), public.staff_driver_login(uuid), public.staff_driver_account_event(uuid, text),
  public.me_password_changed(), public.staff_set_user_block(uuid, boolean, text) from public, anon;
grant execute on function public.staff_prepare_driver(text, text), public.staff_driver_login(uuid), public.staff_driver_account_event(uuid, text),
  public.me_password_changed(), public.staff_set_user_block(uuid, boolean, text) to authenticated, service_role;
grant execute on function app.normalize_driver_phone(text), app.driver_login_domain() to authenticated, service_role;

-- A temporary password works for driver_temp_password_hours (72 h): after that it is replaced by a random one
-- and the driver's sessions end, so staff reset it again. Expired invitation tokens (name, phone) are removed.
insert into public.settings (key, value) values ('driver_temp_password_hours', '72') on conflict (key) do nothing;

create or replace function app.expire_driver_secrets() returns int
language plpgsql security definer set search_path = '' as $$
declare
  r record;
  n int := 0;
begin
  delete from public.driver_invites where expires_at < now();
  for r in
    select t.user_id, (u.encrypted_password = t.pw_hash) as still_temp
      from app.temp_passwords t join auth.users u on u.id = t.user_id
     where t.created_at < now() - make_interval(hours => app.setting_num('driver_temp_password_hours', 72)::int)
  loop
    if r.still_temp then
      update auth.users
         set encrypted_password = extensions.crypt(encode(extensions.gen_random_bytes(24), 'hex'), extensions.gen_salt('bf'))
       where id = r.user_id;
      perform app.revoke_sessions(r.user_id);
      perform app.audit('profile', r.user_id::text, 'driver_temp_password_expired');
      n := n + 1;
    end if;
    delete from app.temp_passwords where user_id = r.user_id;
  end loop;
  return n;
end $$;
revoke execute on function app.expire_driver_secrets() from public, anon, authenticated;

select cron.schedule('avtovoz-driver-secrets', '7 * * * *', 'select app.expire_driver_secrets()');
