// Fills a CLEAN local database with a realistic demo for showing the product to the customer:
// 3 clients, 16 drivers of every body type, 12 orders in every status (cars, cement, fruit in a reefer,
// tiles in a container, a flatbed, a draft, a cancelled one), live GPS tracks, borders (auto-marked at
// checkpoints, one truck standing at a checkpoint now), loading/unloading
// videos, waybill photos, receipts, a dispute, a closed dispute with a deduction, payouts, an account
// deletion request and drivers waiting for document review.
//
// Usage (see docs/DEMO.md):  npx supabase db reset && node e2e/demo_seed.mjs
// Everything goes through the real API (Auth, RPC, Storage), only dates are moved into the past at the end.
import { createClient } from '@supabase/supabase-js';
import { execFileSync } from 'node:child_process';
import { readFileSync } from 'node:fs';

const URL = process.env.SUPABASE_URL ?? 'http://127.0.0.1:54321';
const KEY = process.env.SUPABASE_ANON_KEY ?? 'sb_publishable_ACJWlzQHlZjBrEguHvfOxg_3BJgxAaH';
const MAILPIT = process.env.MAILPIT_URL ?? 'http://127.0.0.1:54324';
const DB = process.env.DB_CONTAINER ?? 'supabase_db_avtovoz';
const media = (f) => readFileSync(new globalThis.URL(`./demo-media/${f}`, import.meta.url));

const H = 3600e3, D = 24 * H;
const now = Date.now();
const iso = (ms) => new Date(ms).toISOString();

function must({ data, error }, what) {
  if (error) throw new Error(`${what}: ${error.message}`);
  return data;
}
const log = (s) => console.log(`• ${s}`);

const opts = { auth: { persistSession: false, autoRefreshToken: false } };
async function loginEmail(email, password = 'Demo12345') {
  const c = createClient(URL, KEY, opts);
  c.uid = must(await c.auth.signInWithPassword({ email, password }), `login ${email}`).user.id;
  return c;
}
async function loginPhone(phone) {
  const c = createClient(URL, KEY, opts);
  must(await c.auth.signInWithOtp({ phone: `+${phone}` }), `otp ${phone}`);
  c.uid = must(await c.auth.verifyOtp({ phone: `+${phone}`, token: '123456', type: 'sms' }), `verify ${phone}`).user.id;
  return c;
}
async function codeFromMail(to) {
  for (let i = 0; i < 30; i++) {
    const list = await (await fetch(`${MAILPIT}/api/v1/search?query=${encodeURIComponent('to:' + to)}`)).json();
    if (list.messages?.length) {
      const msg = await (await fetch(`${MAILPIT}/api/v1/message/${list.messages[0].ID}`)).json();
      return msg.Text.match(/\b\d{6}\b/)?.[0];
    }
    await new Promise((r) => setTimeout(r, 500));
  }
  throw new Error(`no e-mail for ${to}`);
}
function sql(q) {
  return execFileSync('docker', ['exec', '-i', DB, 'psql', '-U', 'postgres', '-d', 'postgres', '-v', 'ON_ERROR_STOP=1', '-qtA'],
    { input: q, encoding: 'utf8' });
}

