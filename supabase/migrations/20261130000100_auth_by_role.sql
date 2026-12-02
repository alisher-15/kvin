-- =============================================================================
-- Sign-in by role (docs/GRILL_REVIEW.md, R-6..R-8 revised):
--   drivers         — phone + SMS code, self sign-up (always role "driver")
--   clients, staff  — email + password, accounts ONLY by staff invitation (BR-35);
--                     first login / password reset = 6-digit code by email
-- =============================================================================

alter table public.profiles alter column phone drop not null;
alter table public.profiles add column email text;
create unique index profiles_email_uniq on public.profiles (lower(email)) where email is not null;
alter table public.profiles add constraint driver_has_phone check (role <> 'driver' or phone is not null);

alter table public.clients alter column phone drop not null;
alter table public.clients add column email text;

alter table public.invitations alter column phone drop not null;
alter table public.invitations add column email text;
alter table public.invitations add constraint invitation_email_format
  check (email ~* '^[^@\s]+@[^@\s]+\.[^@\s]+$');
alter table public.invitations alter column email set not null;
drop index if exists public.invitations_open_phone_uniq;
create unique index invitations_open_email_uniq on public.invitations (lower(email)) where accepted_at is null;

create or replace function app.normalize_email(p text) returns text
language sql immutable as $$
  select nullif(lower(trim(coalesce(p, ''))), '')
$$;

create or replace function app.valid_email(p text) returns boolean
language sql immutable as $$
  select coalesce(p ~* '^[^@\s]+@[^@\s]+\.[^@\s]+$', false)
$$;

-- -----------------------------------------------------------------------------
-- New auth user -> profile
-- -----------------------------------------------------------------------------
create or replace function app.handle_new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  v_phone text := nullif(regexp_replace(coalesce(new.phone, ''), '\D', '', 'g'), '');
  v_email text := app.normalize_email(new.email);
  v_inv public.invitations;
  v_lang text;
begin
  if v_email is not null then
    -- Email accounts exist only by invitation: nobody can self-register as a client or dispatcher.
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

  if v_phone is null then
    raise exception using message = 'SIGNUP_NOT_ALLOWED', errcode = 'P0001';
  end if;
  -- Phone (SMS) sign-up is always a driver.
  insert into public.profiles (id, role, phone) values (new.id, 'driver', v_phone);
  insert into public.driver_profiles (driver_id) values (new.id);
  return new;
end $$;

-- Deployment: select app.bootstrap_admin('admin@company.kz', 'Имя');
-- then create the auth user (Studio "Add user" or admin API) and use "First login" to set a password.
drop function if exists app.bootstrap_admin(text, text);
create or replace function app.bootstrap_admin(p_email text, p_full_name text default null) returns void
language plpgsql security definer set search_path = '' as $$
declare v_email text := app.normalize_email(p_email);
begin
  if not app.valid_email(v_email) then perform app.fail('INVALID_EMAIL'); end if;
  if exists (select 1 from public.profiles p where lower(p.email) = v_email) then
    update public.profiles set role = 'admin', full_name = coalesce(p_full_name, full_name) where lower(email) = v_email;
  else
    delete from public.invitations where lower(email) = v_email and accepted_at is null;
    insert into public.invitations (email, role, full_name) values (v_email, 'admin', p_full_name);
  end if;
end $$;

-- Shared check: e-mail is free (no account, no open invitation).
create or replace function app.ensure_email_free(p_email text) returns void
language plpgsql stable security definer set search_path = '' as $$
begin
  if not app.valid_email(p_email) then perform app.fail('INVALID_EMAIL'); end if;
  if exists (select 1 from public.profiles p where lower(p.email) = p_email)
     or exists (select 1 from public.invitations i where lower(i.email) = p_email and i.accepted_at is null) then
    perform app.fail('EMAIL_TAKEN');
  end if;
end $$;

