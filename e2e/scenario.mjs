// End-to-end scenario of docs/TZ.md section 5 through the real API (Auth OTP, PostgREST RPC, Storage RLS).
// Usage: npx supabase start && node e2e/scenario.mjs
// Drivers: accounts are created by a dispatcher (Edge Function driver-account), login = phone + password.
// Demo drivers change the temporary password to Demo12345 so the demo logins stay the same.
import { createClient } from '@supabase/supabase-js';

const URL = process.env.SUPABASE_URL ?? 'http://127.0.0.1:54321';
const KEY = process.env.SUPABASE_ANON_KEY ?? 'sb_publishable_ACJWlzQHlZjBrEguHvfOxg_3BJgxAaH';

let passed = 0;
const failures = [];
function check(cond, msg) {
  if (cond) { passed++; console.log(`  ✓ ${msg}`); } else { failures.push(msg); console.log(`  ✗ ${msg}`); }
}
async function expectError(promise, code, msg) {
  const { error } = await promise;
  check(error && (code ? error.message === code || error.message?.includes(code) : true), `${msg} (${error?.message ?? 'no error'})`);
}
function must({ data, error }, what) {
  if (error) throw new Error(`${what}: ${error.message}`);
  return data;
}

async function loginEmail(email, password = 'Demo12345') {
  const c = createClient(URL, KEY, { auth: { persistSession: false, autoRefreshToken: false } });
  const data = must(await c.auth.signInWithPassword({ email, password }), `login ${email}`);
  c.uid = data.user.id;
  return c;
}

const MAILPIT = process.env.MAILPIT_URL ?? 'http://127.0.0.1:54324';
async function codeFromMail(to) {
  for (let i = 0; i < 20; i++) {
    const list = await (await fetch(`${MAILPIT}/api/v1/search?query=${encodeURIComponent('to:' + to)}`)).json();
    if (list.messages?.length) {
      const msg = await (await fetch(`${MAILPIT}/api/v1/message/${list.messages[0].ID}`)).json();
      return { code: msg.Text.match(/\b\d{6}\b/)?.[0], html: msg.HTML };
    }
    await new Promise((r) => setTimeout(r, 500));
  }
  throw new Error(`no e-mail for ${to}`);
}

export const DRIVER_DOMAIN = 'drivers.kvin.invalid';
export const DEMO_PASSWORD = 'Demo12345';
let staffClient; // dispatcher who creates the driver accounts (set in main)

async function driverSignIn(phone, password) {
  const c = createClient(URL, KEY, { auth: { persistSession: false, autoRefreshToken: false } });
  const res = await c.auth.signInWithPassword({ email: `${phone}@${DRIVER_DOMAIN}`, password });
  if (res.error) return { error: res.error };
  c.uid = res.data.user.id;
  return { client: c };
}

// Driver account as the dispatcher creates it; the driver signs in with the temporary password and sets Demo12345.
async function login(phone, name = null) {
  let created = await staffClient.functions.invoke('driver-account', { body: { action: 'create', phone: `+${phone}`, full_name: name } });
  if (created.error) {
    const body = await created.error.context?.json?.().catch(() => ({}));
    if (body?.error !== 'PHONE_TAKEN') throw new Error(`driver-account create ${phone}: ${body?.error ?? created.error.message}`);
    const [row] = must(await staffClient.from('v_drivers').select('id').eq('phone', phone), 'driver by phone');
    created = await staffClient.functions.invoke('driver-account', { body: { action: 'reset_password', driver_id: row.id } });
    if (created.error) throw new Error(`driver-account reset ${phone}`);
  }
  const { client: c, error } = await driverSignIn(phone, created.data.password);
  if (error) throw new Error(`driver login ${phone}: ${error.message}`);
  must(await c.auth.updateUser({ password: DEMO_PASSWORD }), `set password ${phone}`);
  must(await c.rpc('me_password_changed'), 'password changed');
  return c;
}

const JPEG = Buffer.from('/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAgGBgcGBQgHBwcJCQgKDBQNDAsLDBkSEw8UHRofHh0aHBwgJC4nICIsIxwcKDcpLDAxNDQ0Hyc5PTgyPC4zNDL/wAALCAABAAEBAREA/8QAFAABAAAAAAAAAAAAAAAAAAAACf/EABQQAQAAAAAAAAAAAAAAAAAAAAD/2gAIAQEAAD8AKp//2Q==', 'base64');
// padded to the server's minimum sizes (settings media_min_video_bytes / media_min_photo_bytes): an empty file is refused
const MP4 = Buffer.concat([Buffer.from([0, 0, 0, 0x18]), Buffer.from('ftypmp42'), Buffer.alloc(30000)]);
const JPEG_PHOTO = Buffer.concat([JPEG, Buffer.alloc(4000)]);
const PDF = Buffer.from('%PDF-1.4\n1 0 obj<<>>endobj\ntrailer<<>>\n%%EOF');

const route = [ // Khorgos -> Almaty -> Tashkent -> Ashgabat -> Mashhad -> Tehran (rough)
  [44.21, 80.40], [43.80, 78.50], [43.24, 76.89], [42.90, 74.60], [42.30, 72.20], [41.30, 69.24], [40.10, 65.40],
  [39.00, 63.50], [37.96, 58.33], [37.20, 59.00], [36.26, 59.62], [36.20, 57.70], [36.10, 55.00], [35.69, 51.39],
];

