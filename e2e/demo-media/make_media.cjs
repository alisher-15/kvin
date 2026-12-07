// Renders the demo media (document scans, receipts, waybills, dispute photo, video frames, invoice PDF)
// used by e2e/demo_seed.mjs. Output is committed, so this only needs re-running to change the pictures.
// Usage: NODE_PATH=<dir with playwright 1.49> node e2e/demo-media/make_media.cjs && swift e2e/demo-media/frames_to_mp4.swift
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');
const OUT = __dirname;

const paper = `font-family: -apple-system, 'Helvetica Neue', Arial, sans-serif; color:#1d1d1f;`;
const photo = (inner, tilt = -1.5) => `<html><body style="margin:0;width:1200px;height:900px;background:
  radial-gradient(ellipse at 30% 20%, #6b6f76 0%, #3b3e44 55%, #26282c 100%);display:flex;align-items:center;justify-content:center;${paper}">
  <div style="transform:rotate(${tilt}deg);box-shadow:0 30px 60px rgba(0,0,0,.55);">${inner}</div>
  <div style="position:absolute;inset:0;background:linear-gradient(115deg,rgba(255,255,255,.10),transparent 40%,rgba(0,0,0,.18));"></div></body></html>`;

const idCard = (title, rows, color) => photo(`<div style="width:860px;height:540px;border-radius:28px;background:linear-gradient(135deg,${color},#f4f6f8 70%);padding:40px;box-sizing:border-box;position:relative;">
  <div style="font-size:30px;font-weight:700;letter-spacing:1px;">${title}</div>
  <div style="font-size:18px;color:#555;margin-top:4px;">ДЕМО · DEMO · SAMPLE</div>
  <div style="display:flex;gap:36px;margin-top:36px;">
    <div style="width:220px;height:280px;border-radius:14px;background:linear-gradient(#c9ced6,#9aa1ab);display:flex;align-items:flex-end;justify-content:center;overflow:hidden;">
      <div style="width:120px;height:120px;border-radius:50%;background:#7d848f;margin-bottom:-10px;box-shadow:0 -150px 0 -30px #7d848f;"></div></div>
    <div style="font-size:24px;line-height:1.9;">${rows.map(([k, v]) => `<div><span style="color:#666;font-size:18px;">${k}</span><br><b>${v}</b></div>`).join('')}</div>
  </div>
  <div style="position:absolute;right:40px;bottom:30px;font-size:64px;font-weight:800;color:rgba(200,30,30,.22);transform:rotate(-14deg);">ОБРАЗЕЦ</div></div>`);

const receipt = (amount, order, when) => `<html><body style="margin:0;width:750px;height:1334px;background:#f2f2f7;${paper}">
  <div style="background:#fff;margin:120px 40px 0;border-radius:28px;padding:56px 40px;text-align:center;">
    <div style="width:110px;height:110px;border-radius:50%;background:#34c759;margin:0 auto;color:#fff;font-size:70px;line-height:110px;">✓</div>
    <div style="font-size:34px;font-weight:700;margin-top:30px;">Перевод выполнен</div>
    <div style="font-size:64px;font-weight:800;margin-top:24px;">${amount} ₸</div>
    <div style="text-align:left;font-size:26px;line-height:2.1;margin-top:40px;border-top:1px solid #e5e5ea;padding-top:24px;">
      <div style="display:flex;justify-content:space-between;"><span style="color:#8e8e93">Получатель</span><span>ТОО «Демо Логистик»</span></div>
      <div style="display:flex;justify-content:space-between;"><span style="color:#8e8e93">Телефон</span><span>+7 700 000 00 02</span></div>
      <div style="display:flex;justify-content:space-between;"><span style="color:#8e8e93">Комментарий</span><span>Залог, заказ №${order}</span></div>
      <div style="display:flex;justify-content:space-between;"><span style="color:#8e8e93">Дата</span><span>${when}</span></div>
      <div style="display:flex;justify-content:space-between;"><span style="color:#8e8e93">Квитанция</span><span>DEMO-${order}-${amount.replace(/\D/g, '')}</span></div>
    </div></div></body></html>`;

