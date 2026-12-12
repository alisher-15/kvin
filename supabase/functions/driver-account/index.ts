// Driver accounts by staff (customer decision 11.12.2026): login = phone, password set by a dispatcher/admin.
// Called with the staff member's JWT:
//   { "action": "create", "phone": "+7 700 000 00 11", "full_name": "Иванов Сергей" } -> { driver_id, login, password }
//   { "action": "reset_password", "driver_id": "<uuid>" }                               -> { driver_id, login, password }
// The password is temporary: the driver must choose a new one at the first sign-in (profiles.must_change_password).
// Role checks and audit run in the database as the caller (RPC staff_prepare_driver, staff_driver_login,
// staff_driver_account_event); only the auth user itself is created / updated here with the service key.
// Auth identity: <digits>@drivers.kvin.invalid, accepted by the DB trigger only with the one-time token from
// staff_prepare_driver (migration 20261213000100_driver_password_login.sql). The app builds the same address
// from the phone at sign-in.
// No external dependencies: plain fetch to Auth (GoTrue) and PostgREST.
import { corsHeaders, jsonResponse } from "../_shared/cors.ts";

const URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const ANON = Deno.env.get("SUPABASE_ANON_KEY")!;
export const DRIVER_LOGIN_DOMAIN = "drivers.kvin.invalid";

const service = { apikey: SERVICE, Authorization: `Bearer ${SERVICE}`, "Content-Type": "application/json" };

/** 10 digits: easy to dictate over the phone, too many to guess; it expires after 72 h (app.expire_driver_secrets). */
export function tempPassword(): string {
  const buf = new Uint32Array(10);
  crypto.getRandomValues(buf);
  return Array.from(buf, (n) => String(n % 10)).join("");
}

async function rpcAsCaller(req: Request, fn: string, args: Record<string, unknown>) {
  const res = await fetch(`${URL}/rest/v1/rpc/${fn}`, {
    method: "POST",
    headers: { apikey: ANON, Authorization: req.headers.get("Authorization") ?? "", "Content-Type": "application/json" },
    body: JSON.stringify(args),
  });
  const body = await res.json().catch(() => null);
  return { ok: res.ok, status: res.status, body };
}

const fail = (req: Request, r: { status: number; body: any }) =>
  jsonResponse(req, r.status === 401 ? 401 : 400, { error: r.body?.message ?? "RPC_FAILED" });

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders(req) });
  try {
    const input = await req.json().catch(() => ({}));
    const action = String(input.action ?? "");
    const password = tempPassword();

    if (action === "create") {
      // 1. Role and phone checks as the caller.
      const prep = await rpcAsCaller(req, "staff_prepare_driver", {
        p_phone: String(input.phone ?? ""),
        p_full_name: String(input.full_name ?? "").trim().slice(0, 200),
      });
      if (!prep.ok) return fail(req, prep);
      const { phone, token } = prep.body as { phone: string; token: string };

      // 2. The auth user; the DB trigger checks the token and creates the driver profile.
      const created = await fetch(`${URL}/auth/v1/admin/users`, {
        method: "POST",
        headers: service,
        body: JSON.stringify({
          email: `${phone}@${DRIVER_LOGIN_DOMAIN}`,
          password,
          email_confirm: true,
          user_metadata: { kvin_invite: token },
        }),
      });
      if (!created.ok) {
        const text = await created.text();
        return jsonResponse(req, 400, { error: /PHONE_TAKEN|already been registered|email_exists/.test(text) ? "PHONE_TAKEN" : "CREATE_FAILED" });
      }
      const user = await created.json();

      // 3. Audit as the caller.
      const ev = await rpcAsCaller(req, "staff_driver_account_event", { p_driver: user.id, p_action: "create" });
      if (!ev.ok) return fail(req, ev);
      return jsonResponse(req, 200, { driver_id: user.id, login: phone, password });
    }

    if (action === "reset_password") {
      const driverId = String(input.driver_id ?? "");
      if (!/^[0-9a-f-]{36}$/i.test(driverId)) return jsonResponse(req, 400, { error: "VALIDATION" });
      // 1. Role check as the caller (before anything changes) and the driver's login.
      const who = await rpcAsCaller(req, "staff_driver_login", { p_driver: driverId });
      if (!who.ok) return fail(req, who);
      const phone: string = who.body;

      // 2. New password; a driver who signed up by SMS before 12.2026 gets the login e-mail now.
      const updated = await fetch(`${URL}/auth/v1/admin/users/${driverId}`, {
        method: "PUT",
        headers: service,
        body: JSON.stringify({ email: `${phone}@${DRIVER_LOGIN_DOMAIN}`, email_confirm: true, password }),
      });
      if (!updated.ok) return jsonResponse(req, 400, { error: "UPDATE_FAILED" });

      // 3. Role check, audit, end the old sessions, force a new password at the next sign-in.
      const ev = await rpcAsCaller(req, "staff_driver_account_event", { p_driver: driverId, p_action: "reset_password" });
      if (!ev.ok) return fail(req, ev);
      return jsonResponse(req, 200, { driver_id: driverId, login: phone, password });
    }

    return jsonResponse(req, 400, { error: "VALIDATION" });
  } catch (e) {
    console.error("[driver-account]", e);
    return jsonResponse(req, 500, { error: "INTERNAL" });
  }
});
