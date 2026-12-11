// Screen recordings of the app (driver, client, dispatcher) for a demo without a device.
// Prereqs: local stack + `node e2e/scenario.mjs && node e2e/showcase.mjs`, web build served on :8080
//   (SCREENSHOT_MODE=true build shows the phone-only driver trip controls).
// Usage: node e2e/walkthrough.cjs <outDir>   → driver.webm, client.webm, dispatcher.webm
const { chromium } = require('playwright');
const { createClient } = require('@supabase/supabase-js');
const path = require('path');
const fs = require('fs');

const BASE = process.env.WEB_URL || 'http://127.0.0.1:8080';
const OUT = path.resolve(process.argv[2] || path.join(__dirname, 'walkthrough'));
const SERVICE = process.env.SUPABASE_SERVICE_ROLE_KEY ||
  'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZS1kZW1vIiwicm9sZSI6InNlcnZpY2Vfcm9sZSIsImV4cCI6MTk4MzgxMjk5Nn0.EGIM96RAZx35lJzdJsyH-qQwv8Hdp7fsn3W0YpN81IU';
const db = createClient('http://127.0.0.1:54321', SERVICE, { auth: { persistSession: false } });
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const RECEIPT = path.join(__dirname, 'showcase-assets', 'receipt.jpg');

const PHONE = { viewport: { width: 390, height: 844 }, deviceScaleFactor: 2, isMobile: true, hasTouch: true };
const DESKTOP = { viewport: { width: 1440, height: 900 }, deviceScaleFactor: 1 };

// Visible "finger" so the viewer sees where the tap happens.
const TAP_JS = `window.__tap = (x, y) => {
  const d = document.createElement('div');
  d.style.cssText = 'position:fixed;z-index:2147483647;pointer-events:none;width:44px;height:44px;border-radius:50%;' +
    'background:rgba(36,71,122,.35);border:2px solid rgba(36,71,122,.8);transform:translate(-50%,-50%) scale(.6);' +
    'transition:transform .35s ease-out, opacity .5s ease-out;left:' + x + 'px;top:' + y + 'px';
  document.body.appendChild(d);
  requestAnimationFrame(() => { d.style.transform = 'translate(-50%,-50%) scale(1.2)'; });
  setTimeout(() => { d.style.opacity = '0'; }, 450);
  setTimeout(() => d.remove(), 1000);
};`;

async function open(browser, device, name) {
  const ctx = await browser.newContext({ ...device, recordVideo: { dir: path.join(OUT, name), size: device.isMobile
    ? { width: device.viewport.width * 2, height: device.viewport.height * 2 } : device.viewport } });
  await ctx.addInitScript(TAP_JS);
  const page = await ctx.newPage();
  page.on('pageerror', (e) => console.log('pageerror', e.message));
  return { ctx, page };
}

async function semantics(page) {
  await page.waitForSelector('flt-semantics-placeholder, flutter-view', { state: 'attached', timeout: 60000 });
  await page.evaluate(() => document.querySelector('flt-semantics-placeholder')?.click());
  await sleep(800);
}

async function tapAt(page, x, y) {
  await page.evaluate(([a, b]) => window.__tap?.(a, b), [x, y]);
  await sleep(250);
  await page.mouse.click(x, y);
  await page.mouse.move(2, 2);   // no hover tooltips left on screen
}

/** Taps the smallest visible semantics node whose label/text matches `re` (Flutter merges tile texts). */
async function tap(page, re, { pause = 1200, nth = 0, timeout = 20000 } = {}) {
  const deadline = Date.now() + timeout;
  for (;;) {
    const box = await page.evaluate(([src, flags, n]) => {
      const rx = new RegExp(src, flags);
      const hits = [];
      for (const e of document.querySelectorAll('flt-semantics, [aria-label], [role]')) {
        const label = e.getAttribute('aria-label') || '';
        const own = [...e.childNodes].filter((c) => c.nodeType === 3).map((c) => c.textContent).join('');
        if (!rx.test(label) && !rx.test(own) && !rx.test(e.textContent || '')) continue;
        const r = e.getBoundingClientRect();
        if (r.width < 4 || r.height < 4 || r.bottom < 0 || r.top > innerHeight) continue;
        hits.push({ x: r.left + r.width / 2, y: r.top + r.height / 2, area: r.width * r.height, top: r.top });
      }
      hits.sort((a, b) => a.area - b.area);
      const uniq = hits.filter((h, i) => !hits.slice(0, i).some((o) => Math.abs(o.x - h.x) < 2 && Math.abs(o.y - h.y) < 2));
      // Most specific node first (a container's text includes its children's text).
      return uniq[n] || null;
    }, [re.source, re.flags, nth]);
    if (box) {
      await tapAt(page, box.x, box.y);
      await sleep(pause);
      return;
    }
    if (Date.now() > deadline) {
      await page.screenshot({ path: path.join(OUT, 'fail.png') }).catch(() => {});
      throw new Error(`not found: ${re}`);
    }
    await sleep(300);
  }
}

