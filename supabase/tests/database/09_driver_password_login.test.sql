-- Driver login by phone + password (customer decision 11.12.2026, migration 20261213000100):
-- staff create the account, nobody can self-register as a driver, reset ends the sessions, block = no sign-in.
begin;
select * from no_plan();

create temp table fx (k text primary key, v uuid) on commit drop;
grant all on fx to authenticated;
create or replace function pg_temp.fx(p text) returns uuid language sql as $$ select v from fx where k = p $$;
create or replace function pg_temp.new_auth(p_email text, p_token text) returns uuid
language plpgsql as $$
declare v uuid := gen_random_uuid();
begin
  insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at, created_at, updated_at,
                          raw_app_meta_data, raw_user_meta_data)
  values (v, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', p_email, now(), now(), now(),
          '{}', jsonb_build_object('kvin_invite', p_token));
  return v;
end $$;

insert into fx values ('disp', tests.staff('disp8')), ('client', tests.client('client8', 'Client 8'));
insert into fx values ('drv', tests.verified_driver('77800000011'));

-- 1. Nobody can self-register as a driver
select throws_ok($$ select tests.new_phone_user('77800000019') $$, 'P0001', 'SIGNUP_NOT_ALLOWED',
                 'self sign-up by SMS is refused');
select throws_ok($$ select pg_temp.new_auth('77800000018@drivers.kvin.invalid', 'guess') $$, 'P0001', 'SIGNUP_NOT_ALLOWED',
                 'self sign-up with a driver login and no invitation is refused');

-- 2. Only staff prepare a driver account; the phone is checked
select tests.as_user(pg_temp.fx('client'));
select throws_ok($$ select public.staff_prepare_driver('+7 780 000 00 21', 'X') $$, 'P0001', 'NOT_ALLOWED', 'client cannot create drivers');
select tests.as_user(pg_temp.fx('drv'));
select throws_ok($$ select public.staff_prepare_driver('+7 780 000 00 21', 'X') $$, 'P0001', 'NOT_ALLOWED', 'driver cannot create drivers');
select tests.as_user(pg_temp.fx('disp'));
select throws_ok($$ select public.staff_prepare_driver('+7 780 000 00 2', 'X') $$, 'P0001', 'INVALID_PHONE', '+7 phone with 10 digits is refused');
select throws_ok($$ select public.staff_prepare_driver('77800000011', 'X') $$, 'P0001', 'PHONE_TAKEN', 'phone of an existing account is refused');
create temp table tok on commit drop as select public.staff_prepare_driver('+7 (780) 000-00-21', '  Сергей Иванов ') as j;
grant all on tok to authenticated;
select is((select j->>'phone' from tok), '77800000021', 'phone is normalised to digits');
select ok((select length(j->>'token') = 48 from tok), 'a one-time token is returned');
reset role;
select is((select count(*)::int from driver_invites where phone = '77800000021' and accepted_at is null), 1, 'invitation stored');
select ok((select token_hash <> (select j->>'token' from tok) from driver_invites where phone = '77800000021'),
          'the token itself is not stored, only its hash');

-- 3. The token must match the phone and be fresh
select throws_ok(format($$ select pg_temp.new_auth('77800000022@drivers.kvin.invalid', %L) $$, (select j->>'token' from tok)),
                 'P0001', 'SIGNUP_NOT_ALLOWED', 'the token works only for its own phone');
select throws_ok($$ select pg_temp.new_auth('77800000021@drivers.kvin.invalid', 'wrong') $$,
                 'P0001', 'SIGNUP_NOT_ALLOWED', 'a wrong token is refused');
update driver_invites set expires_at = now() - interval '1 second' where phone = '77800000021';
select throws_ok(format($$ select pg_temp.new_auth('77800000021@drivers.kvin.invalid', %L) $$, (select j->>'token' from tok)),
                 'P0001', 'SIGNUP_NOT_ALLOWED', 'an expired token (10 min) is refused');