-- -----------------------------------------------------------------------------
-- RPC: invitations by e-mail (the e-mail with the code is sent by Edge Function invite-user)
-- -----------------------------------------------------------------------------
drop function if exists public.staff_create_client(text, text, text, text, text);
create or replace function public.staff_create_client(
  p_company text, p_contact_name text, p_email text, p_phone text default null,
  p_language text default 'ru', p_notes text default null
) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  v_email text := app.normalize_email(p_email);
  v_phone text := nullif(regexp_replace(coalesce(p_phone, ''), '\D', '', 'g'), '');
  v_id uuid;
begin
  perform app.require_role('dispatcher', 'admin');
  if coalesce(trim(p_company), '') = '' then perform app.fail('VALIDATION', 'company'); end if;
  perform app.ensure_email_free(v_email);
  if v_phone is not null and v_phone !~ '^[0-9]{10,15}$' then perform app.fail('INVALID_PHONE'); end if;

  insert into public.clients (company_name, contact_name, phone, email, language, notes, created_by)
  values (trim(p_company), nullif(trim(p_contact_name), ''), v_phone, v_email, coalesce(p_language, 'ru'), p_notes, auth.uid())
  returning id into v_id;
  insert into public.invitations (email, phone, role, full_name, client_id, created_by)
  values (v_email, v_phone, 'client', nullif(trim(p_contact_name), ''), v_id, auth.uid());

  perform app.audit('client', v_id::text, 'create', jsonb_build_object('company', p_company, 'email', v_email));
  return v_id;
end $$;

drop function if exists public.staff_add_client_user(uuid, text, text);
create or replace function public.staff_add_client_user(p_client uuid, p_email text, p_full_name text default null)
returns void
language plpgsql security definer set search_path = '' as $$
declare v_email text := app.normalize_email(p_email);
begin
  perform app.require_role('dispatcher', 'admin');
  if not exists (select 1 from public.clients c where c.id = p_client) then perform app.fail('NOT_FOUND'); end if;
  perform app.ensure_email_free(v_email);
  insert into public.invitations (email, role, full_name, client_id, created_by)
  values (v_email, 'client', nullif(trim(p_full_name), ''), p_client, auth.uid());
  perform app.audit('client', p_client::text, 'add_user', jsonb_build_object('email', v_email));
end $$;

drop function if exists public.admin_invite_staff(text, text, public.user_role);
create or replace function public.admin_invite_staff(p_email text, p_full_name text, p_role public.user_role)
returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_email text := app.normalize_email(p_email);
  v_existing public.profiles;
begin
  perform app.require_role('admin');
  if p_role not in ('dispatcher', 'admin') then perform app.fail('VALIDATION', 'role'); end if;
  if not app.valid_email(v_email) then perform app.fail('INVALID_EMAIL'); end if;
  select * into v_existing from public.profiles where lower(email) = v_email;
  if v_existing.id is not null then
    if v_existing.role not in ('dispatcher', 'admin') then perform app.fail('EMAIL_TAKEN'); end if;
    update public.profiles set role = p_role, full_name = coalesce(nullif(trim(p_full_name), ''), full_name)
     where id = v_existing.id;
  else
    delete from public.invitations where lower(email) = v_email and accepted_at is null;
    insert into public.invitations (email, role, full_name, created_by)
    values (v_email, p_role, nullif(trim(p_full_name), ''), auth.uid());
  end if;
  perform app.audit('staff', v_email, 'invite', jsonb_build_object('role', p_role));
end $$;

revoke execute on function public.staff_create_client(text, text, text, text, text, text),
  public.staff_add_client_user(uuid, text, text), public.admin_invite_staff(text, text, public.user_role)
  from public, anon;
grant execute on function public.staff_create_client(text, text, text, text, text, text),
  public.staff_add_client_user(uuid, text, text), public.admin_invite_staff(text, text, public.user_role)
  to authenticated, service_role;
