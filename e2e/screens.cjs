// Screenshots of all roles for a customer presentation (Russian UI).
// Prereqs: local stack + `node e2e/scenario.mjs && node e2e/showcase.mjs`,
// web build with --dart-define=SCREENSHOT_MODE=true served on :8080.
// Usage: node e2e/screens.cjs <outDir>
const { chromium } = require('playwright');
const { createClient } = require('@supabase/supabase-js');
const path = require('path');
const fs = require('fs');

const BASE = process.env.WEB_URL || 'http://127.0.0.1:8080';
const OUT = process.argv[2] || path.join(__dirname, 'customer-screens');
const SERVICE = process.env.SUPABASE_SERVICE_ROLE_KEY ||
  'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZS1kZW1vIiwicm9sZSI6InNlcnZpY2Vfcm9sZSIsImV4cCI6MTk4MzgxMjk5Nn0.EGIM96RAZx35lJzdJsyH-qQwv8Hdp7fsn3W0YpN81IU';
const db = createClient('http://127.0.0.1:54321', SERVICE, { auth: { persistSession: false } });
const TEST_OTP = new Set(['77000000011', '77000000012', '77000000013']);
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const manifest = [];

const PHONE = { viewport: { width: 390, height: 844 }, deviceScaleFactor: 2, isMobile: true, hasTouch: true };
const DESKTOP = { viewport: { width: 1440, height: 900 }, deviceScaleFactor: 2 };

async function semantics(page) {
  await page.waitForSelector('flt-semantics-placeholder, flutter-view', { state: 'attached', timeout: 60000 });
  await page.evaluate(() => document.querySelector('flt-semantics-placeholder')?.click());
  await sleep(800);
}
async function typeInto(loc, text) {
  await loc.click();
  await sleep(400);
  await loc.fill(text);
  await sleep(200);
}
async function russian(page) {
  await page.getByRole('button', { name: /Язык|Language|Тіл|زبان/ }).first().click();
  await page.getByRole('menuitem', { name: 'Русский' }).click();
  await sleep(500);
}
async function shot(page, file, role, title, caption, wait = 2500) {
  await sleep(wait);
  await page.screenshot({ path: path.join(OUT, `${file}.png`) });
  manifest.push({ file: `${file}.png`, role, title, caption });
  console.log('✓', file);
}
async function go(page, route, wait = 0) {
  await page.goto(`${BASE}/#${route}`);
  await semantics(page);
  if (wait) await sleep(wait);
}

async function loginEmail(browser, email, device) {
  const page = await (await browser.newContext(device)).newPage();
  await go(page, '/login');
  await russian(page);
  await typeInto(page.getByRole('textbox', { name: /^Email$/ }), email);
  await typeInto(page.getByRole('textbox', { name: /Пароль/ }), 'Demo12345');
  await page.getByRole('button', { name: /^Войти$/ }).click();
  await sleep(3500);
  return page;
}

async function loginDriver(browser, phone, { captureLogin = false } = {}) {
  const page = await (await browser.newContext(PHONE)).newPage();
  await go(page, '/login');
  await russian(page);
  await page.getByRole('tab', { name: /Водитель/ }).click();
  await sleep(600);
  await typeInto(page.getByRole('textbox', { name: /Номер телефона/ }), `+${phone}`);
  await page.getByRole('button', { name: /Получить код/ }).click();
  await page.getByRole('textbox', { name: /Код из SMS/ }).waitFor({ timeout: 20000 });
  if (captureLogin) {
    await shot(page, 'driver_01_login', 'driver', 'Вход водителя', 'Вход по номеру телефона и коду из SMS. Водитель регистрируется сам.', 800);
  }
  let code = '123456';
  if (!TEST_OTP.has(phone)) {
    await sleep(500);
    const { data } = await db.from('dev_sms_outbox').select('otp').eq('phone', phone).order('id', { ascending: false }).limit(1);
    code = data[0].otp;
  }
  await typeInto(page.getByRole('textbox', { name: /Код из SMS/ }), code);
  await page.getByRole('button', { name: /^Войти$/ }).click();
  await sleep(3500);
  return page;
}

