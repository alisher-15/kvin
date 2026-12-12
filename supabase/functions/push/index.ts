// Called by the DB trigger app.notification_push() (pg_net) for every new notification.
// Env: PUSH_WEBHOOK_SECRET (= app.config.push_webhook_secret), FCM_SERVICE_ACCOUNT (JSON of a Firebase
// service account with the "Firebase Cloud Messaging API Admin" role). SUPABASE_URL and
// SUPABASE_SERVICE_ROLE_KEY are provided by the Edge Runtime.
// Without FCM_SERVICE_ACCOUNT the function is a no-op: notifications are still shown in-app (Realtime).
import { createClient } from "npm:@supabase/supabase-js@2.119.2";
import { render, type Lang } from "../_shared/render.ts";
import { sendFcm } from "../_shared/fcm.ts";

const json = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });

Deno.serve(async (req) => {
  const secret = Deno.env.get("PUSH_WEBHOOK_SECRET");
  if (!secret || req.headers.get("x-webhook-secret") !== secret) return json(401, { error: "unauthorized" });

  const { notification_id } = await req.json().catch(() => ({}));
  if (!notification_id) return json(400, { error: "notification_id required" });

  const saRaw = Deno.env.get("FCM_SERVICE_ACCOUNT");
  if (!saRaw) return json(200, { skipped: "fcm_not_configured" });
  const sa = JSON.parse(saRaw);

  const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
    auth: { persistSession: false },
  });

  const { data: n, error } = await db
    .from("notifications")
    .select("id, user_id, type, params, push_sent_at, profiles!inner(language)")
    .eq("id", notification_id)
    .single();
  if (error || !n) return json(404, { error: "not found" });
  if (n.push_sent_at) return json(200, { skipped: "already_sent" });

  const { data: tokens } = await db.from("device_tokens").select("token").eq("user_id", n.user_id);
  if (!tokens?.length) return json(200, { skipped: "no_tokens" });

  // deno-lint-ignore no-explicit-any
  const lang = (((n as any).profiles?.language as Lang) ?? "ru");
  const params = (n.params ?? {}) as Record<string, unknown>;
  const { title, body } = render(n.type, params, lang);
  const data: Record<string, string> = { notification_id: n.id, type: n.type };
  for (const [k, v] of Object.entries(params)) {
    if (typeof v === "string" || typeof v === "number") data[k] = String(v);
  }

  const results = await Promise.all(tokens.map((t) => sendFcm(sa, t.token, title, body, data)));
  const dead = results.filter((r) => r.unregistered).map((r) => r.token);
  if (dead.length) await db.from("device_tokens").delete().in("token", dead);
  await db.from("notifications").update({ push_sent_at: new Date().toISOString() }).eq("id", n.id);

  return json(200, { sent: results.filter((r) => r.ok).length, removed: dead.length, errors: results.filter((r) => r.error).map((r) => r.error) });
});
