// Nightly: removes trip-media files that were uploaded but never registered by driver_add_media (review S-8):
// an aborted upload, or a file put there by hand. They are listed by service_orphan_trip_media (older than 48 h).
//   cron: 50 3 * * *  cd /opt/avtovoz && node infra/scripts/purge_orphans.mjs
// Env: SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY (server only).
import { createClient } from '@supabase/supabase-js';

const db = createClient(process.env.SUPABASE_URL, process.env.SUPABASE_SERVICE_ROLE_KEY, { auth: { persistSession: false } });

let total = 0;
for (let round = 0; round < 20; round++) {
  const { data: paths, error } = await db.rpc('service_orphan_trip_media', { p_older_hours: 48, p_limit: 500 });
  if (error) throw error;
  if (!paths?.length) break;
  const { error: rmErr } = await db.storage.from('trip-media').remove(paths);
  if (rmErr) throw rmErr;
  total += paths.length;
  if (paths.length < 500) break;
}
console.log(`${new Date().toISOString()} removed ${total} unregistered trip files`);