update driver_invites set expires_at = now() + interval '10 minutes' where phone = '77800000021';
insert into fx values ('new', pg_temp.new_auth('77800000021@drivers.kvin.invalid', (select j->>'token' from tok)));
select is((select role::text from profiles where id = pg_temp.fx('new')), 'driver', 'account with the token is a driver');
select is((select phone from profiles where id = pg_temp.fx('new')), '77800000021', 'phone taken from the invitation');
select is((select full_name from profiles where id = pg_temp.fx('new')), 'Сергей Иванов', 'name taken from the invitation');
select ok((select must_change_password from profiles where id = pg_temp.fx('new')), 'temporary password must be changed');
select ok((select exists (select 1 from driver_profiles where driver_id = pg_temp.fx('new'))), 'driver profile created');
select is((select count(*)::int from driver_invites where phone = '77800000021'), 0,
          'the token is used up (works once) and the invitation row is not kept');
select tests.as_user(pg_temp.fx('disp'));
select is((public.staff_prepare_driver('8 780 000 00 22', 'Local form'))->>'phone', '77800000022',
          'a phone typed as 8 7xx… is the same login as +7 7xx…');
reset role;
update driver_invites set expires_at = now() - interval '1 minute' where phone = '77800000022';
select tests.as_user(pg_temp.fx('disp'));
select lives_ok($$ select public.staff_prepare_driver('+7 780 000 00 23') $$, 'another driver prepared');
reset role;
select is((select count(*)::int from driver_invites where phone = '77800000022'), 0, 'expired invitations are removed');

-- 4. Clients and staff cannot be invited with a driver login address
select tests.as_user(pg_temp.fx('disp'));
select throws_ok($$ select public.staff_create_client('X', 'X', '77800000031@drivers.kvin.invalid') $$, 'P0001', 'INVALID_EMAIL',
                 'driver login domain cannot be used for a client');

-- 5. Password reset: only staff; ends the sessions and asks for a new password
select is(public.staff_driver_login(pg_temp.fx('new')), '77800000021', 'staff read the driver login before a reset');
select throws_ok(format($$ select public.staff_driver_login(%L) $$, pg_temp.fx('client')), 'P0001', 'NOT_FOUND',
                 'a client is not a driver login');
reset role;
update profiles set must_change_password = false where id = pg_temp.fx('new');
update auth.users set encrypted_password = 'hash-of-temporary-password' where id = pg_temp.fx('new');
insert into auth.sessions (id, user_id, created_at, updated_at) values (gen_random_uuid(), pg_temp.fx('new'), now(), now());
select tests.as_user(pg_temp.fx('drv'));
select throws_ok(format($$ select public.staff_driver_login(%L) $$, pg_temp.fx('new')), 'P0001', 'NOT_ALLOWED',
                 'a driver cannot reset another driver''s password');
select throws_ok(format($$ select public.staff_driver_account_event(%L, 'reset_password') $$, pg_temp.fx('drv')), 'P0001', 'NOT_ALLOWED',
                 'a driver cannot reset their own password through staff RPC');
select tests.as_user(pg_temp.fx('disp'));
select lives_ok(format($$ select public.staff_driver_account_event(%L, 'reset_password') $$, pg_temp.fx('new')), 'dispatcher resets');
reset role;
select ok((select must_change_password from profiles where id = pg_temp.fx('new')), 'after a reset the driver must change the password');
select is((select count(*)::int from auth.sessions where user_id = pg_temp.fx('new')), 0, 'reset ends the driver''s sessions');
select ok(exists (select 1 from audit_log where entity_id = pg_temp.fx('new')::text and action = 'driver_reset_password'), 'reset is in the audit log');

-- 6. The driver changes the password
select tests.as_user(pg_temp.fx('new'));
select throws_ok($$ select public.me_password_changed() $$, 'P0001', 'PASSWORD_NOT_CHANGED',
                 'the temporary password cannot be confirmed as a new one');