(async () => {
  fs.mkdirSync(OUT, { recursive: true });
  const ids = async (q) => (await q).data;
  const orderB = (await ids(db.from('orders').select('id, number').eq('number', 1002).single()));
  const orderC = (await ids(db.from('orders').select('id, number').eq('number', 1003).single()));
  const prof = async (phone) => (await ids(db.from('profiles').select('id').eq('phone', phone).single())).id;
  const [d1, d2, d4, d5, d6] = await Promise.all(['77000000011', '77000000012', '77000000014', '77000000015', '77000000016'].map(prof));
  const tripOf = async (driver, order) => (await ids(db.from('trips').select('id').eq('driver_id', driver).eq('order_id', order).single())).id;
  const t1 = await tripOf(d1, orderB.id), t2 = await tripOf(d2, orderB.id);
  const bookingOf = async (driver, order) => (await ids(db.from('bookings').select('id').eq('driver_id', driver).eq('order_id', order).order('created_at', { ascending: false }).limit(1).single())).id;
  const b4 = await bookingOf(d4, orderC.id), b5 = await bookingOf(d5, orderC.id);

  const browser = await chromium.launch();

  // ================================================================ driver (phone app)
  let p = await loginDriver(browser, '77000000016', { captureLogin: true });
  await go(p, '/driver/onboarding', 1500);
  await shot(p, 'driver_02_registration', 'driver', 'Регистрация водителя', 'Профиль, автовоз (номера, вместимость) и оферта о залоге.');
  await p.mouse.wheel(0, 1800);
  await shot(p, 'driver_03_documents', 'driver', 'Документы водителя', '6 документов (список настраивает администратор), статус проверки по каждому, срок действия.', 1500);

  p = await loginDriver(browser, '77000000011');
  await shot(p, 'driver_04_orders_feed', 'driver', 'Лента заказов', 'Открытые заказы: маршрут, дата погрузки, свободные места, ставка за авто и залог.');
  await go(p, `/driver/order/${orderC.id}`, 1500);
  await shot(p, 'driver_05_order', 'driver', 'Заказ', 'Детали заказа и кнопка «Записаться» — место бронируется на 30 минут.');
  await go(p, '/driver', 1000);
  await p.getByRole('tab', { name: /Мои рейсы/ }).click().catch(async () => p.getByText('Мои рейсы').last().click());
  await p.mouse.move(195, 300);
  await shot(p, 'driver_09_my_trips', 'driver', 'Мои рейсы и выплаты', 'История записей: статус, залог, сумма к выплате и отметка «Выплачено».');

  p = await loginDriver(browser, '77000000014');
  await go(p, `/driver/booking/${b4}`, 1500);
  await shot(p, 'driver_06_hold', 'driver', 'Бронь и оплата залога', 'Таймер брони, реквизиты для перевода, загрузка чека.');

  p = await loginDriver(browser, '77000000015');
  await go(p, `/driver/booking/${b5}`, 1500);
  await shot(p, 'driver_07_queue', 'driver', 'Номер в очереди', 'Чек на проверке у диспетчера, номер в очереди, дата бесплатной отмены (72 ч).');

  p = await loginDriver(browser, '77000000012');
  await go(p, `/driver/trip/${t2}`, 2000);
  await shot(p, 'driver_08_trip', 'driver', 'Рейс в пути', 'Пошаговые статусы, видео 15 с при погрузке/выгрузке, отметка границ, передача геолокации и очередь отправки без связи.');

  // ================================================================ client (phone + web)
  p = await loginEmail(browser, 'client@avtovoz.demo', PHONE);
  await shot(p, 'client_01_orders', 'client', 'Мои заказы', 'Заказы клиента с прогрессом доставки. Цен клиент не видит.');
  await go(p, `/client/order/${orderB.id}`, 5000);
  await shot(p, 'client_02_live_map', 'client', 'Автовозы на карте', 'Все автовозы заказа в реальном времени, время последнего обновления.', 3000);
  await go(p, `/client/trip/${t2}`, 5000);
  await shot(p, 'client_03_trip_live', 'client', 'Рейс в пути', 'Трек, водитель и номер автовоза, видео погрузки, список авто и документы.', 3000);
  await go(p, `/client/trip/${t1}`, 5000);
  await shot(p, 'client_04_acceptance', 'client', 'Приёмка рейса', 'После выгрузки клиент принимает рейс или отклоняет его с комментарием и фото.', 3000);
  await go(p, '/client', 1000);
  await p.getByRole('button', { name: /Язык/ }).first().click();
  await p.getByRole('menuitem', { name: 'فارسی' }).click();
  await shot(p, 'client_05_farsi', 'client', 'Интерфейс на фарси', '4 языка: русский, казахский, английский, фарси (справа налево).', 2000);
  await p.getByRole('button', { name: /زبان/ }).first().click();
  await p.getByRole('menuitem', { name: 'Русский' }).click();

  // ================================================================ dispatcher (web panel)
  p = await loginEmail(browser, 'dispatcher@avtovoz.demo', DESKTOP);
  await shot(p, 'staff_01_dashboard', 'staff', 'Сводка диспетчера', 'Что требует внимания: чеки, водители на проверке, приёмка, возвраты залогов, выплаты, рейсы без связи.');
  await go(p, '/staff/orders', 1500);
  await shot(p, 'staff_02_orders', 'staff', 'Заказы', 'Все заказы со статусами, свободными местами и непроверенными чеками.');
  await go(p, `/staff/orders/${orderC.id}`, 1500);
  await p.getByRole('tab', { name: /Авто/ }).click();
  await shot(p, 'staff_03_order_cars', 'staff', 'Заказ: авто', 'Импорт авто из Excel, документы на каждое авто (файлы с VIN в имени привязываются сами).');
  await p.getByRole('tab', { name: /Очередь/ }).click();
  await shot(p, 'staff_04_order_queue', 'staff', 'Заказ: очередь и залоги', 'Чек водителя, подтверждение или отклонение залога, бронь с таймером, порядок очереди.');
  await go(p, `/staff/orders/${orderB.id}`, 1500);
  await p.getByRole('tab', { name: /Рейсы/ }).click();
  await shot(p, 'staff_05_order_trips', 'staff', 'Заказ: рейсы', 'Автовозы заказа: статус, авто, ставка рейса, последнее обновление GPS.');
  await go(p, `/staff/trips/${t2}`, 6000);
  await shot(p, 'staff_06_trip', 'staff', 'Карточка рейса', 'Трек на карте, хронология, видео, ручная смена статуса, неявка, PDF-отчёт.', 3000);
  await go(p, '/staff/monitoring', 6000);
  await shot(p, 'staff_07_monitoring', 'staff', 'Мониторинг', 'Все активные рейсы на одной карте; «нет данных > 2 ч» подсвечивается.', 3000);
  await go(p, '/staff/drivers', 1500);
  await shot(p, 'staff_08_drivers', 'staff', 'Водители', 'Фильтр по статусу проверки, поиск по ФИО, телефону и номеру автовоза.');
  await go(p, `/staff/drivers/${d6}`, 2500);
  await shot(p, 'staff_09_driver_review', 'staff', 'Проверка документов', 'Фото документов, «Принять» / «Отклонить с причиной», блокировка водителя.', 3000);
  await go(p, '/staff/clients', 1500);
  await shot(p, 'staff_10_clients', 'staff', 'Клиенты', 'Клиента создаёт диспетчер, клиенту приходит письмо с кодом для первого входа.');
  await go(p, '/staff/disputes', 1500);
  await shot(p, 'staff_11_acceptance', 'staff', 'Приёмка и споры', 'Рейсы, ожидающие приёмки клиентом, и открытые споры.');
  await go(p, '/staff/finance', 1500);
  await shot(p, 'staff_12_finance', 'staff', 'Финансы', 'Залоги к возврату и выплаты водителям, выгрузка в Excel.');
  await go(p, '/staff/orders/new', 1500);
  await shot(p, 'staff_13_new_order', 'staff', 'Новый заказ', 'Клиент, маршрут, транзит, дата погрузки, ставка за авто, залог.');

  p = await loginEmail(browser, 'admin@avtovoz.demo', DESKTOP);
  await go(p, '/staff/admin', 1500);
  await shot(p, 'staff_14_admin_settings', 'staff', 'Настройки', 'Залог по умолчанию, окно бесплатной отмены (72 ч), бронь (30 мин), резерв (3 ч), реквизиты на 4 языках.');
  await p.getByRole('tab', { name: /Типы документов/ }).click();
  await shot(p, 'staff_15_document_types', 'staff', 'Типы документов', 'Список документов водителя настраивается без программиста.');

  await browser.close();
  fs.writeFileSync(path.join(OUT, 'manifest.json'), JSON.stringify(manifest, null, 2));
  console.log(`${manifest.length} screenshots -> ${OUT}`);
})().catch((e) => { console.error(e); process.exit(1); });
