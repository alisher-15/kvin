// Supabase Auth "Send SMS" hook -> Kazakhstan SMS provider (Mobizon or SMSC.kz).
// Configure in production (see infra/README.md):
//   GOTRUE_HOOK_SEND_SMS_ENABLED=true
//   GOTRUE_HOOK_SEND_SMS_URI=https://<api-domain>/functions/v1/send-sms
//   GOTRUE_HOOK_SEND_SMS_SECRETS=v1,whsec_<base64>
// Function env: SEND_SMS_HOOK_SECRET (same value), SMS_PROVIDER=mobizon|smsc|log,
//   MOBIZON_API_KEY, MOBIZON_API_DOMAIN (default api.mobizon.kz), MOBIZON_FROM (optional alpha name),
//   SMSC_LOGIN, SMSC_PASSWORD, SMSC_SENDER (optional), SMS_TEMPLATE (default "{code} — код входа / kiru kody").
import { Webhook } from "npm:standardwebhooks@1.0.0";

type HookPayload = { user: { phone?: string }; sms: { otp: string } };

function hookError(status: number, message: string): Response {
  return new Response(JSON.stringify({ error: { http_code: status, message } }), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

async function sendMobizon(phone: string, text: string): Promise<void> {
  const domain = Deno.env.get("MOBIZON_API_DOMAIN") ?? "api.mobizon.kz";
  const key = Deno.env.get("MOBIZON_API_KEY");
  if (!key) throw new Error("MOBIZON_API_KEY is not set");
  const body = new URLSearchParams({ recipient: phone, text });
  const from = Deno.env.get("MOBIZON_FROM");
  if (from) body.set("from", from);
  const res = await fetch(
    `https://${domain}/service/message/sendsmsmessage?output=json&api=v1&apiKey=${encodeURIComponent(key)}`,
    { method: "POST", body },
  );
  const json = await res.json().catch(() => ({}));
  if (!res.ok || json.code !== 0) throw new Error(`mobizon: ${res.status} ${JSON.stringify(json)}`);
}

async function sendSmsc(phone: string, text: string): Promise<void> {
  const login = Deno.env.get("SMSC_LOGIN");
  const psw = Deno.env.get("SMSC_PASSWORD");
  if (!login || !psw) throw new Error("SMSC_LOGIN / SMSC_PASSWORD are not set");
  const body = new URLSearchParams({ login, psw, phones: phone, mes: text, fmt: "3", charset: "utf-8" });
  const sender = Deno.env.get("SMSC_SENDER");
  if (sender) body.set("sender", sender);
  const res = await fetch("https://smsc.kz/sys/send.php", { method: "POST", body });
  const json = await res.json().catch(() => ({}));
  if (!res.ok || json.error) throw new Error(`smsc: ${res.status} ${JSON.stringify(json)}`);
}

Deno.serve(async (req) => {
  const secret = Deno.env.get("SEND_SMS_HOOK_SECRET");
  if (!secret) return hookError(500, "SEND_SMS_HOOK_SECRET is not configured");

  const raw = await req.text();
  let payload: HookPayload;
  try {
    const wh = new Webhook(secret.replace("v1,whsec_", ""));
    payload = wh.verify(raw, Object.fromEntries(req.headers)) as HookPayload;
  } catch {
    return hookError(401, "invalid signature");
  }

  const phone = (payload.user?.phone ?? "").replace(/\D/g, "");
  const code = payload.sms?.otp;
  if (!phone || !code) return hookError(400, "phone or otp missing");

  const template = Deno.env.get("SMS_TEMPLATE") ?? "{code} — код входа / kiru kody";
  const text = template.replace("{code}", code);
  const provider = (Deno.env.get("SMS_PROVIDER") ?? "mobizon").toLowerCase();

  try {
    if (provider === "mobizon") await sendMobizon(phone, text);
    else if (provider === "smsc") await sendSmsc(phone, text);
    else console.log(`[send-sms:log] ${phone}: ${text}`);
  } catch (e) {
    console.error("[send-sms]", e);
    return hookError(502, "sms provider error");
  }
  return new Response("{}", { status: 200, headers: { "Content-Type": "application/json" } });
});