async function tapRole(page, role, name, pause = 1200) {
  const loc = page.getByRole(role, { name }).first();
  try {
    await loc.waitFor({ timeout: 20000 });
  } catch (e) {
    await page.screenshot({ path: path.join(OUT, 'fail.png') }).catch(() => {});
    throw e;
  }
  const b = await loc.boundingBox();
  await tapAt(page, b.x + b.width / 2, b.y + b.height / 2);
  await sleep(pause);
}

async function typeSlow(page, loc, text) {
  await loc.waitFor({ timeout: 20000 });
  const b = await loc.boundingBox();
  await tapAt(page, b.x + b.width / 2, b.y + b.height / 2);
  await sleep(450);
  await page.keyboard.type(text, { delay: 70 });
  await sleep(300);
  if (!(await loc.inputValue().catch(() => text)).includes(text.slice(-3))) await loc.fill(text);
}

async function scroll(page, dy, steps = 8, x = 195, y = 500) {
  await page.mouse.move(x, y);
  for (let i = 0; i < steps; i++) {
    await page.mouse.wheel(0, dy / steps);
    await sleep(60);
  }
  await sleep(900);
}

async function russian(page) {
  await page.getByRole('button', { name: /Язык|Language|Тіл|زبان/ }).first().click();
  await page.getByRole('menuitem', { name: 'Русский' }).click();
  await sleep(600);
}

async function loginDriver(page, phone, { first = true } = {}) {
  if (first) {
    await page.goto(`${BASE}/#/login`);
    await semantics(page);
    await russian(page);
    await sleep(800);
  }
  await tapRole(page, 'tab', /Водитель/, 900);
  // The field starts with "+7": type the remaining 10 digits like a real user.
  await typeSlow(page, page.getByRole('textbox', { name: /Номер телефона/ }), phone.slice(1));
  // Password from the dispatcher (demo: Demo12345, see e2e/driver_login.mjs).
  await typeSlow(page, page.getByRole('textbox', { name: /Пароль/ }), 'Demo12345');
  await tapRole(page, 'button', /^Войти$/, 3500);
}

async function loginEmail(page, email) {
  await page.goto(`${BASE}/#/login`);
  await semantics(page);
  await russian(page);
  await sleep(800);
  await typeSlow(page, page.getByRole('textbox', { name: /^Email$/ }), email);
  await typeSlow(page, page.getByRole('textbox', { name: /Пароль/ }), 'Demo12345');
  await tapRole(page, 'button', /^Войти$/, 3500);
}

async function finish(ctx, page, name) {
  await sleep(1500);
  const video = page.video();
  await ctx.close();
  const src = await video.path();
  const dst = path.join(OUT, `${name}.webm`);
  fs.renameSync(src, dst);
  fs.rmSync(path.dirname(src), { recursive: true, force: true });
  console.log('✓', dst);
}

