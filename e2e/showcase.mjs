// Demo showcase on top of e2e/scenario.mjs: realistic states for a customer demo / screenshots.
//   Order "Хоргос → Ташкент": truck #1 unloaded (waiting for client acceptance), truck #2 in transit (live GPS)
//   Order "Хоргос → Мешхед": one receipt waiting for the dispatcher, one 30-minute hold, 4 free places
//   Order "Алматы → Бишкек": draft
//   A new driver whose documents wait for review
// Usage: npx supabase start && node e2e/scenario.mjs && node e2e/showcase.mjs   (local stack only)
import { createClient } from '@supabase/supabase-js';
import { readFileSync } from 'node:fs';

const URL = process.env.SUPABASE_URL ?? 'http://127.0.0.1:54321';
const KEY = process.env.SUPABASE_ANON_KEY ?? 'sb_publishable_ACJWlzQHlZjBrEguHvfOxg_3BJgxAaH';
const SERVICE = process.env.SUPABASE_SERVICE_ROLE_KEY ??
  'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZS1kZW1vIiwicm9sZSI6InNlcnZpY2Vfcm9sZSIsImV4cCI6MTk4MzgxMjk5Nn0.EGIM96RAZx35lJzdJsyH-qQwv8Hdp7fsn3W0YpN81IU';
const TEST_OTP = new Set(['77000000011', '77000000012', '77000000013']);
const asset = (n) => readFileSync(new globalThis.URL(`./showcase-assets/${n}`, import.meta.url));
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const service = createClient(URL, SERVICE, { auth: { persistSession: false } });

function must({ data, error }, what) {
  if (error) throw new Error(`${what}: ${error.message}`);
  return data;
}
const fresh = () => createClient(URL, KEY, { auth: { persistSession: false, autoRefreshToken: false } });

async function loginEmail(email) {
  const c = fresh();
  c.uid = must(await c.auth.signInWithPassword({ email, password: 'Demo12345' }), email).user.id;
  return c;
}

/** SMS login; for non-test numbers the dev hook stores the code in public.dev_sms_outbox. */
async function loginPhone(phone) {
  const c = fresh();
  must(await c.auth.signInWithOtp({ phone: `+${phone}` }), `otp ${phone}`);
  let code = '123456';
  if (!TEST_OTP.has(phone)) {
    await sleep(300);
    const rows = must(await service.from('dev_sms_outbox').select('otp').eq('phone', phone).order('id', { ascending: false }).limit(1), 'outbox');
    code = rows[0].otp;
  }
  const s = must(await c.auth.verifyOtp({ phone: `+${phone}`, token: code, type: 'sms' }), `verify ${phone}`);
  c.uid = s.user.id;
  return c;
}

const docFiles = { id_card: 'id_card.jpg', driving_license: 'license.jpg', tractor_registration: 'tractor.jpg',
  trailer_registration: 'trailer.jpg', owner_documents: 'owner.jpg', international_permit: 'permit.jpg' };

async function registerDriver(c, name, plate, model, cap) {
  must(await c.rpc('driver_save_profile', { p_full_name: name, p_citizenship: 'Казахстан', p_extra_contact: 'WhatsApp', p_accept_terms: true }), 'profile');
  must(await c.rpc('driver_save_truck', { p_tractor_plate: plate, p_trailer_plate: `${plate.slice(0, 3)}AT${plate.slice(-2)}`, p_model: model, p_capacity: cap }), 'truck');
  const types = must(await c.from('document_types').select('id, code').eq('active', true), 'types');
  for (const t of types) {
    const path = `${c.uid}/${t.id}/${crypto.randomUUID()}.jpg`;
    must(await c.storage.from('driver-docs').upload(path, asset(docFiles[t.code] ?? 'id_card.jpg'), { contentType: 'image/jpeg' }), 'doc');
    must(await c.rpc('driver_submit_document', { p_type_id: t.id, p_files: [path], p_expires_at: '2029-06-30' }), 'submit');
  }
}

