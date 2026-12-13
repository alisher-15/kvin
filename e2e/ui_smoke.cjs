// UI smoke test of the Flutter web build (dispatcher + client) with screenshots.
// Prereqs: local Supabase with data from e2e/scenario.mjs, web build served on :8080
//   (cd app && flutter build web --dart-define-from-file=env/local.json && python3 -m http.server 8080 -d build/web)
// Usage: node e2e/ui_smoke.cjs [outDir]
const { chromium } = require('playwright');
const path = require('path');

const BASE = process.env.WEB_URL || 'http://127.0.0.1:8080';
const OUT = process.argv[2] || path.join(__dirname, 'screenshots');

async function enableSemantics(page) {
  await page.waitForSelector('flt-semantics-placeholder, flutter-view', { timeout: 60000 });
  await page.evaluate(() => {
    const p = document.querySelector('flt-semantics-placeholder');
    if (p) p.click();
  });
  await page.waitForTimeout(800);
}

// Flutter web creates the real <input> a moment after focus: wait before typing.
async function typeInto(locator, text) {
  await locator.click();
  await locator.page().waitForTimeout(400);
  await locator.fill(text);
  await locator.page().waitForTimeout(200);
}

async function pinRussian(page) {
  // The language is remembered per profile; pin Russian for stable assertions.
  await page.getByRole('button', { name: /Язык|Language|Тіл|زبان/ }).first().click();
  await page.getByRole('menuitem', { name: 'Русский' }).click();
  await page.waitForTimeout(500);
}

// Clients and staff: e-mail + password (web opens the "Клиент / сотрудник" tab by default).
async function login(page, email, password = 'Demo12345') {
  await page.goto(`${BASE}/#/login`);
  await enableSemantics(page);
  await pinRussian(page);
  const emailInput = page.getByRole('textbox', { name: /^Email$/ });
  await emailInput.waitFor({ timeout: 30000 });
  await typeInto(emailInput, email);
  await typeInto(page.getByRole('textbox', { name: /Пароль/ }), password);
  await page.getByRole('button', { name: /^Войти$/ }).click();
  await page.waitForTimeout(3000);
}

async function codeFromMail(to) {
  for (let i = 0; i < 20; i++) {
    const list = await (await fetch(`http://127.0.0.1:54324/api/v1/search?query=${encodeURIComponent('to:' + to)}`)).json();
    if (list.messages?.length) {
      const msg = await (await fetch(`http://127.0.0.1:54324/api/v1/message/${list.messages[0].ID}`)).json();
      return msg.Text.match(/\b\d{6}\b/)[0];
    }
    await new Promise((r) => setTimeout(r, 500));
  }
  throw new Error('no e-mail for ' + to);
}

// Chips / segmented buttons are checkbox / radio / button nodes in Flutter semantics.
async function clickControl(page, name) {
  for (let i = 0; i < 40; i++) {
    for (const role of ['checkbox', 'radio', 'button', 'tab']) {
      const loc = page.getByRole(role, { name });
      if (await loc.count()) return loc.first().click();
    }
    await page.waitForTimeout(500);
  }
  throw new Error(`control not found: ${name}`);
}

async function shot(page, name) {
  await page.waitForTimeout(2500);
  const file = path.join(OUT, `${name}.png`);
  await page.screenshot({ path: file });
  console.log('screenshot', file);
}