// rough polylines [lat, lon]
const ROUTES = {
  khorgos_tehran: [[44.21, 80.40], [43.80, 78.50], [43.24, 76.89], [42.90, 74.60], [42.30, 72.20], [41.30, 69.24], [40.10, 65.40],
    [39.00, 63.50], [37.96, 58.33], [37.20, 59.00], [36.26, 59.62], [36.20, 57.70], [36.10, 55.00], [35.69, 51.39]],
  khorgos_mashhad: [[44.21, 80.40], [43.24, 76.89], [42.30, 72.20], [41.30, 69.24], [39.65, 66.96], [39.00, 63.50], [37.96, 58.33], [36.26, 59.62]],
  khorgos_almaty: [[44.21, 80.40], [44.17, 79.60], [43.90, 78.70], [43.60, 77.90], [43.35, 77.20], [43.24, 76.89]],
  almaty_tashkent: [[43.24, 76.89], [43.05, 75.30], [42.90, 74.60], [42.80, 73.20], [42.32, 69.59], [41.30, 69.24]],
  almaty_mashhad: [[43.24, 76.89], [42.90, 74.60], [42.32, 69.59], [41.30, 69.24], [39.65, 66.96], [39.00, 63.50], [37.96, 58.33], [36.26, 59.62]],
  tashkent_almaty: [[41.30, 69.24], [42.32, 69.59], [42.80, 73.20], [42.90, 74.60], [43.05, 75.30], [43.24, 76.89]],
};
// GPS points along `route` up to fraction `upTo` (0..1), from `from` to `to` ms, roughly every 30 min
function track(route, from, to, upTo = 1) {
  const pts = [];
  const segs = route.length - 1;
  const n = Math.max(2, Math.round((to - from) / (0.5 * H)));
  for (let i = 0; i <= n; i++) {
    const f = (i / n) * upTo * segs;
    const k = Math.min(Math.floor(f), segs - 1), r = f - k;
    const [a, b] = [route[k], route[k + 1]];
    const jitter = () => (Math.sin(i * 12.9898) * 43758.5453 % 1) * 0.02;
    pts.push({ t: iso(from + (to - from) * (i / n)), lat: a[0] + (b[0] - a[0]) * r + jitter(), lon: a[1] + (b[1] - a[1]) * r + jitter(),
      acc: 8 + (i % 7), spd: i === n ? 0 : 62 + (i % 25), bat: Math.max(35, 97 - Math.round((i / n) * 50)) });
  }
  return pts;
}
// Waits at border checkpoints (T-2): the truck stands at the checkpoint for `hours`, then the rest of the
// track is squeezed so it still ends at the same time. `hours = null`: it stands there until the end (on the
// border right now). The server's geofence turns this into border crossings with the time at the border.
function withBorderWaits(pts, kpp, waits) {
  let out = pts.map((p) => ({ ...p, ms: Date.parse(p.t) }));
  for (const [code, hours] of waits) {
    const cp = kpp[code];
    if (!cp) throw new Error(`no checkpoint ${code}`);
    const end = out[out.length - 1].ms;
    const d = (p) => (p.lat - cp.lat) ** 2 + (p.lon - cp.lon) ** 2;
    let i = out.reduce((best, p, k) => (d(p) < d(out[best]) ? k : best), 0);
    if (d(out[i]) > 0.3 ** 2) continue; // the truck has not got there yet
    const at = hours == null ? Math.max(out[i].ms, end - 3.5 * H) : out[i].ms;
    const wait = hours == null ? end - at : Math.min(hours * H, (end - at) * 0.8);
    const stand = [];
    for (let ms = at; ms <= at + wait; ms += 0.5 * H) {
      const j = (stand.length % 5) * 0.002; // a few hundred metres of shuffling in the queue
      stand.push({ ms, lat: cp.lat + j, lon: cp.lon - j, acc: 12, spd: 0, bat: 70 });
    }
    const before = out.filter((p) => p.ms < at);
    const after = hours == null ? [] : out.filter((p) => p.ms > at).map((p) => ({ ...p, ms: at + wait + 15 * 60e3 + (p.ms - at) * (end - at - wait - 15 * 60e3) / (end - at) }));
    out = [...before, ...stand, ...after];
  }
  return out.map(({ ms, ...p }) => ({ ...p, t: iso(ms) }));
}

// KZ plate "777AAA02" -> trailer "778AAA02"; other formats get a "P" suffix
const trailerPlate = (p) => /^\d{3}[A-Z]{3}\d{2}$/.test(p) ? `${String((+p.slice(0, 3) + 1) % 1000).padStart(3, '0')}${p.slice(3)}` : `${p.slice(0, -2)}P${p.slice(-2)}`;