async function bookAndPay(c, orderId) {
  const b = must(await c.rpc('driver_book', { p_order: orderId }), 'book');
  const path = `${c.uid}/${b}/${crypto.randomUUID()}.jpg`;
  must(await c.storage.from('receipts').upload(path, asset('receipt.jpg'), { contentType: 'image/jpeg' }), 'receipt');
  must(await c.rpc('driver_submit_receipt', { p_booking: b, p_path: path }), 'submit receipt');
  return b;
}

async function video(c, trip, kind) {
  const path = `${trip}/${kind}/${crypto.randomUUID()}.mp4`;
  const mp4 = Buffer.concat([Buffer.from([0, 0, 0, 0x18]), Buffer.from('ftypmp42'), Buffer.alloc(12)]);
  must(await c.storage.from('trip-media').upload(path, mp4, { contentType: 'video/mp4' }), 'video');
  must(await c.rpc('driver_add_media', { p_trip: trip, p_kind: kind === 'loading' ? 'loading_video' : 'unloading_video', p_path: path,
    p_recorded_at: new Date().toISOString(), p_lat: 44.21, p_lon: 80.40, p_duration: 14.6, p_size: 7_200_000 }), 'media');
}

async function status(c, trip, s, lat, lon) {
  must(await c.rpc('driver_set_trip_status', { p_trip: trip, p_status: s, p_lat: lat, p_lon: lon }), s);
}

/** GPS points along a polyline, evenly spread in time, ending `endAgoMin` minutes ago. */
async function drive(c, trip, waypoints, hours, endAgoMin) {
  const pts = [];
  const steps = 60;
  const end = Date.now() - endAgoMin * 60e3;
  for (let i = 0; i <= steps; i++) {
    const f = (i / steps) * (waypoints.length - 1);
    const k = Math.min(Math.floor(f), waypoints.length - 2);
    const u = f - k;
    const [a, b] = [waypoints[k], waypoints[k + 1]];
    pts.push({ t: new Date(end - (steps - i) * (hours * 3600e3 / steps)).toISOString(),
      lat: a[0] + (b[0] - a[0]) * u, lon: a[1] + (b[1] - a[1]) * u, acc: 12, spd: 68, bat: 92 - Math.round(i / 3) });
  }
  must(await c.rpc('ingest_locations', { p_trip: trip, p_points: pts }), 'gps');
}

async function order(disp, clientId, from, to, days, rate, cars, transit, models) {
  const loc = must(await disp.from('locations').select('id, name'), 'loc');
  const id = (n) => loc.find((l) => l.name.en === n).id;
  const o = must(await disp.from('orders').insert({ client_id: clientId, origin_id: id(from), destination_id: id(to),
    transit_countries: transit, loading_at: new Date(Date.now() + days * 864e5).toISOString(), rate_per_car: rate }).select('id, number').single(), 'order');
  const list = Array.from({ length: cars }, (_, i) => ({
    vin: `LGWEF6A${String(o.number).padStart(4, '0')}${String(i + 1).padStart(6, '0')}`.replace(/[IOQ]/g, '0'),
    make: models[i % models.length][0], model: models[i % models.length][1], year: 2025, color: ['Белый', 'Чёрный', 'Серый', 'Синий'][i % 4] }));
  must(await disp.rpc('staff_import_cars', { p_order: o.id, p_cars: list }), 'cars');
  return o;
}

const KHORGOS_TASHKENT = [[44.21, 80.40], [43.90, 79.20], [43.62, 78.10], [43.24, 76.89], [43.15, 75.90], [43.05, 74.95],
  [42.90, 73.50], [42.90, 71.37], [42.60, 70.40], [42.32, 69.59], [41.85, 69.40], [41.30, 69.24]];