(async () => {
  fs.mkdirSync(OUT, { recursive: true });
  // Driver 77000000013 (test SMS code) is free to book: drop the reserve offer left by scenario.mjs.
  const d3 = (await db.from('profiles').select('id').eq('phone', '77000000013').single()).data.id;
  await db.from('bookings').update({ status: 'cancelled_by_driver', cancelled_at: new Date().toISOString() })
    .eq('driver_id', d3).in('status', ['hold', 'on_review', 'confirmed', 'reserve', 'reserve_offered']);
  await db.from('bookings').update({ hold_expires_at: new Date(Date.now() + 29 * 60e3).toISOString() }).eq('status', 'hold');

  const browser = await chromium.launch();
  const only = process.env.ONLY;

  // ============================================================ driver
  if (!only || only === 'driver') {
    const { ctx, page } = await open(browser, PHONE, 'driver');
    await loginDriver(page, '77000000013');
    await sleep(1500);
    await tap(page, /Мешхед/, { pause: 2500 });                 // order card
    await tapRole(page, 'button', /Записаться/, 3000);          // 30-minute hold
    await scroll(page, 250);
    const chooser = page.waitForEvent('filechooser', { timeout: 15000 });
    await tapRole(page, 'button', /Загрузить чек/, 300);
    const fc = await chooser.catch(() => null);
    if (fc) await fc.setFiles(RECEIPT);
    else {
      await sleep(800);
      const fc2 = page.waitForEvent('filechooser', { timeout: 15000 });
      await tap(page, /Галерея|Файл|Выбрать/);
      await (await fc2).setFiles(RECEIPT);
    }
    await sleep(3500);                                          // "receipt on review", queue number
    await scroll(page, -400);
    await sleep(1500);
    await page.goBack();
    await sleep(1500);
    await page.goBack();
    await sleep(1500);
    await tap(page, /Мои рейсы/, { pause: 2500 });
    // Same app, another driver who is on the road
    await tap(page, /Профиль/, { pause: 1500 });
    await scroll(page, 600);
    await tap(page, /Выйти/, { pause: 2500 });
    await loginDriver(page, '77000000012', { first: false });
    await tap(page, /Мои рейсы/, { pause: 2000 });
    await tap(page, /Ташкент/, { pause: 3000 });
    await scroll(page, 500);
    await scroll(page, 900);
    await scroll(page, -1400);
    await finish(ctx, page, 'driver');
  }

  // ============================================================ client
  if (!only || only === 'client') {
    const { ctx, page } = await open(browser, PHONE, 'client');
    await loginEmail(page, 'client@avtovoz.demo');
    await sleep(1500);
    await tap(page, /№1002/, { pause: 5000 });                  // map with trucks
    await tap(page, /777AAA02/, { pause: 4500 });               // unloaded trip, waiting for acceptance
    await scroll(page, 450);
    await tapRole(page, 'button', /Принять рейс/, 1500);
    await tap(page, /^(Принять|Подтвердить|Да)$/, { pause: 3000, nth: 0 }).catch(() => {});
    await scroll(page, -450);
    await sleep(1500);
    await page.goBack();
    await sleep(2500);
    await tap(page, /555BBB05/, { pause: 4500 });               // live trip
    await scroll(page, 600);
    await scroll(page, -600);
    await page.goBack();
    await sleep(1500);
    await page.goBack();
    await sleep(1500);
    await tapRole(page, 'button', /Язык/, 800);
    await tapRole(page, 'menuitem', /فارسی/, 2500);
    await tapRole(page, 'button', /زبان/, 800);
    await tapRole(page, 'menuitem', /Русский/, 2000);
    await finish(ctx, page, 'client');
  }

  // ============================================================ dispatcher
  if (!only || only === 'dispatcher') {
    const { ctx, page } = await open(browser, DESKTOP, 'dispatcher');
    await loginEmail(page, 'dispatcher@avtovoz.demo');
    await sleep(2000);
    await tap(page, /^Заказы$/, { pause: 2000 });
    await tap(page, /№1003/, { pause: 2500 });
    await tapRole(page, 'tab', /Очередь/, 2500);
    await tap(page, /^Чек$/, { pause: 3000 });                  // receipt preview
    await page.keyboard.press('Escape');
    await sleep(1200);
    await tap(page, /Подтвердить залог/, { pause: 3000 });
    await tapRole(page, 'tab', /Авто/, 2500);
    await scroll(page, 600, 8, 700, 600);
    await scroll(page, -600, 8, 700, 600);
    await tap(page, /^Водители$/, { pause: 2500 });
    await tap(page, /Ермеков/, { pause: 3000 });
    await tapRole(page, 'button', /Принять/, 2000);
    await scroll(page, 500, 8, 700, 600);
    await tap(page, /^Мониторинг$/, { pause: 6000 });
    await tap(page, /555BBB05/, { pause: 6000 });               // trip card with the track
    await scroll(page, 600, 8, 900, 600);
    await scroll(page, -600, 8, 900, 600);
    await tap(page, /^Финансы$/, { pause: 2500 });
    await tap(page, /^Выплаты$/, { pause: 2500 });
    await tap(page, /^Сводка$/, { pause: 2500 });
    await finish(ctx, page, 'dispatcher');
  }

  await browser.close();
})().catch((e) => { console.error(e); process.exit(1); });
