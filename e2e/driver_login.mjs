// Driver accounts for the demo and test scripts: drivers no longer sign up by SMS.
// A staff member creates the account (Edge Function driver-account) and gets a
// temporary password; the driver signs in with it and sets the demo password.
import { createClient } from '@supabase/supabase-js';

export const DRIVER_DOMAIN = 'drivers.kvin.invalid';
export const DEMO_PASSWORD = 'Demo12345';

/** Returns login(phone, name) bound to a signed-in staff client. */
export function driverLogin(url, key, staff) {
  const opts = { auth: { persistSession: false, autoRefreshToken: false } };
  async function issue(phone, name) {
    let res = await staff.functions.invoke('driver-account', { body: { action: 'create', phone: `+${phone}`, full_name: name } });
    if (!res.error) return res.data.password;
    const body = await res.error.context?.json?.().catch(() => ({}));
    if (body?.error !== 'PHONE_TAKEN') throw new Error(`driver-account create ${phone}: ${body?.error ?? res.error.message}`);
    const { data: rows, error } = await staff.from('v_drivers').select('id').eq('phone', phone);
    if (error || !rows?.length) throw new Error(`driver ${phone}: ${error?.message ?? 'not found'}`);
    res = await staff.functions.invoke('driver-account', { body: { action: 'reset_password', driver_id: rows[0].id } });
    if (res.error) throw new Error(`driver-account reset ${phone}`);
    return res.data.password;
  }
  return async function login(phone, name = null) {
    const c = createClient(url, key, opts);
    const email = `${phone}@${DRIVER_DOMAIN}`;
    // Already set up by an earlier run: sign in with the demo password.
    let { data, error } = await c.auth.signInWithPassword({ email, password: DEMO_PASSWORD });
    if (error) {
      const temp = await issue(phone, name);
      ({ data, error } = await c.auth.signInWithPassword({ email, password: temp }));
      if (error) throw new Error(`driver login ${phone}: ${error.message}`);
      const upd = await c.auth.updateUser({ password: DEMO_PASSWORD });
      if (upd.error) throw new Error(`set password ${phone}: ${upd.error.message}`);
      const done = await c.rpc('me_password_changed');
      if (done.error) throw new Error(`password changed ${phone}: ${done.error.message}`);
    }
    c.uid = data.user.id;
    return c;
  };
}