async function main() {
  const disp = await loginEmail('dispatcher@avtovoz.demo');
  const client = must(await disp.from('clients').select('id').eq('email', 'client@avtovoz.demo').single(), 'client');
  const models = [['Chery', 'Tiggo 7 Pro'], ['Haval', 'Jolion'], ['Geely', 'Monjaro'], ['Changan', 'UNI-K'], ['JAC', 'JS4'], ['Exeed', 'TXL']];

  console.log('drivers');
  const d1 = await loginPhone('77000000011');
  const d2 = await loginPhone('77000000012');
  const d4 = await loginPhone('77000000014');
  const d5 = await loginPhone('77000000015');
  const d6 = await loginPhone('77000000016');
  await registerDriver(d4, 'Нурланов Арман', '888DDD02', 'Volvo FH + Rolfo', 8);
  await registerDriver(d5, 'Садыков Бахтияр', '444EEE05', 'DAF XF + Lohr', 8);
  await registerDriver(d6, 'Ермеков Данияр', '222FFF01', 'Scania R + Kässbohrer', 7);
  const pending = must(await disp.from('driver_documents').select('id, driver_id').eq('status', 'pending'), 'pending');
  for (const d of pending.filter((p) => p.driver_id !== d6.uid)) must(await disp.rpc('staff_review_document', { p_doc: d.id, p_approve: true }), 'approve');

  console.log('order Хоргос → Ташкент (trucks on the road)');
  const ob = await order(disp, client.id, 'Khorgos', 'Tashkent', 2, 40000, 16, ['KZ'], models);
  const carsB = must(await disp.from('cars').select('id').eq('order_id', ob.id).order('seq').limit(1), 'carsB');
  const invPath = `${ob.id}/${carsB[0].id}/${crypto.randomUUID()}.jpg`;
  must(await disp.storage.from('car-docs').upload(invPath, asset('invoice.jpg'), { contentType: 'image/jpeg' }), 'invoice');
  must(await disp.from('car_documents').insert({ car_id: carsB[0].id, title: 'Инвойс.jpg', storage_path: invPath }), 'car doc');
  must(await disp.rpc('staff_publish_order', { p_order: ob.id }), 'publish B');
  const b1 = await bookAndPay(d1, ob.id);
  const b2 = await bookAndPay(d2, ob.id);
  for (const b of [b1, b2]) must(await disp.rpc('staff_review_receipt', { p_booking: b, p_approve: true }), 'confirm');
  const trips = must(await disp.from('v_trips').select('id, driver_id').eq('order_id', ob.id), 'trips');
  const t1 = trips.find((t) => t.driver_id === d1.uid).id, t2 = trips.find((t) => t.driver_id === d2.uid).id;
  for (const [c, t] of [[d1, t1], [d2, t2]]) {
    await status(c, t, 'to_loading', 44.21, 80.40);
    await status(c, t, 'at_loading', 44.21, 80.40);
    await video(c, t, 'loading');
    await status(c, t, 'in_transit', 44.21, 80.40);
  }
  await drive(d1, t1, KHORGOS_TASHKENT, 26, 95);
  must(await d1.rpc('driver_log_border', { p_trip: t1, p_country: 'UZ' }), 'border');
  await status(d1, t1, 'arrived', 41.30, 69.24);
  await video(d1, t1, 'unloading');
  await status(d1, t1, 'unloaded', 41.30, 69.24);
  await drive(d2, t2, KHORGOS_TASHKENT.slice(0, 8), 14, 4);

  console.log('order Хоргос → Мешхед (queue)');
  const oc = await order(disp, client.id, 'Khorgos', 'Mashhad', 6, 60000, 20, ['UZ', 'TM'], models);
  must(await disp.rpc('staff_publish_order', { p_order: oc.id }), 'publish C');
  await bookAndPay(d5, oc.id);                                            // receipt waits for the dispatcher
  must(await d4.rpc('driver_book', { p_order: oc.id }), 'hold');         // 30-minute hold

  console.log('draft Алматы → Бишкек');
  await order(disp, client.id, 'Almaty', 'Bishkek', 9, 25000, 6, [], models);

  console.log(`done: orders ${ob.number} (on the road), ${oc.number} (queue), draft; driver 222FFF01 waits for review`);
}

main().catch((e) => { console.error(e); process.exit(1); });