async function main() {
  console.log('Login: staff and clients by e-mail + password, drivers by phone + password (accounts made by staff)');
  const admin = await loginEmail('admin@avtovoz.demo');
  const disp = await loginEmail('dispatcher@avtovoz.demo');
  const client = await loginEmail('client@avtovoz.demo');
  staffClient = disp;

  console.log('Driver accounts by the dispatcher (12.2026: no SMS for drivers)');
  const firstPhone = '77000000011';
  const made = await disp.functions.invoke('driver-account', { body: { action: 'create', phone: '+7 700 000 00 11', full_name: 'Иванов Сергей' } });
  check(made.data?.login === firstPhone && /^\d{10}$/.test(made.data?.password ?? ''), 'dispatcher creates a driver: login = phone, 10-digit temporary password');
  const again = await disp.functions.invoke('driver-account', { body: { action: 'create', phone: firstPhone } });
  check((await again.error?.context?.json?.())?.error === 'PHONE_TAKEN', 'the same phone cannot get a second account');
  const typo = await disp.functions.invoke('driver-account', { body: { action: 'create', phone: '+7 700 000 00 1' } });
  check((await typo.error?.context?.json?.())?.error === 'INVALID_PHONE', 'a +7 phone with 10 digits is refused (typo)');
  const byClient = await client.functions.invoke('driver-account', { body: { action: 'create', phone: '+77000000099' } });
  check((await byClient.error?.context?.json?.())?.error === 'NOT_ALLOWED', 'a client cannot create drivers');
  check(!!(await driverSignIn(firstPhone, 'wrong-password')).error, 'wrong password is refused');
  const first = (await driverSignIn(firstPhone, made.data.password)).client;
  check(!!first, 'driver signs in with the phone and the temporary password');
  check(must(await first.from('profiles').select('must_change_password').eq('id', first.uid).single(), 'p').must_change_password === true,
    'the temporary password must be changed at first sign-in');
  const selfReset = await first.functions.invoke('driver-account', { body: { action: 'reset_password', driver_id: first.uid } });
  check((await selfReset.error?.context?.json?.())?.error === 'NOT_ALLOWED', 'a driver cannot reset a password');
  const reset = await disp.functions.invoke('driver-account', { body: { action: 'reset_password', driver_id: first.uid } });
  check(/^\d{10}$/.test(reset.data?.password ?? '') && !!(await driverSignIn(firstPhone, made.data.password)).error,
    'after a reset the old password no longer works');
  const smsSelf = createClient(URL, KEY, { auth: { persistSession: false } });
  const { error: smsErr } = await smsSelf.auth.signInWithOtp({ phone: '+77000000099' });
  check(!!smsErr, 'self sign-up by SMS is closed');
  const temp = await login('77000000098', 'Временный водитель');
  must(await disp.rpc('staff_set_user_block', { p_user: temp.uid, p_blocked: true, p_reason: 'Уволен' }), 'block');
  check(!!(await driverSignIn('77000000098', DEMO_PASSWORD)).error, 'a blocked driver cannot sign in');
  const { error: oldSession } = await temp.auth.refreshSession();
  check(!!oldSession, 'block ends the driver session (refresh refused)');
  must(await disp.rpc('staff_set_user_block', { p_user: temp.uid, p_blocked: false }), 'unblock');
  check(!!(await driverSignIn('77000000098', DEMO_PASSWORD)).client, 'after unblock the driver signs in again');
  const d1 = await login(firstPhone);
  const d2 = await login('77000000012');
  const d3 = await login('77000000013');
  const roleOf = async (c) => must(await c.from('profiles').select('role').eq('id', c.uid).single(), 'role').role;
  check(await roleOf(admin) === 'admin', 'invited admin got admin role');
  check(await roleOf(disp) === 'dispatcher', 'invited dispatcher got dispatcher role');
  check(await roleOf(client) === 'client', 'invited client got client role');
  check(await roleOf(d1) === 'driver', 'staff-created account is a driver');
  check(must(await d1.from('profiles').select('must_change_password').eq('id', d1.uid).single(), 'p').must_change_password === false,
    'after setting a new password the flag is cleared');

  console.log('Invitation by e-mail with a 6-digit code (BR-35)');
  const newEmail = `pars${Date.now()}@pars.example`;
  must(await disp.rpc('staff_create_client', { p_company: 'Pars Trade', p_contact_name: 'Ali', p_email: newEmail, p_language: 'fa' }), 'create client');
  const inv = await disp.functions.invoke('invite-user', { body: { email: newEmail } });
  check(inv.data?.sent === true, 'invite-user sent the code e-mail');
  const mail = await codeFromMail(newEmail);
  check(/^\d{6}$/.test(mail.code ?? '') && mail.html.includes('dir="rtl"'), 'e-mail has a 6-digit code, in Persian (RTL) for an Iranian client');
  const invited = createClient(URL, KEY, { auth: { persistSession: false } });
  must(await invited.auth.verifyOtp({ email: newEmail, token: mail.code, type: 'recovery' }), 'verify code');
  must(await invited.auth.updateUser({ password: 'Pars12345' }), 'set password');
  const pars = await loginEmail(newEmail, 'Pars12345');
  check(await roleOf(pars) === 'client', 'invited e-mail signs in with its new password as a client');
  check(must(await pars.from('orders').select('id'), 'orders').length === 0, 'new client sees no foreign orders');
  const rogue = createClient(URL, KEY, { auth: { persistSession: false } });
  const { error: selfSignup } = await rogue.auth.signUp({ email: `rogue${Date.now()}@x.example`, password: 'Rogue12345' });
  check(!!selfSignup, 'self sign-up by e-mail is impossible');
  const { error: driverInvite } = await disp.functions.invoke('invite-user', { body: { email: 'nobody@nowhere.example' } });
  check(!!driverInvite, 'code is not sent to an e-mail without invitation');

  console.log('Driver registration (D-1..D-4) + Storage RLS');
  const bodyTypes = must(await d1.from('body_types').select('id, code'), 'body types');
  const bodyId = (code) => bodyTypes.find((b) => b.code === code).id;
  const allTypes = must(await d1.from('document_types').select('id, code, body_type_ids, required').eq('active', true), 'types');
  // documents depend on the truck body (multicargo): a car carrier needs its car-carrier trailer registration
  const docsFor = (code) => allTypes.filter((t) => t.required && (t.body_type_ids.length === 0 || t.body_type_ids.includes(bodyId(code))));
  const types = docsFor('car_carrier');
  const drivers = [[d1, 'Иванов Сергей', '777AAA02', 8], [d2, 'Ахметов Ерлан', '555BBB05', 8], [d3, 'Каримов Тимур', '333CCC01', 6]];
  for (const [c, name, plate, cap] of drivers) {
    await expectError(c.rpc('driver_save_profile', { p_full_name: name, p_citizenship: 'KZ', p_extra_contact: null, p_accept_terms: false }),
      'TERMS_REQUIRED', `${name}: offer must be accepted`);
    must(await c.rpc('driver_save_profile', { p_full_name: name, p_citizenship: 'KZ', p_extra_contact: '+77010000000', p_accept_terms: true }), 'profile');
    must(await c.rpc('driver_save_truck', { p_tractor_plate: plate, p_trailer_plate: `${plate}T`, p_model: 'MAN TGX + Lohr', p_capacity: cap }), 'truck');
    for (const t of types) {
      const path = `${c.uid}/${t.id}/page1.jpg`;
      must(await c.storage.from('driver-docs').upload(path, JPEG, { contentType: 'image/jpeg', upsert: true }), 'upload doc');
      must(await c.rpc('driver_submit_document', { p_type_id: t.id, p_files: [path], p_expires_at: '2030-01-01' }), 'submit doc');
    }
  }
  const { error: foreignUpload } = await d2.storage.from('driver-docs').upload(`${d1.uid}/x/evil.jpg`, JPEG, { contentType: 'image/jpeg' });
  check(!!foreignUpload, 'driver cannot upload into another driver folder');
  const { error: clientReadsDoc } = await client.storage.from('driver-docs').createSignedUrl(`${d1.uid}/${types[0].id}/page1.jpg`, 60);
  check(!!clientReadsDoc, 'client cannot read driver documents');
  const { data: dispReadsDoc } = await disp.storage.from('driver-docs').createSignedUrl(`${d1.uid}/${types[0].id}/page1.jpg`, 60);
  check(!!dispReadsDoc?.signedUrl, 'dispatcher can open driver documents (signed URL)');
  check(must(await d1.from('driver_profiles').select('verification_status').eq('driver_id', d1.uid).single(), 'v').verification_status === 'pending',
    'documents submitted => pending review');

  console.log('Dispatcher verifies documents (BR-3)');
  const pendingDocs = must(await disp.from('driver_documents').select('id, driver_id').eq('status', 'pending'), 'docs');
  for (const doc of pendingDocs) must(await disp.rpc('staff_review_document', { p_doc: doc.id, p_approve: true }), 'approve');
  for (const [c] of drivers) {
    check(must(await c.from('driver_profiles').select('verification_status').eq('driver_id', c.uid).single(), 'v').verification_status === 'verified',
      'driver verified after approval');
  }
  const approvedPath = `${d1.uid}/${types[0].id}/page1.jpg`;
  const { error: overwrite } = await d1.storage.from('driver-docs').upload(approvedPath, Buffer.from('other'), { contentType: 'image/jpeg', upsert: true });
  check(!!overwrite, 'B-1: an approved document file cannot be replaced');

  console.log('Order: create, import cars from "Excel", car documents, publish (A-4..A-7)');
  const loc = must(await disp.from('locations').select('id, name'), 'locations');
  const byEn = (n) => loc.find((l) => l.name.en === n).id;
  const clientRow = must(await disp.from('clients').select('id').eq('email', 'client@avtovoz.demo').single(), 'client');

  console.log('First come (Dec 2026): the first driver to take an order carries it; refusal after the deposit forfeits it');
  must(await admin.from('settings').update({ value: 'first_come' }).eq('key', 'order_mode'), 'first come on');
  const me = must(await disp.from('profiles').select('id').eq('id', disp.uid).single(), 'me');
  must(await disp.rpc('staff_set_phone', { p_user: me.id, p_phone: '+7 701 555 44 33' }), 'manager phone');
  must(await disp.from('clients').update({ manager_id: disp.uid }).eq('id', clientRow.id), 'client manager');
  const fcOrder = must(await disp.from('orders').insert({
    client_id: clientRow.id, origin_id: byEn('Khorgos'), destination_id: byEn('Mashhad'),
    loading_at: new Date(Date.now() + 3 * 864e5).toISOString(), rate_per_unit: 40000,
  }).select('id').single(), 'fc order');
  const fcView = must(await disp.from('v_orders').select('manager_id').eq('id', fcOrder.id).single(), 'fc view');
  check(fcView.manager_id === disp.uid, "the order gets the client's manager");
  must(await disp.rpc('staff_import_cars', { p_order: fcOrder.id, p_cars: [
    { vin: 'LVVDB21B100000001', make: 'Chery', model: 'Tiggo 4', year: 2025 },
    { vin: 'LVVDB21B100000002', make: 'Chery', model: 'Tiggo 4', year: 2025 },
  ] }), 'fc cars');
  must(await disp.rpc('staff_publish_order', { p_order: fcOrder.id }), 'fc publish');
  const fcTypes = async (c) => must(await c.from('notifications').select('type, params'), 'notifs')
    .filter((n) => n.params?.order_id === fcOrder.id).map((n) => n.type);
  check((await fcTypes(d1)).includes('order_published') && (await fcTypes(d2)).includes('order_published'),
    'every suitable free driver gets a push about the new order');
  const fb1 = must(await d1.rpc('driver_book', { p_order: fcOrder.id }), 'd1 takes');
  await expectError(d2.rpc('driver_book', { p_order: fcOrder.id }), 'NO_CAPACITY', 'the second driver is too late');
  await expectError(d2.rpc('driver_join_reserve', { p_order: fcOrder.id }), 'RESERVE_DISABLED', 'no reserve in first come');
  check(!must(await d2.rpc('orders_feed'), 'feed').some((o) => o.id === fcOrder.id), 'a taken order leaves the feed of others');
  let my = must(await d1.rpc('driver_my_bookings'), 'my').find((b) => b.id === fb1);
  check(my.first_come === true && my.manager_phone === null, "manager's number is hidden before the deposit is confirmed");
  const fcPath = `${d1.uid}/${fb1}/kaspi.jpg`;
  must(await d1.storage.from('receipts').upload(fcPath, JPEG, { contentType: 'image/jpeg', upsert: true }), 'fc receipt upload');
  must(await d1.rpc('driver_submit_receipt', { p_booking: fb1, p_path: fcPath }), 'fc receipt');
  must(await disp.rpc('staff_review_receipt', { p_booking: fb1, p_approve: true }), 'fc confirm');
  my = must(await d1.rpc('driver_my_bookings'), 'my').find((b) => b.id === fb1);
  check(my.manager_phone === '77015554433', "after the deposit the driver sees the manager's number");
  const fcPreview = must(await d1.rpc('driver_cancel_preview', { p_booking: fb1 }), 'preview');
  check(fcPreview.first_come === true && fcPreview.refundable === false, 'refusing after the deposit: the deposit will not be returned');
  must(await d1.rpc('driver_cancel_booking', { p_booking: fb1 }), 'd1 refuses');
  const fcDep = must(await disp.from('deposits').select('status').eq('booking_id', fb1).single(), 'fc deposit');
  check(fcDep.status === 'forfeited', 'the deposit is forfeited');
  check((await fcTypes(admin)).includes('driver_refused'), 'the owner gets a push that the driver refused');
  check((await fcTypes(d2)).includes('order_reopened'), 'the order is published again for the other drivers');
  check(must(await d2.rpc('orders_feed'), 'feed').some((o) => o.id === fcOrder.id && o.free_capacity === 2), 'the order is back in the feed');
  must(await disp.rpc('staff_cancel_order', { p_order: fcOrder.id, p_reason: 'E2E first come' }), 'fc cancel');
  // The rest of this file is the TZ section 5 scenario: queue by receipts and the reserve.
  must(await admin.from('settings').update({ value: 'queue' }).eq('key', 'order_mode'), 'queue mode');
  const order = must(await disp.from('orders').insert({
    client_id: clientRow.id, origin_id: byEn('Khorgos'), destination_id: byEn('Tehran'), transit_countries: ['UZ', 'TM'],
    loading_at: new Date(Date.now() + 5 * 864e5).toISOString(), rate_per_unit: 50000, notes: 'E2E demo order',
  }).select('id, number').single(), 'order');
  const models = [['Chery', 'Tiggo 7 Pro'], ['Haval', 'Jolion'], ['Geely', 'Monjaro'], ['Changan', 'UNI-K'], ['JAC', 'JS4']];
  const cars = Array.from({ length: 10 }, (_, i) => ({
    vin: `LVVDB21B${String(i + 1).padStart(9, '0')}`, make: models[i % 5][0], model: models[i % 5][1], year: 2025, color: i % 2 ? 'White' : 'Black',
  }));
  const dry = must(await disp.rpc('staff_import_cars', { p_order: order.id, p_cars: [...cars, { vin: 'BAD' }], p_dry_run: true }), 'dry');
  check(dry.errors.length === 1 && dry.errors[0].error === 'INVALID_VIN', 'import preview catches invalid VIN');
  const imp = must(await disp.rpc('staff_import_cars', { p_order: order.id, p_cars: cars }), 'import');
  check(imp.inserted === 10, 'imported 10 cars');
  const carRows = must(await disp.from('cars').select('id, seq, vin').eq('order_id', order.id).order('seq'), 'cars');
  const docPath = `${order.id}/${carRows[0].id}/invoice.pdf`;
  must(await disp.storage.from('car-docs').upload(docPath, PDF, { contentType: 'application/pdf', upsert: true }), 'car doc');
  must(await disp.from('car_documents').insert({ car_id: carRows[0].id, title: 'Invoice.pdf', storage_path: docPath }), 'car doc row');
  must(await disp.rpc('staff_publish_order', { p_order: order.id }), 'publish');

  console.log('Queue, deposits, reserve (BR-9..BR-17)');
  const feed = must(await d1.rpc('orders_feed'), 'feed');
  check(feed.some((o) => o.id === order.id && o.free_capacity === 10), 'driver sees the order with 10 free places');
  const { error: driverSeesCarsEarly } = await d1.from('cars').select('id').eq('order_id', order.id);
  const earlyCars = must(await d1.from('cars').select('id').eq('order_id', order.id), 'early cars');
  check(!driverSeesCarsEarly && earlyCars.length === 0, 'driver does not see car list/docs before confirmation (BR-8)');
  const b2 = must(await d2.rpc('driver_book', { p_order: order.id }), 'book d2');
  const b1 = must(await d1.rpc('driver_book', { p_order: order.id }), 'book d1');
  await expectError(d3.rpc('driver_book', { p_order: order.id }), 'NO_CAPACITY', 'third truck: no capacity');
  const b3 = must(await d3.rpc('driver_join_reserve', { p_order: order.id }), 'reserve d3');
  for (const [c, b] of [[d1, b1], [d2, b2]]) { // d1 pays first => #1
    const path = `${c.uid}/${b}/kaspi.jpg`;
    must(await c.storage.from('receipts').upload(path, JPEG, { contentType: 'image/jpeg', upsert: true }), 'receipt upload');
    must(await c.rpc('driver_submit_receipt', { p_booking: b, p_path: path }), 'receipt');
  }
  const queue = must(await disp.from('v_queue').select('id, queue_no, status').eq('order_id', order.id), 'queue');
  check(queue.find((q) => q.id === b1).queue_no === 1, 'queue order = receipt time (d1 #1)');
  const { data: dispReceipt } = await disp.storage.from('receipts').createSignedUrl(`${d1.uid}/${b1}/kaspi.jpg`, 60);
  check(!!dispReceipt?.signedUrl, 'dispatcher opens the receipt');
  for (const b of [b1, b2]) must(await disp.rpc('staff_review_receipt', { p_booking: b, p_approve: true }), 'confirm');
  const trips = must(await disp.from('v_trips').select('id, driver_id, cars_count, queue_no').eq('order_id', order.id), 'trips');
  const t1 = trips.find((t) => t.driver_id === d1.uid), t2 = trips.find((t) => t.driver_id === d2.uid);
  check(t1.cars_count === 8 && t2.cars_count === 2, 'distribution 8 + 2 by queue order (BR-23)');
  const myCars = must(await d1.from('cars').select('id, seq, car_documents(storage_path)').eq('order_id', order.id), 'my cars');
  check(myCars.length === 8, 'driver #1 sees exactly his 8 cars');
  const { data: carDocUrl } = await d1.storage.from('car-docs').createSignedUrl(docPath, 60);
  check(!!carDocUrl?.signedUrl, 'driver #1 can download documents of his car');
  const { error: d2CarDoc } = await d2.storage.from('car-docs').createSignedUrl(docPath, 60);
  check(!!d2CarDoc, 'driver #2 cannot download documents of a car not in his trip');

  console.log('Prices are hidden from the client (B-4)');
  const { error: rateErr } = await client.from('orders').select('rate_per_unit').eq('id', order.id);
  check(!!rateErr, 'client cannot read rate_per_unit (ex rate_per_car) from orders');
  const cOrder = must(await client.from('v_orders').select('rate_per_car, deposit_amount, notes').eq('id', order.id).single(), 'v_orders');
  check(cOrder.rate_per_car === null && cOrder.deposit_amount === null && cOrder.notes === null, 'v_orders hides rate, deposit and notes from the client');
  const dOrder = must(await disp.from('v_orders').select('rate_per_car, notes').eq('id', order.id).single(), 'v_orders staff');
  check(Number(dOrder.rate_per_car) === 50000 && dOrder.notes === 'E2E demo order', 'dispatcher still sees rate and notes');
  const events = [];
  const channel = client.channel('b4').on('postgres_changes',
    { event: 'UPDATE', schema: 'public', table: 'trips', filter: `order_id=eq.${order.id}` }, (p) => events.push(p.new));
  await new Promise((res) => channel.subscribe((st) => st === 'SUBSCRIBED' && res()));
  await new Promise((r) => setTimeout(r, 3000)); // first Realtime join after a restart needs a moment
  must(await disp.rpc('staff_set_trip_rate', { p_trip: t2.id, p_amount: 123456 }), 'set rate');
  for (let i = 0; i < 40 && !events.length; i++) await new Promise((r) => setTimeout(r, 250));
  check(events.length > 0, 'Realtime: client receives live trip updates');
  check(events.length > 0 && !('rate_override' in events[0]) && !Object.values(events[0]).includes(123456),
        'Realtime: the update does not carry the rate (column privileges are respected)');
  await client.removeChannel(channel);
  must(await disp.rpc('staff_set_trip_rate', { p_trip: t2.id, p_amount: null }), 'reset rate');

  console.log('Trip with GPS, borders, videos (BR-26..BR-28)');
  await expectError(d1.rpc('driver_set_trip_status', { p_trip: t1.id, p_status: 'in_transit' }), 'INVALID_TRANSITION', 'cannot skip steps');
  must(await d1.rpc('driver_set_trip_status', { p_trip: t1.id, p_status: 'to_loading', p_lat: 44.21, p_lon: 80.40 }), 'to_loading');
  must(await d1.rpc('driver_set_trip_status', { p_trip: t1.id, p_status: 'at_loading', p_lat: 44.21, p_lon: 80.40 }), 'at_loading');
  await expectError(d1.rpc('driver_set_trip_status', { p_trip: t1.id, p_status: 'in_transit' }), 'VIDEO_REQUIRED', 'loaded requires video');
  const vLoad = `${t1.id}/loading/v1.mp4`;
  await expectError(d1.rpc('driver_add_media', { p_trip: t1.id, p_kind: 'loading_video', p_path: vLoad, p_recorded_at: new Date().toISOString() }),
    'FILE_NOT_UPLOADED', 'a video is registered only after the file is in storage (S-1)');
  const tiny = `${t1.id}/loading/tiny.mp4`;
  must(await d1.storage.from('trip-media').upload(tiny, Buffer.from('ftyp'), { contentType: 'video/mp4', upsert: true }), 'tiny upload');
  await expectError(d1.rpc('driver_add_media', { p_trip: t1.id, p_kind: 'loading_video', p_path: tiny, p_recorded_at: new Date().toISOString() }),
    'FILE_TOO_SMALL', 'an empty video is refused (S-1)');
  const { error: d2Video } = await d2.storage.from('trip-media').upload(`${t1.id}/loading/evil.mp4`, MP4, { contentType: 'video/mp4' });
  check(!!d2Video, 'another driver cannot upload videos into this trip');
  must(await d1.storage.from('trip-media').upload(vLoad, MP4, { contentType: 'video/mp4', upsert: true }), 'video upload');
  must(await d1.rpc('driver_add_media', { p_trip: t1.id, p_kind: 'loading_video', p_path: vLoad, p_recorded_at: new Date().toISOString(), p_lat: 44.21, p_lon: 80.40, p_duration: 14.8, p_size: MP4.length }), 'media');
  // multicargo: + 1..4 photos of the waybill / CMR
  await expectError(d1.rpc('driver_set_trip_status', { p_trip: t1.id, p_status: 'in_transit' }), 'WAYBILL_REQUIRED', 'loaded requires a waybill photo too');
  const wLoad = `${t1.id}/loading/waybill_1.jpg`;
  must(await d1.storage.from('trip-media').upload(wLoad, JPEG_PHOTO, { contentType: 'image/jpeg', upsert: true }), 'waybill upload');
  must(await d1.rpc('driver_add_media', { p_trip: t1.id, p_kind: 'loading_waybill', p_path: wLoad, p_recorded_at: new Date().toISOString() }), 'waybill');
  must(await d1.rpc('driver_set_trip_status', { p_trip: t1.id, p_status: 'in_transit', p_lat: 44.21, p_lon: 80.40 }), 'in_transit');
  const start = Date.now() - route.length * 6 * 3600e3;
  const points = route.map(([lat, lon], i) => ({ t: new Date(start + i * 6 * 3600e3).toISOString(), lat, lon, acc: 10, spd: 70, bat: 90 - i }));
  check(must(await d1.rpc('ingest_locations', { p_trip: t1.id, p_points: points.slice(0, 8) }), 'ingest') === 8, 'GPS batch #1 stored');
  check(must(await d1.rpc('ingest_locations', { p_trip: t1.id, p_points: points }), 'ingest2') === route.length - 8, 'offline resend: only new points stored');
  for (const c of ['UZ', 'TM', 'IR']) must(await d1.rpc('driver_log_border', { p_trip: t1.id, p_country: c }), 'border');
  must(await d1.rpc('driver_set_trip_status', { p_trip: t1.id, p_status: 'arrived', p_lat: 35.69, p_lon: 51.39 }), 'arrived');
  const vUnload = `${t1.id}/unloading/v2.mp4`;
  must(await d1.storage.from('trip-media').upload(vUnload, MP4, { contentType: 'video/mp4', upsert: true }), 'video2');
  must(await d1.rpc('driver_add_media', { p_trip: t1.id, p_kind: 'unloading_video', p_path: vUnload, p_recorded_at: new Date().toISOString(), p_lat: 35.69, p_lon: 51.39, p_duration: 15 }), 'media2');
  const wUnload = `${t1.id}/unloading/cmr_1.jpg`;
  must(await d1.storage.from('trip-media').upload(wUnload, JPEG_PHOTO, { contentType: 'image/jpeg', upsert: true }), 'cmr upload');
  must(await d1.rpc('driver_add_media', { p_trip: t1.id, p_kind: 'unloading_waybill', p_path: wUnload, p_recorded_at: new Date().toISOString() }), 'cmr');
  must(await d1.rpc('driver_set_trip_status', { p_trip: t1.id, p_status: 'unloaded', p_lat: 35.69, p_lon: 51.39 }), 'unloaded');

  console.log('Client: live data, videos, acceptance (C-2..C-6)');
  const cTrips = must(await client.from('v_trips').select('id, status, rate, driver_name, tractor_plate, last_lat').eq('order_id', order.id), 'client trips');
  check(cTrips.length === 2 && cTrips.every((t) => t.rate === null), 'client sees both trucks, not the driver pay');
  check(cTrips.find((t) => t.id === t1.id).last_lat === 35.69, 'client sees the latest position');
  check(must(await client.rpc('trip_track', { p_trip: t1.id }), 'track').length === route.length, 'client gets the whole track');
  const { data: vidUrl } = await client.storage.from('trip-media').createSignedUrl(vLoad, 60);
  check(!!vidUrl?.signedUrl, 'client opens the loading video');
  const cNotifs = must(await client.from('notifications').select('type'), 'notifs').map((n) => n.type);
  check(['trip_loaded', 'trip_border', 'trip_arrived', 'trip_unloaded'].every((t) => cNotifs.includes(t)), 'client received loaded/border/arrived/unloaded notifications');
  must(await client.rpc('client_decide_trip', { p_trip: t1.id, p_accept: true }), 'accept');
  const payout = must(await disp.from('v_payouts').select('*').eq('trip_id', t1.id).single(), 'payout');
  check(Number(payout.total) === 8 * 50000 + 5000, 'payout = 8 x 50 000 + 5 000 deposit (BR-21)');
  must(await disp.rpc('staff_mark_payout_paid', { p_payout: payout.id, p_comment: 'Kaspi перевод' }), 'paid');
  const d1Book = must(await d1.rpc('driver_my_bookings'), 'my').find((b) => b.id === b1);
  check(d1Book.payout_status === 'paid' && d1Book.status === 'completed', 'driver sees completed trip and paid payout');

  console.log('Cancellation >= 72h and reserve offer (BR-16, BR-18)');
  const preview = must(await d2.rpc('driver_cancel_preview', { p_booking: b2 }), 'preview');
  check(preview.refundable === true, 'preview says deposit will be refunded');
  check(must(await d2.rpc('driver_cancel_booking', { p_booking: b2 }), 'cancel').deposit_status === 'to_refund', 'cancel >=72h => deposit to refund');
  const b3row = must(await d3.rpc('driver_my_bookings'), 'my3').find((b) => b.id === b3);
  check(b3row.status === 'reserve_offered', 'first reservist got the offer');
  const report = must(await disp.rpc('staff_trip_report', { p_trip: t1.id }), 'report');
  check(report.cars.length === 8 && report.media.length === 4 && report.events.length >= 9, 'trip report has cars, videos, waybill photos and timeline');
  check((await disp.rpc('staff_dashboard')).data.deposits_to_refund >= 1, 'dashboard shows deposits to refund');
  // review P-1, C-5, P-8
  const inbox = must(await disp.rpc('staff_inbox'), 'inbox');
  check(inbox.some((i) => i.kind === 'refund' && i.booking_id === b2), 'inbox lists the deposit to return');
  const cReport = must(await client.rpc('client_trip_report', { p_trip: t1.id }), 'client report');
  check(cReport.for_client === true && cReport.cars.length === 8 && !('deposit' in cReport) && !('payout' in cReport),
    'client downloads the trip report without deposit and payout');
  must(await disp.rpc('staff_add_trip_note', { p_trip: t1.id, p_body: 'Водитель звонил: всё в порядке' }), 'note');
  check(must(await client.from('trip_notes').select('id'), 'client notes').length === 0, 'the client does not see dispatcher notes');

  // ===================================================================== multicargo (docs/MULTICARGO_DESIGN.md)
  console.log('100 t of cement on curtain-siders: 22+22+20+25+22 => plans 22/22/20/25/11');
  const tentSpec = [['77000000021', 'Жумабаев Нурлан', '101TNT02', 22], ['77000000022', 'Ким Виктор', '102TNT02', 22],
    ['77000000023', 'Омаров Руслан', '103TNT02', 20], ['77000000024', 'Петров Олег', '104TNT02', 25],
    ['77000000025', 'Садыков Дамир', '105TNT02', 22]];
  const tents = [];
  for (const [phone, name, plate, payload] of tentSpec) {
    const c = await login(phone, name);
    must(await c.rpc('driver_save_profile', { p_full_name: name, p_citizenship: 'KZ', p_extra_contact: null, p_accept_terms: true }), 'profile');
    await expectError(c.rpc('driver_save_truck', { p_tractor_plate: plate, p_trailer_plate: `${plate}P`, p_model: 'Volvo FH + Krone',
      p_body_type: bodyId('tent') }), 'VALIDATION', `${name}: a curtain-sider needs payload, volume and pallets`);
    must(await c.rpc('driver_save_truck', { p_tractor_plate: plate, p_trailer_plate: `${plate}P`, p_model: 'Volvo FH + Krone',
      p_body_type: bodyId('tent'), p_payload_t: payload, p_volume_m3: 86, p_pallets: 33 }), 'tent truck');
    for (const t of docsFor('tent')) {
      const path = `${c.uid}/${t.id}/page1.jpg`;
      must(await c.storage.from('driver-docs').upload(path, JPEG, { contentType: 'image/jpeg', upsert: true }), 'upload doc');
      must(await c.rpc('driver_submit_document', { p_type_id: t.id, p_files: [path], p_expires_at: '2030-01-01' }), 'submit doc');
    }
    tents.push(c);
  }
  check(docsFor('tent').some((t) => t.code === 'semitrailer_registration') && !docsFor('tent').some((t) => t.code === 'trailer_registration'),
    'a curtain-sider uploads the semi-trailer registration, not the car-carrier one');
  const reefer = await login('77000000026', 'Юсупов Азамат');
  must(await reefer.rpc('driver_save_profile', { p_full_name: 'Юсупов Азамат', p_citizenship: 'UZ', p_extra_contact: null, p_accept_terms: true }), 'profile');
  must(await reefer.rpc('driver_save_truck', { p_tractor_plate: '01R777UZ', p_trailer_plate: '01R778UZ', p_model: 'DAF XF + Schmitz',
    p_body_type: bodyId('reefer'), p_payload_t: 20, p_volume_m3: 80, p_pallets: 33 }), 'reefer truck');
  for (const t of docsFor('reefer')) {
    const path = `${reefer.uid}/${t.id}/page1.jpg`;
    must(await reefer.storage.from('driver-docs').upload(path, JPEG, { contentType: 'image/jpeg', upsert: true }), 'upload doc');
    must(await reefer.rpc('driver_submit_document', { p_type_id: t.id, p_files: [path], p_expires_at: '2030-01-01' }), 'submit doc');
  }
  for (const doc of must(await disp.from('driver_documents').select('id').eq('status', 'pending'), 'docs')) {
    must(await disp.rpc('staff_review_document', { p_doc: doc.id, p_approve: true }), 'approve');
  }
  const verifiedNow = must(await disp.from('v_drivers').select('verification_status, body_code').in('id', [...tents, reefer].map((c) => c.uid)), 'v');
  check(verifiedNow.length === 6 && verifiedNow.every((d) => d.verification_status === 'verified'), 'five curtain-siders and a reefer verified');

  const cement = must(await disp.from('orders').insert({
    client_id: clientRow.id, origin_id: byEn('Almaty'), destination_id: byEn('Tashkent'), transit_countries: [],
    loading_at: new Date(Date.now() + 4 * 864e5).toISOString(), rate_per_unit: 12000,
    cargo_kind: 'general', unit: 't', quantity: 100, cargo_name: 'Цемент М500 (мешки)', cargo_weight_t: 100,
    body_type_ids: [bodyId('tent')], notes: 'E2E: 100 t of cement',
  }).select('id, number').single(), 'cement order');
  await expectError(disp.from('cars').insert({ order_id: cement.id, vin: 'LVVDB21B000000099' }), 'NOT_CARS_ORDER', 'general cargo has no VIN list');
  must(await disp.rpc('staff_publish_order', { p_order: cement.id }), 'publish cement');
  const tentFeed = must(await tents[0].rpc('orders_feed'), 'tent feed').find((o) => o.id === cement.id);
  check(Number(tentFeed?.my_capacity) === 22 && Number(tentFeed?.free_capacity) === 100 && tentFeed?.unit === 't',
    'curtain-sider sees the order: "your truck takes up to 22 t", 100 t free');
  check(!must(await reefer.rpc('orders_feed'), 'reefer feed').some((o) => o.id === cement.id), 'the reefer does not see a curtain-sider order');
  await expectError(reefer.rpc('driver_book', { p_order: cement.id }), 'BODY_NOT_ALLOWED', 'the reefer cannot book it');
  check(!must(await d1.rpc('orders_feed'), 'car feed').some((o) => o.unit === 't'), 'a car carrier (no payload) sees no orders in tonnes');

  const tentBookings = [];
  for (const c of tents) {
    const b = must(await c.rpc('driver_book', { p_order: cement.id }), 'book tent');
    const path = `${c.uid}/${b}/kaspi.jpg`;
    must(await c.storage.from('receipts').upload(path, JPEG, { contentType: 'image/jpeg', upsert: true }), 'receipt');
    must(await c.rpc('driver_submit_receipt', { p_booking: b, p_path: path }), 'receipt rpc');
    must(await disp.rpc('staff_review_receipt', { p_booking: b, p_approve: true }), 'confirm');
    tentBookings.push(b);
  }
  const cemOrder = must(await disp.from('v_orders').select('status, free_capacity, quantity').eq('id', cement.id).single(), 'cement row');
  check(cemOrder.status === 'staffed' && Number(cemOrder.free_capacity) === 0, 'order staffed: 111 t of capacity >= 100 t (BR-13)');
  const plans = () => disp.from('v_trips').select('id, driver_id, planned_qty, capacity, queue_no').eq('order_id', cement.id).order('queue_no');
  const cemTrips = must(await plans(), 'cement trips');
  check(cemTrips.map((t) => Number(t.planned_qty)).join('/') === '22/22/20/25/11', 'plans by truck 22/22/20/25/11 (BR-23)');
  await expectError(disp.rpc('staff_set_trip_plan', { p_trip: cemTrips[4].id, p_qty: 30 }), 'CAPACITY_EXCEEDED', 'plan cannot exceed the truck');
  must(await disp.rpc('staff_set_trip_plan', { p_trip: cemTrips[4].id, p_qty: 10 }), 'edit plan');
  check(Number(must(await plans(), 'p').at(-1).planned_qty) === 10, 'dispatcher changed the plan of truck #5 to 10 t (BR-24)');
  must(await disp.rpc('staff_reset_distribution', { p_order: cement.id }), 'reset');
  check(must(await plans(), 'p').map((t) => Number(t.planned_qty)).join('/') === '22/22/20/25/11', 'auto plans restored');

  console.log('Loaded: video + waybill photo (offline retry), fact and seal');
  const [tn1] = tents;
  const ct1 = cemTrips.find((t) => t.driver_id === tn1.uid);
  must(await tn1.rpc('driver_set_trip_status', { p_trip: ct1.id, p_status: 'to_loading' }), 'to_loading');
  must(await tn1.rpc('driver_set_trip_status', { p_trip: ct1.id, p_status: 'at_loading' }), 'at_loading');
  const cv = `${ct1.id}/loading/v.mp4`;
  must(await tn1.storage.from('trip-media').upload(cv, MP4, { contentType: 'video/mp4' }), 'video');
  must(await tn1.rpc('driver_add_media', { p_trip: ct1.id, p_kind: 'loading_video', p_path: cv, p_recorded_at: new Date().toISOString(), p_duration: 15 }), 'video rpc');
  await expectError(tn1.rpc('driver_set_trip_status', { p_trip: ct1.id, p_status: 'in_transit' }), 'WAYBILL_REQUIRED', 'video without a waybill photo is rejected');
  const cw = `${ct1.id}/loading/waybill_a.jpg`;
  must(await tn1.storage.from('trip-media').upload(cw, JPEG_PHOTO, { contentType: 'image/jpeg' }), 'photo');
  const takenOffline = new Date(Date.now() - 40 * 60e3).toISOString();
  const m1 = must(await tn1.rpc('driver_add_media', { p_trip: ct1.id, p_kind: 'loading_waybill', p_path: cw, p_recorded_at: takenOffline }), 'photo rpc');
  const { error: dupUpload } = await tn1.storage.from('trip-media').upload(cw, JPEG_PHOTO, { contentType: 'image/jpeg' });
  const m2 = must(await tn1.rpc('driver_add_media', { p_trip: ct1.id, p_kind: 'loading_waybill', p_path: cw, p_recorded_at: takenOffline }), 'retry');
  check(!!dupUpload && m1 === m2, 'offline queue retry: the file is immutable and the photo is registered once');
  must(await tn1.rpc('driver_set_trip_status', { p_trip: ct1.id, p_status: 'in_transit', p_loaded_qty: 21.5, p_seal_no: 'KZ 004512' }), 'loaded');
  const ct1row = must(await disp.from('v_trips').select('loaded_qty, seal_no, status').eq('id', ct1.id).single(), 'trip');
  check(ct1row.status === 'in_transit' && Number(ct1row.loaded_qty) === 21.5 && ct1row.seal_no === 'KZ 004512', 'fact 21.5 t and seal stored (BR-42)');
  check(Number(must(await plans(), 'p').at(-1).planned_qty) === 11.5, 'the last truck is re-planned to 11.5 t after the fact');

  console.log('Client: progress and waybill photos');
  const cCem = must(await client.from('v_orders').select('trips_moving, trips_count, qty_moving, quantity, cargo_name, rate_per_unit').eq('id', cement.id).single(), 'client cement');
  check(cCem.trips_moving === 1 && cCem.trips_count === 5 && Number(cCem.qty_moving) === 21.5 && Number(cCem.quantity) === 100,
    'client: 1 of 5 trucks on the way, 21.5 of 100 t');
  check(cCem.rate_per_unit === null, 'client never sees the rate');
  const { data: photoUrl } = await client.storage.from('trip-media').createSignedUrl(cw, 60);
  check(!!photoUrl?.signedUrl, 'client opens the waybill photo of his trip');
  const { error: parsPhoto } = await pars.storage.from('trip-media').createSignedUrl(cw, 60);
  check(!!parsPhoto, 'another client cannot open it');

  console.log('Amounts switched off (BR-43): no rates anywhere, deposit stays, payout "settled"');
  must(await admin.from('settings').update({ value: false }).eq('key', 'prices_enabled'), 'prices off');
  const offFeed = must(await tents[1].rpc('orders_feed'), 'feed').find((o) => o.id === cement.id);
  const offOrder = must(await tents[1].from('v_orders').select('rate_per_unit, rate_per_car, deposit_amount').eq('id', cement.id).single(), 'v_orders');
  check((offFeed === undefined || offFeed.rate_per_unit === null) && offOrder.rate_per_unit === null && offOrder.rate_per_car === null
    && Number(offOrder.deposit_amount) === 5000, 'driver: no rate in feed / v_orders, the deposit is still shown');
  check(must(await tn1.from('v_trips').select('rate').eq('id', ct1.id).single(), 'rate').rate === null, 'driver: no trip rate');
  await expectError(disp.rpc('staff_set_trip_rate', { p_trip: ct1.id, p_amount: 1000 }), 'PRICES_DISABLED', 'rate override rejected');
  must(await tn1.rpc('driver_set_trip_status', { p_trip: ct1.id, p_status: 'arrived' }), 'arrived');
  const cuv = `${ct1.id}/unloading/v.mp4`, cuw = `${ct1.id}/unloading/cmr.jpg`;
  must(await tn1.storage.from('trip-media').upload(cuv, MP4, { contentType: 'video/mp4' }), 'v');
  must(await tn1.storage.from('trip-media').upload(cuw, JPEG_PHOTO, { contentType: 'image/jpeg' }), 'p');
  must(await tn1.rpc('driver_add_media', { p_trip: ct1.id, p_kind: 'unloading_video', p_path: cuv, p_recorded_at: new Date().toISOString() }), 'v');
  must(await tn1.rpc('driver_add_media', { p_trip: ct1.id, p_kind: 'unloading_waybill', p_path: cuw, p_recorded_at: new Date().toISOString() }), 'p');
  must(await tn1.rpc('driver_set_trip_status', { p_trip: ct1.id, p_status: 'unloaded' }), 'unloaded');
  must(await client.rpc('client_decide_trip', { p_trip: ct1.id, p_accept: true }), 'accept');
  const cPay = must(await disp.from('v_payouts').select('*').eq('trip_id', ct1.id).single(), 'payout');
  check(cPay.rate_amount === null && Number(cPay.total) === 5000, 'payout without an amount: only the deposit returns');
  const cRep = must(await disp.rpc('staff_trip_report', { p_trip: ct1.id }), 'report');
  check(cRep.prices_enabled === false && cRep.trip.rate === null && cRep.order.rate_per_unit === null, 'PDF data without a rate');
  must(await disp.rpc('staff_mark_payout_settled', { p_payout: cPay.id }), 'settled');
  const tnBook = must(await tn1.rpc('driver_my_bookings'), 'my').find((b) => b.trip_id === ct1.id);
  check(tnBook.payout_status === 'paid' && !!tnBook.payout_settled_at && tnBook.rate === null, 'driver sees "Settled" without an amount');
  must(await admin.from('settings').update({ value: true }).eq('key', 'prices_enabled'), 'prices back on');
  must(await admin.from('settings').update({ value: 'first_come' }).eq('key', 'order_mode'), 'first come back on');

  // ===================================================================== tracking (docs/TRACKING_DESIGN.md)
  console.log('Tracking: GPS through a checkpoint marks the border, the client sees it, a link without login (T-2, T-6)');
  const trkOrder = must(await disp.from('orders').insert({
    client_id: clientRow.id, origin_id: byEn('Almaty'), destination_id: byEn('Tashkent'), transit_countries: [],
    loading_at: new Date(Date.now() + 2 * 864e5).toISOString(), rate_per_unit: 45000, notes: 'E2E: tracking',
  }).select('id, number').single(), 'tracking order');
  must(await disp.rpc('staff_import_cars', { p_order: trkOrder.id, p_cars: [
    { vin: 'LVVDB21B200000001', make: 'Haval', model: 'H6', year: 2025 },
    { vin: 'LVVDB21B200000002', make: 'Haval', model: 'H6', year: 2025 },
  ] }), 'tracking cars');
  must(await disp.rpc('staff_publish_order', { p_order: trkOrder.id }), 'tracking publish');
  const tb = must(await d2.rpc('driver_book', { p_order: trkOrder.id }), 'd2 takes the tracking order');
  const tbPath = `${d2.uid}/${tb}/kaspi.jpg`;
  must(await d2.storage.from('receipts').upload(tbPath, JPEG, { contentType: 'image/jpeg', upsert: true }), 'tracking receipt upload');
  must(await d2.rpc('driver_submit_receipt', { p_booking: tb, p_path: tbPath }), 'tracking receipt');
  must(await disp.rpc('staff_review_receipt', { p_booking: tb, p_approve: true }), 'tracking confirm');
  const tt = must(await disp.from('v_trips').select('id').eq('order_id', trkOrder.id).single(), 'tracking trip');
  must(await d2.rpc('driver_set_trip_status', { p_trip: tt.id, p_status: 'to_loading', p_lat: 43.24, p_lon: 76.89 }), 'to_loading');
  must(await d2.rpc('driver_set_trip_status', { p_trip: tt.id, p_status: 'at_loading', p_lat: 43.24, p_lon: 76.89 }), 'at_loading');
  for (const [kind, file, body, type] of [['loading_video', 'v.mp4', MP4, 'video/mp4'], ['loading_waybill', 'cmr.jpg', JPEG_PHOTO, 'image/jpeg']]) {
    const p = `${tt.id}/loading/${file}`;
    must(await d2.storage.from('trip-media').upload(p, body, { contentType: type, upsert: true }), `tracking ${kind}`);
    must(await d2.rpc('driver_add_media', { p_trip: tt.id, p_kind: kind, p_path: p, p_recorded_at: new Date().toISOString() }), kind);
  }
  must(await d2.rpc('driver_set_trip_status', { p_trip: tt.id, p_status: 'in_transit', p_lat: 43.24, p_lon: 76.89 }), 'in_transit');
  const cp = must(await d2.from('checkpoints').select('id, lat, lon, name').eq('code', 'kz_uz_zhibek_zholy').single(), 'checkpoint');
  // GPS points must be after "loaded" and not in the future: take them a second apart from now on
  const t0 = Date.now() + 500;
  const at = (s, km) => ({ t: new Date(t0 + s * 1000).toISOString(), lat: cp.lat + km / 111.2, lon: cp.lon, acc: 10, spd: 40, bat: 70 });
  const sleepUntil = async (ms) => { while (Date.now() < ms) await new Promise((r) => setTimeout(r, 100)); };
  await sleepUntil(t0 + 3500);
  check(must(await d2.rpc('ingest_locations', { p_trip: tt.id, p_points: [at(1, 20), at(2, 1), at(3, 0.2)] }), 'approach') === 3,
    'GPS batch approaching the Zhibek Zholy checkpoint stored');
  let ct = must(await client.from('v_trips').select('client_stage, at_checkpoint, last_border').eq('id', tt.id).single(), 'client trip');
  check(ct.client_stage === 'at_border' && ct.at_checkpoint?.checkpoint_id === cp.id,
    'client sees the truck "at the border", at Zhibek Zholy (T-2, G-2)');
  const tripNotifs = async (c, type) => must(await c.from('notifications').select('type, params'), 'notifs')
    .filter((n) => n.params?.trip_id === tt.id && n.type === type);
  check((await tripNotifs(client, 'trip_at_border')).length === 1, 'client gets the "at the border" push');
  check((await tripNotifs(d2, 'border_near')).length === 1, 'driver gets "you are at the checkpoint"');
  check(must(await disp.rpc('staff_border_now'), 'border now').some((r) => r.trip_id === tt.id && r.to_country === 'UZ'),
    'dispatcher sees the truck in "at the border now" (A-5)');
  await expectError(client.rpc('staff_border_now'), 'NOT_ALLOWED', 'the client cannot read "at the border now"');
  await sleepUntil(t0 + 4500);
  check(must(await d2.rpc('ingest_locations', { p_trip: tt.id, p_points: [at(3, 0.2), at(4, -10)] }), 'leave') === 1,
    'GPS batch past the checkpoint stored (the repeated point is skipped)');
  ct = must(await client.from('v_trips').select('client_stage, at_checkpoint, last_border').eq('id', tt.id).single(), 'client trip');
  check(ct.client_stage === 'in_transit' && ct.at_checkpoint === null && ct.last_border?.country === 'UZ'
    && ct.last_border?.from_country === 'KZ' && ct.last_border?.checkpoint_id === cp.id,
    'client sees the border passed: Kazakhstan → Uzbekistan at Zhibek Zholy');
  const borderPush = await tripNotifs(client, 'trip_border');
  check(borderPush.length === 1 && !!borderPush[0].params.checkpoint, 'client gets one "border passed" push naming the checkpoint');
  const tRoute = must(await client.rpc('trip_route', { p_trip: tt.id }), 'trip route');
  check(tRoute.stops?.[0]?.checkpoint_id === cp.id && tRoute.stops[0].state === 'passed' && tRoute.client_stage === 'in_transit',
    'trip_route: the checkpoint is passed on the route scheme (K-1)');
  await expectError(pars.rpc('trip_route', { p_trip: tt.id }), 'NOT_FOUND', "another company's client cannot read the route");

  const token = must(await client.rpc('create_tracking_link', { p_order: trkOrder.id }), 'tracking link');
  check(typeof token === 'string' && token.length >= 24, 'client creates a tracking link (T-6)');
  check(must(await client.rpc('create_tracking_link', { p_order: trkOrder.id }), 'again') === token, 'asked again: the same link');
  await expectError(pars.rpc('create_tracking_link', { p_order: trkOrder.id }), 'NOT_FOUND', "another company's client cannot make a link");
  const anon = createClient(URL, KEY, { auth: { persistSession: false, autoRefreshToken: false } });
  const pub = must(await anon.rpc('public_tracking', { p_token: token }), 'public tracking');
  check(pub.order?.number === trkOrder.number && pub.stops?.length === 1 && pub.trucks?.length === 1
    && pub.trucks[0].plate === '555BBB05' && pub.trucks[0].track?.length >= 4 && pub.trucks[0].borders?.length === 1,
    'anonymous visitor sees the order, the route, the truck, its track and border');
  const pubText = JSON.stringify(pub);
  check(!/"(rate[a-z_]*|[a-z_]*_rate[a-z_]*|[a-z_]*deposit[a-z_]*|[a-z_]*phone[a-z_]*|driver_name|client_name|full_name|company_name|[a-z_]*media[a-z_]*|[a-z_]*path[a-z_]*|notes)":/.test(pubText)
    && !pubText.includes('Ахметов') && !pubText.includes('45000') && !pubText.includes('E2E: tracking'),
    'the public page has no money, phones, names, notes or media');
  const { error: anonTable } = await anon.from('border_crossings').select('id');
  check(!!anonTable, 'anonymous visitor cannot read the crossings table');
  must(await client.rpc('revoke_tracking_link', { p_token: token }), 'revoke');
  await expectError(anon.rpc('public_tracking', { p_token: token }), 'LINK_INVALID', 'revoked link no longer opens');
  const demoToken = must(await client.rpc('create_tracking_link', { p_order: trkOrder.id }), 'demo link');
  check(demoToken !== token, 'a new link after revoking has a new token');

  console.log(`\n${passed} passed, ${failures.length} failed`);
  if (failures.length) { console.log(failures.map((f) => ` - ${f}`).join('\n')); process.exit(1); }
  console.log(`Demo orders №${order.number} (cars) and №${cement.number} (100 t of cement) left in the database for manual testing.`);
  console.log(`Tracking demo: order №${trkOrder.number} is past the Zhibek Zholy checkpoint; public page /#/t/${demoToken}`);
}

main().catch((e) => { console.error(e); process.exit(1); });
