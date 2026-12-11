-- BR-35: drivers are created by staff (login = phone + password, since 12.2026); clients/staff are e-mail accounts by invitation only.
begin;
select * from no_plan();

create temp table fx (k text primary key, v uuid) on commit drop;
grant all on fx to authenticated;
create or replace function pg_temp.fx(p text) returns uuid language sql as $$ select v from fx where k = p $$;

insert into fx values ('admin', tests.staff('admin4', 'admin')), ('disp', tests.staff('disp4'));

-- self sign-up by phone (SMS) is closed; a staff-created account (one-time token) is a driver
select throws_ok($$ select tests.new_phone_user('77400000019') $$, 'P0001', 'SIGNUP_NOT_ALLOWED',
                 'SMS self sign-up is refused');
insert into fx values ('drv', tests.new_user('77400000011'));
select is((select role::text from profiles where id = pg_temp.fx('drv')), 'driver', 'staff-created account is a driver');
select ok((select exists (select 1 from driver_profiles where driver_id = pg_temp.fx('drv'))), 'driver profile created');

-- e-mail sign-up without invitation is refused
select throws_ok($$ select tests.new_email_user('stranger@test.local') $$, 'P0001', 'SIGNUP_NOT_ALLOWED',
                 'e-mail sign-up without invitation is refused');

-- invited e-mail => role from invitation, e-mail stored in lower case
select tests.as_user(pg_temp.fx('disp'));
select lives_ok($$ select public.staff_create_client('Pars Trade', 'Ali', 'Ali4@Pars4.Test', null, 'fa') $$, 'dispatcher creates a client by e-mail');
select throws_ok($$ select public.staff_create_client('Other', 'X', 'ali4@pars4.test') $$, 'P0001', 'EMAIL_TAKEN', 'same e-mail cannot be invited twice');
select throws_ok($$ select public.staff_create_client('Other', 'X', 'not-an-email') $$, 'P0001', 'INVALID_EMAIL', 'e-mail format is checked');
select throws_ok($$ select public.admin_invite_staff('new@test.local', 'New', 'dispatcher') $$, 'P0001', 'NOT_ALLOWED', 'only admin invites staff');
reset role;

insert into fx values ('ali', tests.new_email_user('ali4@pars4.test'));
select is((select role::text from profiles where id = pg_temp.fx('ali')), 'client', 'invited e-mail becomes a client');
select is((select email from profiles where id = pg_temp.fx('ali')), 'ali4@pars4.test', 'e-mail stored in lower case');
select is((select language from profiles where id = pg_temp.fx('ali')), 'fa', 'client language taken from the client card');
select ok((select phone is null from profiles where id = pg_temp.fx('ali')), 'e-mail accounts have no phone');

-- the client e-mail cannot be reused, even by staff invitation
select tests.as_user(pg_temp.fx('admin'));
select throws_ok($$ select public.admin_invite_staff('ali4@pars4.test', 'Ali', 'dispatcher') $$, 'P0001', 'EMAIL_TAKEN', 'client e-mail cannot become staff');
select lives_ok($$ select public.admin_invite_staff('new@test.local', 'New', 'dispatcher') $$, 'admin invites a dispatcher');
reset role;
insert into fx values ('new', tests.new_email_user('new@test.local'));
select is((select role::text from profiles where id = pg_temp.fx('new')), 'dispatcher', 'invited staff gets dispatcher role');

-- drivers must have a phone
select throws_ok($$ update profiles set phone = null where id = pg_temp.fx('drv') $$, '23514', null, 'driver without phone is impossible');

select * from finish();
rollback;
