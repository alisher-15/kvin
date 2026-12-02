// Deletes trip videos/photos older than settings.video_retention_months (TZ 9.3). Run monthly:
//   cron: 40 3 1 * *  cd /opt/avtovoz && node infra/scripts/purge_old_media.mjs
// Env: SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY (server only — never ship it to the app).
import { createClient } from '@supabase/supabase-js';

const db = createClient(process.env.SUPABASE_URL, process.env.SUPABASE_SERVICE_ROLE_KEY, { auth: { persistSession: false } });

const { data: setting } = await db.from('settings').select('value').eq('key', 'video_retention_months').maybeSingle();
const months = Number(setting?.value ?? 12);
const cutoff = new Date();
cutoff.setMonth(cutoff.getMonth() - months);

let total = 0;
for (;;) {
  const { data: rows, error } = await db
    .from('trip_media')
    .select('id, storage_path')
    .lt('recorded_at', cutoff.toISOString())
    .limit(500);
  if (error) throw error;
  if (!rows.length) break;
  const { error: rmErr } = await db.storage.from('trip-media').remove(rows.map((r) => r.storage_path));
  if (rmErr) throw rmErr;
  const { error: delErr } = await db.from('trip_media').delete().in('id', rows.map((r) => r.id));
  if (delErr) throw delErr;
  total += rows.length;
}
console.log(`${new Date().toISOString()} purged ${total} media files older than ${months} months`);