const cmr = (title, cargo, weight, from, to, seal, stamp) => photo(`<div style="width:820px;height:1080px;background:#fbfaf6;padding:44px;box-sizing:border-box;transform:scale(.78);transform-origin:center;position:relative;">
  <div style="display:flex;justify-content:space-between;align-items:baseline;"><div style="font-size:40px;font-weight:800;">${title}</div><div style="font-size:22px;color:#c0392b;font-weight:700;">CMR · ДЕМО</div></div>
  ${[['1. Отправитель', from[0]], ['2. Получатель', to[0]], ['3. Место погрузки', from[1]], ['4. Место разгрузки', to[1]],
     ['6. Наименование груза', cargo], ['11. Вес брутто', weight], ['Пломба', seal]].map(([k, v]) =>
     `<div style="border:2px solid #333;margin-top:-2px;padding:12px 16px;"><div style="font-size:16px;color:#555;">${k}</div><div style="font-size:26px;font-family:'Courier New',monospace;">${v}</div></div>`).join('')}
  <div style="display:flex;justify-content:space-between;margin-top:40px;font-size:18px;color:#555;"><div>Подпись отправителя<br><span style="font-size:44px;font-family:'Snell Roundhand',cursive;color:#1a3d8f;">Ахметов</span></div>
  <div style="width:200px;height:200px;border:6px solid rgba(30,60,160,.65);border-radius:50%;display:flex;align-items:center;justify-content:center;text-align:center;color:rgba(30,60,160,.75);font-weight:800;font-size:20px;transform:rotate(-12deg);">${stamp}</div></div></div>`, 1.2);

const scratch = photo(`<svg width="980" height="620" viewBox="0 0 980 620" xmlns="http://www.w3.org/2000/svg">
  <rect width="980" height="620" fill="#d9dde2"/><rect y="430" width="980" height="190" fill="#9aa0a6"/>
  <path d="M120 400 Q150 260 330 240 L560 230 Q680 230 760 300 L880 330 Q920 345 920 400 L920 430 L110 430 Z" fill="#f5f5f5" stroke="#999" stroke-width="3"/>
  <path d="M350 250 L540 245 Q630 250 700 305 L360 310 Z" fill="#a9c4d8"/>
  <circle cx="270" cy="440" r="70" fill="#222"/><circle cx="270" cy="440" r="34" fill="#888"/>
  <circle cx="760" cy="440" r="70" fill="#222"/><circle cx="760" cy="440" r="34" fill="#888"/>
  <path d="M470 360 l70 18 l55 -6 l60 22" stroke="#6b4b3a" stroke-width="5" fill="none"/>
  <ellipse cx="560" cy="372" rx="120" ry="55" fill="none" stroke="#e53935" stroke-width="8"/>
  <text x="40" y="60" font-size="34" font-family="Arial" font-weight="700" fill="#333">Haval Jolion · VIN …000007 · царапина на двери</text></svg>`, 0.8);

// video frame: a truck at a loading dock, the gate opens/closes and a counter runs
const frame = (kind, i, n) => {
  const p = i / (n - 1);
  const loading = kind === 'loading';
  const cargoX = loading ? 760 - p * 380 : 380 + p * 380;
  const ts = new Date(Date.UTC(2026, 11, 8, 5, 42, Math.floor(p * 15)));
  return `<html><body style="margin:0;width:1280px;height:720px;overflow:hidden;background:#1b1d21;${paper}">
  <svg width="1280" height="720" xmlns="http://www.w3.org/2000/svg">
   <defs><linearGradient id="sky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#8fb3d9"/><stop offset="1" stop-color="#dfe8f1"/></linearGradient></defs>
   <rect width="1280" height="420" fill="url(#sky)"/><rect y="420" width="1280" height="300" fill="#5a5d62"/>
   <rect x="700" y="150" width="560" height="300" fill="#b8bcc2"/><rect x="760" y="230" width="200" height="220" fill="#2d3035"/>
   <rect x="980" y="230" width="200" height="220" fill="#2d3035"/>
   <rect x="80" y="250" width="560" height="210" fill="#e9e9e4" stroke="#777" stroke-width="3"/>
   <text x="110" y="330" font-size="54" font-family="Arial" font-weight="800" fill="#c9a227">KVIN</text>
   <rect x="20" y="300" width="70" height="160" fill="#2f4f7f"/>
   <circle cx="150" cy="480" r="42" fill="#1a1a1a"/><circle cx="520" cy="480" r="42" fill="#1a1a1a"/><circle cx="600" cy="480" r="42" fill="#1a1a1a"/>
   <g transform="translate(${cargoX},380)"><rect width="120" height="80" fill="#b07a3c" stroke="#6d4a22" stroke-width="3"/>
     <rect x="-10" y="80" width="140" height="12" fill="#c8a165"/><rect x="40" y="92" width="10" height="40" fill="#333"/><rect x="70" y="92" width="10" height="40" fill="#333"/></g>
  </svg>
  <div style="position:absolute;left:24px;top:20px;background:rgba(0,0,0,.55);color:#fff;padding:10px 16px;border-radius:10px;font-size:26px;font-weight:700;">
    ● REC  ${loading ? 'Погрузка' : 'Выгрузка'}</div>
  <div style="position:absolute;right:24px;bottom:20px;background:rgba(0,0,0,.55);color:#fff;padding:8px 14px;border-radius:10px;font-size:22px;font-family:Menlo,monospace;">
    ${ts.toISOString().replace('T', ' ').slice(0, 19)} UTC · GPS ✓</div></body></html>`;
};