async function main() {
  const already = sql(`select count(*) from public.orders`).trim();
  if (already !== '0') throw new Error(`the database already has ${already} orders: run "npx supabase db reset" first`);

  log('Staff and clients');
  const admin = await loginEmail('admin@avtovoz.demo');
  const disp = await loginEmail('dispatcher@avtovoz.demo');
  const client = await loginEmail('client@avtovoz.demo');
  must(await disp.from('clients').update({ company_name: 'ТОО «Демо Импорт»', contact_name: 'Айгерим Касымова', phone: '77010000003' })
    .eq('email', 'client@avtovoz.demo'), 'client name');
  async function newClient(company, contact, email, phone, lang) {
    must(await disp.rpc('staff_create_client', { p_company: company, p_contact_name: contact, p_email: email, p_phone: phone, p_language: lang }), 'create client');
    must(await disp.functions.invoke('invite-user', { body: { email } }), 'invite');
    const c = createClient(URL, KEY, opts);
    must(await c.auth.verifyOtp({ email, token: await codeFromMail(email), type: 'recovery' }), 'verify invite');
    must(await c.auth.updateUser({ password: 'Demo12345' }), 'set password');
    return loginEmail(email);
  }
  const pars = await newClient('Pars Auto Co.', 'Reza Ahmadi', 'pars@avtovoz.demo', '989120000001', 'fa');
  const silk = await newClient('ООО «Шёлковый путь»', 'Ботир Юлдашев', 'silkroad@avtovoz.demo', '998900000001', 'ru');
  const clientId = async (email) => must(await disp.from('clients').select('id').eq('email', email).single(), 'client id').id;
  const C = { demo: await clientId('client@avtovoz.demo'), pars: await clientId('pars@avtovoz.demo'), silk: await clientId('silkroad@avtovoz.demo') };

  log('Drivers register with documents');
  const bodyTypes = must(await disp.from('body_types').select('id, code'), 'body types');
  const bodyId = (code) => bodyTypes.find((b) => b.code === code).id;
  const docTypes = must(await disp.from('document_types').select('id, code, body_type_ids, required').eq('active', true), 'doc types');
  const docImage = (code) => ({ id_card: 'doc_id.jpg', driving_license: 'doc_license.jpg', international_permit: 'doc_permit.jpg' })[code] ?? 'doc_vehicle.jpg';
  const D_ = {};
  // phone, name, citizenship, body, truck plates/model, capacity
  const spec = [
    ['77000000011', 'Иванов Сергей', 'KZ', 'car_carrier', '777AAA02', 'MAN TGX + Lohr', { p_capacity: 8 }],
    ['77000000012', 'Ахметов Ерлан', 'KZ', 'car_carrier', '555BBB05', 'Scania R450 + Rolfo', { p_capacity: 8 }],
    ['77000000013', 'Каримов Тимур', 'KZ', 'car_carrier', '333CCC01', 'Volvo FH + Kässbohrer', { p_capacity: 6 }],
    ['77000000031', 'Нурланов Асет', 'KZ', 'car_carrier', '181ASN02', 'DAF XF + Lohr', { p_capacity: 8 }],
    ['77000000032', 'Сейткали Бауыржан', 'KZ', 'car_carrier', '282SBK05', 'MAN TGX + Rolfo', { p_capacity: 7 }],
    ['77000000021', 'Жумабаев Нурлан', 'KZ', 'tent', '101TNT02', 'Volvo FH + Krone', { p_payload_t: 22, p_volume_m3: 86, p_pallets: 33 }],
    ['77000000022', 'Ким Виктор', 'KZ', 'tent', '102TNT02', 'Mercedes Actros + Schmitz', { p_payload_t: 22, p_volume_m3: 86, p_pallets: 33 }],
    ['77000000023', 'Омаров Руслан', 'KZ', 'tent', '103TNT02', 'MAN TGX + Krone', { p_payload_t: 20, p_volume_m3: 82, p_pallets: 33 }],
    ['77000000024', 'Петров Олег', 'KZ', 'tent', '104TNT02', 'Scania R500 + Kögel', { p_payload_t: 25, p_volume_m3: 92, p_pallets: 34 }],
    ['77000000025', 'Садыков Дамир', 'KZ', 'tent', '105TNT02', 'DAF XF + Krone', { p_payload_t: 22, p_volume_m3: 86, p_pallets: 33 }],
    ['77000000026', 'Юсупов Азамат', 'UZ', 'reefer', '01R777UZ', 'DAF XF + Schmitz Cargobull', { p_payload_t: 20, p_volume_m3: 80, p_pallets: 33 }],
    ['77000000033', 'Рахимов Шерзод', 'UZ', 'reefer', '01R555UZ', 'Volvo FH + Chereau', { p_payload_t: 20, p_volume_m3: 80, p_pallets: 33 }],
    ['77000000034', 'Абдуллаев Марат', 'KZ', 'container', '404CNT02', 'Mercedes Actros + Wielton', { p_payload_t: 26, p_container_ft: 40 }],
    ['77000000035', 'Токтаров Арман', 'KZ', 'flatbed', '505FLB02', 'MAN TGS + Schwarzmüller', { p_payload_t: 24 }],
    ['77000000037', 'Мусин Данияр', 'KZ', 'tent', '707TNT02', 'Iveco S-Way + Krone', { p_payload_t: 20, p_volume_m3: 82, p_pallets: 33 }],
    ['77000000036', 'Бекмуханов Алибек', 'KZ', 'isotherm', '606ISO02', 'Volvo FM + Schmitz', { p_payload_t: 18, p_volume_m3: 70, p_pallets: 30 }],
    ['77000000038', 'Есенов Мирас', 'KZ', 'tent', '808TNT02', 'Shacman X3000 + Krone', { p_payload_t: 22, p_volume_m3: 86, p_pallets: 33 }],
  ];
  for (const [phone, name, cz, body, plate, model, cap] of spec) {
    const c = await loginPhone(phone);
    c.name = name; c.plate = plate;
    must(await c.rpc('driver_save_profile', { p_full_name: name, p_citizenship: cz, p_extra_contact: `+${phone.replace(/^7700/, '7701')}`, p_accept_terms: true }), 'profile');
    must(await c.rpc('driver_save_truck', { p_tractor_plate: plate, p_trailer_plate: trailerPlate(plate), p_model: model,
      p_body_type: bodyId(body), ...cap }), `truck ${name}`);
    const docs = docTypes.filter((t) => t.required && (t.body_type_ids.length === 0 || t.body_type_ids.includes(bodyId(body))));
    for (const t of docs) {
      const path = `${c.uid}/${t.id}/page1.jpg`;
      must(await c.storage.from('driver-docs').upload(path, media(docImage(t.code)), { contentType: 'image/jpeg', upsert: true }), 'doc upload');
      must(await c.rpc('driver_submit_document', { p_type_id: t.id, p_files: [path], p_expires_at: '2029-06-30' }), 'doc');
    }
    D_[phone.slice(-2)] = c;
  }
  // review: everybody verified except 36 (waits for review) and 38 (one document rejected)
  const pend = must(await disp.from('driver_documents').select('id, driver_id, type_id').eq('status', 'pending'), 'pending docs');
  const licenseId = docTypes.find((t) => t.code === 'driving_license').id;
  for (const doc of pend) {
    if (doc.driver_id === D_['36'].uid) continue;
    const reject = doc.driver_id === D_['38'].uid && doc.type_id === licenseId;
    must(await disp.rpc('staff_review_document', { p_doc: doc.id, p_approve: !reject, p_reason: reject ? 'Фото размыто, переснимите при дневном свете' : null }), 'review');
  }

  const loc = must(await disp.from('locations').select('id, name'), 'locations');
  const L = (en) => loc.find((l) => l.name.en === en).id;
  const KPP = Object.fromEntries(must(await disp.from('checkpoints').select('code, lat, lon'), 'checkpoints').map((k) => [k.code, k]));
  const orderNo = {};
  async function order(key, row) {
    const o = must(await disp.from('orders').insert({ loading_at: iso(now + 7 * D), ...row }).select('id, number').single(), `order ${key}`);
    orderNo[key] = o.number;
    return o;
  }
  async function importCars(o, n, models) {
    const cars = Array.from({ length: n }, (_, i) => ({ vin: `LVVDB21B${String(o.number).slice(-3)}${String(i + 1).padStart(6, '0')}`,
      make: models[i % models.length][0], model: models[i % models.length][1], year: 2025, color: ['Белый', 'Чёрный', 'Серый', 'Синий'][i % 4] }));
    must(await disp.rpc('staff_import_cars', { p_order: o.id, p_cars: cars }), 'import cars');
    const first = must(await disp.from('cars').select('id').eq('order_id', o.id).order('seq').limit(1).single(), 'car');
    const p = `${o.id}/${first.id}/invoice.pdf`;
    must(await disp.storage.from('car-docs').upload(p, media('invoice.pdf'), { contentType: 'application/pdf', upsert: true }), 'invoice');
    must(await disp.from('car_documents').insert({ car_id: first.id, title: 'Инвойс DEMO-2026-118.pdf', storage_path: p }), 'invoice row');
  }
  let receiptN = 0;
  async function book(c, o, { confirm = true, receipt = true } = {}) {
    const b = must(await c.rpc('driver_book', { p_order: o.id }), `book ${c.name}`);
    if (receipt) {
      const p = `${c.uid}/${b}/receipt.jpg`;
      must(await c.storage.from('receipts').upload(p, media(`receipt_${(receiptN++ % 3) + 1}.jpg`), { contentType: 'image/jpeg', upsert: true }), 'receipt');
      must(await c.rpc('driver_submit_receipt', { p_booking: b, p_path: p }), 'submit receipt');
      if (confirm) must(await disp.rpc('staff_review_receipt', { p_booking: b, p_approve: true }), 'confirm receipt');
    }
    return b;
  }
  const tripOf = async (c, o) => must(await disp.from('v_trips').select('id').eq('order_id', o.id).eq('driver_id', c.uid).single(), 'trip').id;
  const status = async (c, trip, st, at, extra = {}) =>
    must(await c.rpc('driver_set_trip_status', { p_trip: trip, p_status: st, p_at: iso(at), ...extra }), `${c.name} → ${st}`);
  async function addMedia(c, trip, stage, at, waybill, [lat, lon] = []) {
    const v = `${trip}/${stage}/video_1.mp4`, w = `${trip}/${stage}/waybill_1.jpg`;
    must(await c.storage.from('trip-media').upload(v, media(`${stage}.mp4`), { contentType: 'video/mp4', upsert: true }), 'video');
    must(await c.rpc('driver_add_media', { p_trip: trip, p_kind: `${stage}_video`, p_path: v, p_recorded_at: iso(at), p_lat: lat ?? null, p_lon: lon ?? null, p_duration: 16, p_size: 178000 }), 'video rpc');
    must(await c.storage.from('trip-media').upload(w, media(waybill), { contentType: 'image/jpeg', upsert: true }), 'waybill');
    must(await c.rpc('driver_add_media', { p_trip: trip, p_kind: `${stage}_waybill`, p_path: w, p_recorded_at: iso(at + 5 * 60e3) }), 'waybill rpc');
  }
  // drive a trip: to_loading → at_loading → loaded (+media, GPS, borders) → optionally arrived → unloaded
  async function drive(c, trip, { route, start, until = 'in_transit', progress = 1, end, borders = [], waybill, qty, seal }) {
    // borders: [checkpoint code, hours at the border | null = standing there now]
    const [ll0, ll1] = [route[0], route[route.length - 1]];
    await status(c, trip, 'to_loading', start - 6 * H, { p_lat: ll0[0] + 0.3, p_lon: ll0[1] + 0.3 });
    await status(c, trip, 'at_loading', start - 2 * H, { p_lat: ll0[0], p_lon: ll0[1] });
    if (until === 'at_loading') return;
    await addMedia(c, trip, 'loading', start - 1 * H, waybill, ll0);
    await status(c, trip, 'in_transit', start, { p_lat: ll0[0], p_lon: ll0[1], p_loaded_qty: qty ?? null, p_seal_no: seal ?? null });
    const pts = withBorderWaits(track(route, start, end, until === 'in_transit' ? progress : 1), KPP, borders);
    must(await c.rpc('ingest_locations', { p_trip: trip, p_points: pts }), 'gps');
    if (until === 'in_transit') return;
    await status(c, trip, 'arrived', end, { p_lat: ll1[0], p_lon: ll1[1] });
    if (until === 'arrived') return;
    await addMedia(c, trip, 'unloading', end + 2 * H, waybill, ll1);
    await status(c, trip, 'unloaded', end + 3 * H, { p_lat: ll1[0], p_lon: ll1[1] });
  }
  const pastLoading = {}; // order id -> real loading date, applied at the end

  // ------------------------------------------------------------------ cars
  log('Order: 16 cars Khorgos → Tehran, two car carriers on the road');
  const o1 = await order('cars_tehran', { client_id: C.demo, origin_id: L('Khorgos'), destination_id: L('Tehran'), transit_countries: ['UZ', 'TM', 'IR'],
    rate_per_unit: 55000, notes: 'Растаможка в Хоргосе, получатель встречает в Тегеране' });
  await importCars(o1, 16, [['Chery', 'Tiggo 7 Pro'], ['Chery', 'Tiggo 8 Pro'], ['Haval', 'Jolion'], ['Geely', 'Monjaro']]);
  must(await disp.rpc('staff_publish_order', { p_order: o1.id }), 'publish');
  must(await disp.rpc('staff_set_order_route', { p_order: o1.id,
    p_checkpoints: ['kz_uz_zhibek_zholy', 'uz_tm_alat_farap', 'tm_ir_bajgiran'].map((k) => KPP[k].id) }), 'route');
  await book(D_['11'], o1); await book(D_['12'], o1);
  pastLoading[o1.id] = now - 5 * D;
  await drive(D_['11'], await tripOf(D_['11'], o1), { route: ROUTES.khorgos_tehran, start: now - 5 * D, end: now - 20 * 60e3, progress: 0.62,
    borders: [['kz_uz_zhibek_zholy', 5], ['uz_tm_alat_farap', null]], waybill: 'waybill_cars.jpg', seal: 'KZ 008811' });
  await drive(D_['12'], await tripOf(D_['12'], o1), { route: ROUTES.khorgos_tehran, start: now - 5 * D + 3 * H, end: now - 2 * H, until: 'arrived',
    borders: [['kz_uz_zhibek_zholy', 4], ['uz_tm_alat_farap', 11], ['tm_ir_bajgiran', 7]], waybill: 'waybill_cars.jpg', seal: 'KZ 008812' });

  log('Order: 6 cars Khorgos → Mashhad, delivered, paid');
  const o2 = await order('cars_mashhad_done', { client_id: C.pars, origin_id: L('Khorgos'), destination_id: L('Mashhad'), transit_countries: ['UZ', 'TM', 'IR'], rate_per_unit: 52000 });
  await importCars(o2, 6, [['Changan', 'UNI-K'], ['JAC', 'JS4']]);
  must(await disp.rpc('staff_publish_order', { p_order: o2.id }), 'publish');
  await book(D_['13'], o2);
  pastLoading[o2.id] = now - 12 * D;
  const t2 = await tripOf(D_['13'], o2);
  await drive(D_['13'], t2, { route: ROUTES.khorgos_mashhad, start: now - 12 * D, end: now - 5 * D, until: 'unloaded',
    borders: [['kz_uz_zhibek_zholy', 6], ['uz_tm_alat_farap', 14], ['tm_ir_bajgiran', 5]], waybill: 'waybill_cars.jpg' });
  must(await pars.rpc('client_decide_trip', { p_trip: t2, p_accept: true }), 'accept');
  const pay2 = must(await disp.from('v_payouts').select('id').eq('trip_id', t2).single(), 'payout');
  must(await disp.rpc('staff_mark_payout_paid', { p_payout: pay2.id, p_comment: 'Kaspi, перевод №DEMO-7781' }), 'paid');

  log('Order: 8 cars Khorgos → Almaty, client opened a dispute (scratch)');
  const o3 = await order('cars_almaty_dispute', { client_id: C.demo, origin_id: L('Khorgos'), destination_id: L('Almaty'), transit_countries: [], rate_per_unit: 35000 });
  await importCars(o3, 8, [['Haval', 'Jolion'], ['Haval', 'H6']]);
  must(await disp.rpc('staff_publish_order', { p_order: o3.id }), 'publish');
  await book(D_['31'], o3);
  pastLoading[o3.id] = now - 2 * D;
  const t3 = await tripOf(D_['31'], o3);
  await drive(D_['31'], t3, { route: ROUTES.khorgos_almaty, start: now - 2 * D, end: now - 9 * H, until: 'unloaded', waybill: 'waybill_cars.jpg', seal: 'KZ 009120' });
  const dp = `${t3}/dispute/photo_1.jpg`;
  must(await client.storage.from('trip-media').upload(dp, media('dispute_photo.jpg'), { contentType: 'image/jpeg', upsert: true }), 'dispute photo');
  must(await client.rpc('client_decide_trip', { p_trip: t3, p_accept: false, p_photos: [dp],
    p_comment: 'Haval Jolion (VIN …000007): царапина на задней левой двери, на погрузке её не было — см. видео погрузки.' }), 'dispute');

  log('Order: 24 cars Khorgos → Tashkent, open in the feed');
  const o7 = await order('cars_tashkent_open', { client_id: C.silk, origin_id: L('Khorgos'), destination_id: L('Tashkent'), transit_countries: [],
    loading_at: iso(now + 5 * D), rate_per_unit: 45000 });
  await importCars(o7, 24, [['Chery', 'Arrizo 8'], ['Kia', 'Sonet'], ['Chevrolet', 'Onix']]);
  must(await disp.rpc('staff_publish_order', { p_order: o7.id }), 'publish');
  await book(D_['32'], o7);
  const b13 = await book(D_['13'], o7); // after his Mashhad trip; then cancels ≥72 h ahead → deposit to refund
  must(await D_['13'].rpc('driver_cancel_booking', { p_booking: b13 }), 'cancel → deposit to refund');

  // ------------------------------------------------------------------ general cargo
  log('Order: 100 t of cement Almaty → Tashkent on 5 curtain-siders');
  const o4 = await order('cement', { client_id: C.silk, origin_id: L('Almaty'), destination_id: L('Tashkent'), transit_countries: [],
    rate_per_unit: 12000, cargo_kind: 'general', unit: 't', quantity: 100, cargo_name: 'Цемент М500 (мешки 50 кг)', cargo_weight_t: 100,
    body_type_ids: [bodyId('tent')], notes: 'Склад «Цемент Демо», ворота 4, пропуск на водителя' });
  must(await disp.rpc('staff_publish_order', { p_order: o4.id }), 'publish');
  for (const k of ['21', '22', '23', '24', '25']) await book(D_[k], o4);
  pastLoading[o4.id] = now - 1 * D;
  await drive(D_['21'], await tripOf(D_['21'], o4), { route: ROUTES.almaty_tashkent, start: now - 20 * H, end: now - 15 * 60e3, progress: 0.55,
    waybill: 'waybill_cement.jpg', qty: 21.5, seal: 'KZ 004512' });
  await drive(D_['22'], await tripOf(D_['22'], o4), { route: ROUTES.almaty_tashkent, start: now, until: 'at_loading' });
  await status(D_['23'], await tripOf(D_['23'], o4), 'to_loading', now - 40 * 60e3, { p_lat: 43.30, p_lon: 76.95 });

  log('Order: 40 t of apples in reefers Almaty → Mashhad');
  const o5 = await order('apples', { client_id: C.demo, origin_id: L('Almaty'), destination_id: L('Mashhad'), transit_countries: ['UZ', 'TM'],
    rate_per_unit: 26000, cargo_kind: 'general', unit: 't', quantity: 40, cargo_name: 'Яблоки «Апорт», свежие', cargo_weight_t: 40,
    temp_min: 2, temp_max: 4, body_type_ids: [bodyId('reefer')] });
  must(await disp.rpc('staff_publish_order', { p_order: o5.id }), 'publish');
  await book(D_['26'], o5); await book(D_['33'], o5);
  pastLoading[o5.id] = now - 6 * D;
  await drive(D_['26'], await tripOf(D_['26'], o5), { route: ROUTES.almaty_mashhad, start: now - 6 * D, end: now - 8 * H, until: 'unloaded',
    borders: [['kz_uz_zhibek_zholy', 3], ['uz_tm_alat_farap', 8], ['tm_ir_bajgiran', 6]], waybill: 'waybill_fruit.jpg', qty: 19.8, seal: 'KZ 006630' });
  // GPS stopped 3 h ago: shows up on the dashboard as "no data for more than 2 h"
  await drive(D_['33'], await tripOf(D_['33'], o5), { route: ROUTES.almaty_mashhad, start: now - 6 * D + 2 * H, end: now - 3 * H, progress: 0.8,
    borders: [['kz_uz_zhibek_zholy', 4], ['uz_tm_alat_farap', 10]], waybill: 'waybill_fruit.jpg', qty: 20, seal: 'KZ 006631' });

  log('Order: tiles in a 40 ft container Mashhad → Almaty, receipt waits for review');
  const o6 = await order('tiles', { client_id: C.demo, origin_id: L('Mashhad'), destination_id: L('Almaty'), transit_countries: ['TM', 'UZ'],
    loading_at: iso(now + 4 * D), rate_per_unit: 1450000, cargo_kind: 'general', unit: 'truck', quantity: 1, cargo_name: 'Керамическая плитка Kashi, 24 паллеты',
    cargo_weight_t: 22, body_type_ids: [bodyId('container')] });
  must(await disp.rpc('staff_publish_order', { p_order: o6.id }), 'publish');
  await book(D_['34'], o6, { confirm: false });

  log('Order: 60 t of sugar Almaty → Bishkek, open (a driver on the road can book it)');
  const o8 = await order('sugar_open', { client_id: C.demo, origin_id: L('Almaty'), destination_id: L('Bishkek'), transit_countries: [],
    loading_at: iso(now + 6 * D), rate_per_unit: 9000, cargo_kind: 'general', unit: 't', quantity: 60, cargo_name: 'Сахар-песок, мешки 50 кг', cargo_weight_t: 60,
    body_type_ids: [bodyId('tent')] });
  must(await disp.rpc('staff_publish_order', { p_order: o8.id }), 'publish');

  log('Order: 2 flatbeds with steel structures Almaty → Mashhad, a driver holds a place');
  const o9 = await order('steel_open', { client_id: C.pars, origin_id: L('Almaty'), destination_id: L('Mashhad'), transit_countries: ['UZ', 'TM'],
    loading_at: iso(now + 4 * D), rate_per_unit: 1600000, cargo_kind: 'general', unit: 'truck', quantity: 2, cargo_name: 'Металлоконструкции (фермы 12 м)',
    cargo_weight_t: 40, body_type_ids: [bodyId('flatbed')] });
  must(await disp.rpc('staff_publish_order', { p_order: o9.id }), 'publish');
  await book(D_['35'], o9, { receipt: false });

  log('Order: textiles Tashkent → Almaty, dispute closed with a deduction (R-2), paid');
  const o12 = await order('textile_done', { client_id: C.demo, origin_id: L('Tashkent'), destination_id: L('Almaty'), transit_countries: [],
    rate_per_unit: 14000, cargo_kind: 'general', unit: 't', quantity: 20, cargo_name: 'Хлопковая ткань в рулонах', cargo_weight_t: 20, body_type_ids: [bodyId('tent')] });
  must(await disp.rpc('staff_publish_order', { p_order: o12.id }), 'publish');
  await book(D_['37'], o12);
  pastLoading[o12.id] = now - 15 * D;
  const t12 = await tripOf(D_['37'], o12);
  await drive(D_['37'], t12, { route: ROUTES.tashkent_almaty, start: now - 15 * D, end: now - 11 * D, until: 'unloaded',
    borders: [['kz_uz_zhibek_zholy', 3]], waybill: 'waybill_tiles.jpg', qty: 20 });
  must(await client.rpc('client_decide_trip', { p_trip: t12, p_accept: false, p_comment: 'Машина пришла на 2 суток позже согласованного, простой склада.' }), 'dispute 12');
  must(await disp.rpc('staff_close_trip', { p_trip: t12, p_resolution: 'Опоздание подтверждено по GPS-треку. Удержание за простой.',
    p_deduction: 30000, p_deduction_reason: 'Опоздание на выгрузку 2 суток' }), 'close with deduction');
  const pay12 = must(await disp.from('v_payouts').select('id').eq('trip_id', t12).single(), 'payout');
  must(await disp.rpc('staff_mark_payout_paid', { p_payout: pay12.id, p_comment: 'Kaspi, перевод №DEMO-7802' }), 'paid');

  log('Draft and cancelled orders');
  await order('draft', { client_id: C.demo, origin_id: L('Bandar Abbas'), destination_id: L('Almaty'), transit_countries: ['TM', 'UZ'],
    loading_at: iso(now + 14 * D), rate_per_unit: 1900000, cargo_kind: 'general', unit: 'truck', quantity: 3, cargo_name: 'Бытовая техника (контейнеры 40 ft)',
    cargo_weight_t: 60, body_type_ids: [bodyId('container')], notes: 'Ждём подтверждения даты выхода судна' });
  const o11 = await order('cancelled', { client_id: C.silk, origin_id: L('Moscow'), destination_id: L('Almaty'), transit_countries: [],
    loading_at: iso(now + 9 * D), rate_per_unit: 70000 });
  await importCars(o11, 4, [['Lada', 'Vesta']]);
  must(await disp.rpc('staff_publish_order', { p_order: o11.id }), 'publish');
  must(await disp.rpc('staff_cancel_order', { p_order: o11.id, p_reason: 'Клиент перенёс поставку на январь' }), 'cancel order');

  log('Account deletion request (R-5)');
  must(await D_['37'].rpc('request_account_deletion'), 'deletion request');

  log('Moving dates of running/finished orders into the past');
  sql(`set session_replication_role = replica;
    ${Object.entries(pastLoading).map(([id, ms]) => `update public.orders set loading_at = '${iso(ms)}', published_at = '${iso(ms - 3 * D)}',
       created_at = '${iso(ms - 4 * D)}' where id = '${id}';`).join('\n')}
    update public.bookings b set created_at = o.published_at + interval '5 hours' from public.orders o
     where o.id = b.order_id and o.published_at < now() - interval '1 day';
    set session_replication_role = origin;`);

  console.log('\nDemo is ready:');
  for (const [k, n] of Object.entries(orderNo)) console.log(`  №${n}  ${k}`);
}

main().catch((e) => { console.error(e); process.exit(1); });