reset role;
select ok((select must_change_password from profiles where id = pg_temp.fx('new')), 'flag stays while the password is temporary');
update auth.users set encrypted_password = 'hash-of-own-password' where id = pg_temp.fx('new');
select tests.as_user(pg_temp.fx('new'));
select lives_ok($$ select public.me_password_changed() $$, 'driver confirms the new password');
reset role;
select ok(not (select must_change_password from profiles where id = pg_temp.fx('new')), 'flag cleared');
select is((select count(*)::int from app.temp_passwords where user_id = pg_temp.fx('new')), 0, 'temporary password hash removed');

-- 7. Block = no sign-in: ban in auth, sessions ended; unblock lifts the ban
insert into auth.sessions (id, user_id, created_at, updated_at) values (gen_random_uuid(), pg_temp.fx('new'), now(), now());
select tests.as_user(pg_temp.fx('disp'));
select lives_ok(format($$ select public.staff_set_user_block(%L, true, 'Уволен') $$, pg_temp.fx('new')), 'dispatcher blocks a driver');
reset role;
select ok((select banned_until > now() from auth.users where id = pg_temp.fx('new')), 'blocked driver is banned in auth');
select is((select count(*)::int from auth.sessions where user_id = pg_temp.fx('new')), 0, 'block ends the sessions');
select tests.as_user(pg_temp.fx('disp'));
select lives_ok(format($$ select public.staff_set_user_block(%L, false) $$, pg_temp.fx('new')), 'dispatcher unblocks');
reset role;
select ok((select banned_until is null from auth.users where id = pg_temp.fx('new')), 'unblock lifts the ban');
update profiles set deletion_requested_at = now(), status = 'blocked' where id = pg_temp.fx('new');
select tests.as_user(pg_temp.fx('disp'));
select throws_ok(format($$ select public.staff_set_user_block(%L, false) $$, pg_temp.fx('new')), 'P0001', 'DELETION_REQUESTED',
                 'an account waiting for deletion cannot be unblocked');
reset role;

-- 8. The staff list shows who still has a temporary password
select tests.as_user(pg_temp.fx('disp'));
select ok((select must_change_password = false from v_drivers where id = pg_temp.fx('new')), 'v_drivers shows the password flag');
reset role;
-- 9. A temporary password expires after driver_temp_password_hours; expired invitations are removed
insert into app.temp_passwords (user_id, pw_hash) values (pg_temp.fx('new'), 'hash-of-own-password')
on conflict (user_id) do update set pw_hash = excluded.pw_hash;
select is(app.expire_driver_secrets(), 0, 'a fresh temporary password is kept');
update app.temp_passwords set created_at = now() - interval '73 hours' where user_id = pg_temp.fx('new');
insert into auth.sessions (id, user_id, created_at, updated_at) values (gen_random_uuid(), pg_temp.fx('new'), now(), now());
update driver_invites set expires_at = now() - interval '1 minute';
select is(app.expire_driver_secrets(), 1, 'an old temporary password expires');
select ok((select encrypted_password <> 'hash-of-own-password' from auth.users where id = pg_temp.fx('new')),
          'the expired temporary password no longer signs in');
select is((select count(*)::int from auth.sessions where user_id = pg_temp.fx('new')), 0, 'expiry ends the sessions');
select is((select count(*)::int from app.temp_passwords where user_id = pg_temp.fx('new')), 0, 'expired hash removed');
select is((select count(*)::int from driver_invites where expires_at < now()), 0, 'expired invitations removed');
select is((select count(*)::int from app.temp_passwords t join auth.users u on u.id = t.user_id
            where u.email = '77800000021@drivers.kvin.invalid'), 0, 'changed password is not touched again');

select is((select count(*)::int from information_schema.role_table_grants
            where table_name = 'driver_invites' and grantee in ('anon', 'authenticated')), 0, 'no API access to driver_invites');

select * from finish();
rollback;