(async () => {
  const browser = await chromium.launch();
  const shot = async (html, file, w, h, type = 'jpeg') => {
    const page = await browser.newPage({ viewport: { width: w, height: h } });
    await page.setContent(html);
    await page.screenshot({ path: path.join(OUT, file), type, quality: type === 'jpeg' ? 78 : undefined });
    await page.close();
  };
  await shot(idCard('УДОСТОВЕРЕНИЕ ЛИЧНОСТИ', [['Фамилия, имя', 'ДЕМО ВОДИТЕЛЬ'], ['Дата рождения', '12.04.1985'], ['Номер', 'DEMO 0001234']], '#cfe3f7'), 'doc_id.jpg', 1200, 900);
  await shot(idCard('ВОДИТЕЛЬСКОЕ УДОСТОВЕРЕНИЕ', [['Категории', 'B, C, CE'], ['Действительно до', '01.01.2030'], ['Номер', 'DEMO KZ 777']], '#f7e7c8'), 'doc_license.jpg', 1200, 900);
  await shot(idCard('СВИДЕТЕЛЬСТВО О РЕГИСТРАЦИИ ТС', [['Марка', 'VOLVO FH / KRONE'], ['Год', '2021'], ['Гос. номер', 'DEMO 02']], '#d6efd8'), 'doc_vehicle.jpg', 1200, 900);
  await shot(idCard('ДОПУСК К МЕЖДУНАРОДНЫМ ПЕРЕВОЗКАМ', [['Карточка', 'DEMO-INT-55'], ['Страховка', 'Зелёная карта'], ['До', '31.12.2027']], '#eadcf5'), 'doc_permit.jpg', 1200, 900);
  for (const [i, when] of [[1, '05.12.2026 14:08'], [2, '06.12.2026 09:31'], [3, '07.12.2026 18:52']]) {
    await shot(receipt('5 000', '10' + (20 + i), when), `receipt_${i}.jpg`, 750, 1334);
  }
  await shot(cmr('Накладная CMR', 'Легковые автомобили, 8 шт. (Chery, Haval, Geely)', '12 400 кг', ['Khorgos Gateway', 'Хоргос, KZ'], ['Pars Auto Co.', 'Тегеран, IR'], 'KZ 008811', 'ДЕМО<br>ЛОГИСТИК'), 'waybill_cars.jpg', 1200, 900);
  await shot(cmr('Накладная CMR', 'Цемент М500, мешки 50 кг', '21 500 кг', ['ТОО «Цемент Демо»', 'Алматы, KZ'], ['ООО «Шёлковый путь»', 'Ташкент, UZ'], 'KZ 004512', 'ЦЕМЕНТ<br>ДЕМО'), 'waybill_cement.jpg', 1200, 900);
  await shot(cmr('Накладная CMR', 'Яблоки свежие, +2…+4 °C, 33 паллеты', '19 800 кг', ['Апорт Демо', 'Алматы, KZ'], ['Pars Fresh', 'Мешхед, IR'], 'KZ 006630', 'АПОРТ<br>ДЕМО'), 'waybill_fruit.jpg', 1200, 900);
  await shot(cmr('Накладная CMR', 'Керамическая плитка, 24 паллеты', '22 000 кг', ['Kashi Tile Demo', 'Мешхед, IR'], ['ТОО «Демо Импорт»', 'Алматы, KZ'], 'IR 551203', 'KASHI<br>DEMO'), 'waybill_tiles.jpg', 1200, 900);
  await shot(scratch, 'dispute_photo.jpg', 1200, 900);
  fs.mkdirSync(path.join(OUT, 'frames'), { recursive: true });
  for (const kind of ['loading', 'unloading']) {
    const n = 40;
    for (let i = 0; i < n; i++) await shot(frame(kind, i, n), `frames/${kind}_${String(i).padStart(3, '0')}.png`, 1280, 720, 'png');
  }
  const pdf = await browser.newPage();
  await pdf.setContent(`<div style="${paper}padding:40px;"><h1>Инвойс / Invoice DEMO-2026-118</h1><p>Продавец: Chery Export Demo · Покупатель: Pars Auto Co.</p>
    <table border="1" cellpadding="8" style="border-collapse:collapse;width:100%"><tr><th>VIN</th><th>Модель</th><th>Цвет</th></tr>
    ${Array.from({ length: 8 }, (_, i) => `<tr><td>LVVDB21B${String(i + 1).padStart(9, '0')}</td><td>Chery Tiggo 7 Pro</td><td>${i % 2 ? 'White' : 'Black'}</td></tr>`).join('')}</table>
    <p style="color:#c0392b">ДЕМО-ДОКУМЕНТ</p></div>`);
  await pdf.pdf({ path: path.join(OUT, 'invoice.pdf'), format: 'A4' });
  await browser.close();
  console.log('done');
})();