(async () => {
  require('fs').mkdirSync(OUT, { recursive: true });
  const browser = await chromium.launch();
  const failures = [];
  // Flutter merges a tile's texts into one semantics node (aria-label), so search labels and text.
  const expectText = async (page, re, what) => {
    try {
      await page.waitForFunction((src) => {
        const rx = new RegExp(src);
        return [...document.querySelectorAll('flt-semantics, [aria-label]')].some(
          (e) => rx.test(e.getAttribute('aria-label') || '') || rx.test(e.textContent || ''));
      }, re.source, { timeout: 20000 });
      console.log(`  ✓ ${what}`);
    } catch {
      failures.push(what);
      console.log(`  ✗ ${what}`);
    }
  };

  // ------------------------------------------------------------- dispatcher (desktop web)
  const staff = await (await browser.newContext({ viewport: { width: 1440, height: 900 }, deviceScaleFactor: 1 })).newPage();
  await login(staff, 'dispatcher@avtovoz.demo');
  await expectText(staff, /Сводка/, 'dispatcher lands on dashboard');
  await shot(staff, '01_dispatcher_dashboard');
  await staff.goto(`${BASE}/#/staff/orders`);
  await expectText(staff, /Хоргос → Тегеран/, 'orders list shows the demo order');
  await shot(staff, '02_dispatcher_orders');
  await staff.getByText(/Хоргос → Тегеран/).first().click();
  await expectText(staff, /Импорт из Excel|Очередь|Машины/, 'order card opens');
  await shot(staff, '03_dispatcher_order_cars');
  // order_mode = first_come (the default the scenario leaves) names the tab «Машины», queue mode «Очередь»
  await staff.getByRole('tab', { name: /Очередь|Машины/ }).click();
  await expectText(staff, /Иванов Сергей/, 'queue / trucks tab shows drivers');
  await shot(staff, '04_dispatcher_order_queue');
  // multicargo: general cargo order with the plan by truck
  await staff.goto(`${BASE}/#/staff/orders`);
  await clickControl(staff, /^Другой груз$/);
  await expectText(staff, /Цемент М500/, 'orders list: filter "Other cargo" shows 100 t of cement');
  await staff.getByText(/Цемент М500/).first().click();
  await clickControl(staff, /^Груз$/);
  await expectText(staff, /План по машинам/, 'cement order: plan by truck');
  await shot(staff, '04b_dispatcher_cargo_plan');
  await staff.goto(`${BASE}/#/staff/orders/new`);
  await staff.waitForTimeout(1500);
  await clickControl(staff, /^Другой груз$/).catch(() => {});
  await expectText(staff, /Наименование груза/, 'order form: "Other cargo" fields');
  await expectText(staff, /Допустимые кузова/, 'order form: body type chips');
  await shot(staff, '04c_dispatcher_order_form_cargo');
  await staff.goto(`${BASE}/#/staff/monitoring`);
  await shot(staff, '05_dispatcher_monitoring');
  await staff.goto(`${BASE}/#/staff/finance`);
  await expectText(staff, /Залоги|Deposits/, 'finance opens');
  await shot(staff, '06_dispatcher_finance');
  await staff.goto(`${BASE}/#/staff/inbox`);
  await expectText(staff, /Вернуть залог водителю/, 'inbox lists the deposit to return (review P-1)');
  await shot(staff, '06b_dispatcher_inbox');
  await staff.goto(`${BASE}/#/staff/drivers`);
  await staff.getByText(/Проверен/).first().click().catch(() => {});
  await expectText(staff, /Тент/, 'drivers list shows the body type');
  await shot(staff, '07_dispatcher_drivers');

  // ------------------------------------------------------------- client (phone viewport, Persian = RTL check)
  const cctx = await browser.newContext({ viewport: { width: 400, height: 860 }, deviceScaleFactor: 2, isMobile: true, hasTouch: true });
  const client = await cctx.newPage();
  await login(client, 'client@avtovoz.demo');
  await expectText(client, /Мои заказы/, 'client sees "My orders"');
  // order cards (client_home.dart): cars show trucks on the way, other cargo the tonnage shipped (S2b)
  await expectText(client, /В пути 1 из 1 машин/, 'client: car order №1031 "on the way 1 of 1 trucks"');
  await expectText(client, /Доставлено 1 из 5/, 'client: cement order "delivered 1 of 5"');
  await expectText(client, /21[.,]5 из 100 т/, 'client: progress "21.5 of 100 t"');
  await shot(client, '08_client_orders');
  await client.getByText(/Хоргос → Тегеран/).first().click();
  await expectText(client, /777AAA02/, 'client order shows truck plates');
  await shot(client, '09_client_order_map');
  await client.getByText(/777AAA02/).first().click().catch(() => client.goto(`${BASE}/#/client`));
  await expectText(client, /Хронология/, 'client trip screen');
  await shot(client, '10_client_trip');
  // switch to Farsi (RTL)
  await client.goto(`${BASE}/#/client`);
  await client.getByRole('button', { name: /Язык|Language/ }).first().click();
  await client.getByRole('menuitem', { name: 'فارسی' }).click();
  await expectText(client, /سفارش‌های من/, 'Farsi UI renders (RTL)');
  await expectText(client, /در راه: 1 از 1 کامیون/, 'Farsi: trucks on the way translated');
  await shot(client, '11_client_orders_fa_rtl');

  // ------------------------------------------------------------- first login of an invited client (code from e-mail)
  const { createClient } = require('@supabase/supabase-js');
  const api = createClient('http://127.0.0.1:54321', 'sb_publishable_ACJWlzQHlZjBrEguHvfOxg_3BJgxAaH', { auth: { persistSession: false } });
  await api.auth.signInWithPassword({ email: 'dispatcher@avtovoz.demo', password: 'Demo12345' });
  const invited = `ui${Date.now()}@client.example`;
  await api.rpc('staff_create_client', { p_company: 'UI Test LLP', p_contact_name: 'UI', p_email: invited });
  await api.functions.invoke('invite-user', { body: { email: invited } });
  const code = await codeFromMail(invited);
  const fresh = await (await browser.newContext({ viewport: { width: 400, height: 860 }, deviceScaleFactor: 2, isMobile: true, hasTouch: true })).newPage();
  await fresh.goto(`${BASE}/#/login`);
  await enableSemantics(fresh);
  await pinRussian(fresh);
  await fresh.getByRole('button', { name: /Первый вход или забыли пароль/ }).click();
  await fresh.waitForTimeout(1000);
  const em = fresh.getByRole('textbox', { name: /^Email$/ });
  await typeInto(em, invited);
  await fresh.getByRole('button', { name: /Отправить код на почту/ }).click();
  const codeBox = fresh.getByRole('textbox', { name: /Код из письма/ });
  await codeBox.waitFor({ timeout: 20000 });
  await shot(fresh, '12_first_login_code');
  // the screen sent a second code (re-send); take the newest e-mail
  await fresh.waitForTimeout(1500);
  const latest = await codeFromMail(invited);
  await typeInto(codeBox, latest);
  const p1 = fresh.getByRole('textbox', { name: /Новый пароль/ });
  await typeInto(p1, 'UiClient123');
  const p2 = fresh.getByRole('textbox', { name: /Повторите пароль/ });
  await typeInto(p2, 'UiClient123');
  await fresh.getByRole('button', { name: /Сохранить пароль и войти/ }).click();
  await expectText(fresh, /Мои заказы/, 'invited client sets a password with the e-mail code and lands in the cabinet');
  await shot(fresh, '13_first_login_done');
  void code;

  // ------------------------------------------------------------- public tracking page without login (T-6)
  const trk = await api.from('v_orders').select('id').eq('notes', 'E2E: tracking').single();
  const token = trk.data ? (await api.rpc('create_tracking_link', { p_order: trk.data.id })).data : null;
  if (!token) {
    failures.push('tracking demo order from e2e/scenario.mjs not found');
  } else {
    const pub = await (await browser.newContext({ viewport: { width: 400, height: 860 }, deviceScaleFactor: 2, isMobile: true, hasTouch: true })).newPage();
    await pub.goto(`${BASE}/#/t/${token}`);
    await enableSemantics(pub);
    await expectText(pub, /555BBB05/, 'public tracking page shows the truck without login');
    await expectText(pub, /Жибек|Zhibek|ژیبک/, 'public tracking page shows the passed checkpoint');
    const leaked = await pub.evaluate(() => /Ахметов|45\s?000/.test(document.body.innerText + [...document.querySelectorAll('[aria-label]')]
      .map((e) => e.getAttribute('aria-label')).join(' ')));
    if (leaked) failures.push('public tracking page shows the driver name or the rate');
    console.log(`  ${leaked ? '✗' : '✓'} public tracking page hides the driver name and the rate`);
    await shot(pub, '14_public_tracking');
    await pub.goto(`${BASE}/#/t/not-a-real-token-000000000`);
    await enableSemantics(pub);
    await shot(pub, '15_public_tracking_invalid');
  }

  await browser.close();
  if (failures.length) {
    console.log('FAILED:', failures);
    process.exit(1);
  }
  console.log('UI smoke OK');
})();
