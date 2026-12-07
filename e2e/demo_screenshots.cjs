const { chromium } = require('playwright');
const { execFileSync } = require('child_process');
const OUT = process.argv[2];
const q = (s) => execFileSync('docker', ['exec', 'supabase_db_avtovoz', 'psql', '-U', 'postgres', '-qtAc', s], { encoding: 'utf8' }).trim();
const trip = (num, phone) => q(`select t.id from trips t join orders o on o.id=t.order_id join profiles p on p.id=t.driver_id where o.number=${num} and p.phone='${phone}'`);
const ord = (num) => q(`select id from orders where number=${num}`);
async function session(b, vp, login) {
  const ctx = await b.newContext({ viewport: vp, deviceScaleFactor: 2, locale: 'ru-RU' });
  const p = await ctx.newPage();
  await p.goto('http://localhost:8080/#/login');
  await p.waitForTimeout(3500);
  await p.evaluate(() => document.querySelector('flt-semantics-placeholder')?.click());
  await p.waitForTimeout(800);
  await login(p);
  await p.waitForTimeout(4000);
  return p;
}
async function shot(p, route, name, wait = 3500) {
  await p.goto('http://localhost:8080/#' + route);
  await p.waitForTimeout(wait);
  await p.screenshot({ path: `${OUT}/${name}.png` });
  console.log(name);
}
(async () => {
  const b = await chromium.launch();
  const staff = await session(b, { width: 1440, height: 900 }, async (p) => {
    await p.click('input[aria-label="Email"]'); await p.waitForTimeout(500); await p.keyboard.type('dispatcher@avtovoz.demo');
    await p.keyboard.press('Tab'); await p.waitForTimeout(400); await p.keyboard.type('Demo12345'); await p.waitForTimeout(300);
    await p.keyboard.press('Enter');
  });
  await shot(staff, '/staff', '01_dispatcher_dashboard');
  await shot(staff, '/staff/orders', '02_dispatcher_orders');
  await shot(staff, '/staff/orders/' + ord(1005), '03_dispatcher_order_cement', 5000);
  await shot(staff, '/staff/trips/' + trip(1001, '77000000011'), '04_dispatcher_trip_on_road', 6000);
  await shot(staff, '/staff/monitoring', '05_dispatcher_monitoring_map', 7000);
  await shot(staff, '/staff/disputes', '06_dispatcher_disputes');
  await shot(staff, '/staff/trips/' + trip(1003, '77000000031'), '07_dispatcher_dispute_trip', 5000);
  await shot(staff, '/staff/finance', '08_dispatcher_finance');
  await shot(staff, '/staff/drivers', '09_dispatcher_drivers');
  await shot(staff, '/staff/deletions', '10_dispatcher_account_deletions');
  const client = await session(b, { width: 430, height: 932 }, async (p) => {
    await p.click('input[aria-label="Email"]'); await p.waitForTimeout(500); await p.keyboard.type('client@avtovoz.demo');
    await p.keyboard.press('Tab'); await p.waitForTimeout(400); await p.keyboard.type('Demo12345'); await p.waitForTimeout(300);
    await p.keyboard.press('Enter');
  });
  await shot(client, '/client', '11_client_orders');
  await shot(client, '/client/order/' + ord(1001), '12_client_order_cars');
  await shot(client, '/client/trip/' + trip(1001, '77000000011'), '13_client_trip_map', 6000);
  await shot(client, '/client/trip/' + trip(1006, '77000000026'), '14_client_trip_accept', 5000);
  await b.close();
})();
