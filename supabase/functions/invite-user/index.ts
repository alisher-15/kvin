// Sends the 6-digit login code to an invited client / staff member (BR-35).
// Flow: staff calls RPC staff_create_client / staff_add_client_user / admin_invite_staff (creates the invitation,
// validates business rules) -> then this function: creates the auth user (confirmed e-mail, no password)
// and sends the "recovery" e-mail with the code. The person opens "First login", enters the code and a password.
// Called with the staff member's JWT (verify_jwt = true). Re-calling it re-sends the code.
// No external dependencies: plain fetch to Auth (GoTrue) and PostgREST.

import { corsHeaders, jsonResponse } from "../_shared/cors.ts";

const URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

const service = { apikey: SERVICE, Authorization: `Bearer ${SERVICE}`, "Content-Type": "application/json" };

async function rest<T>(path: string): Promise<T[]> {
  const res = await fetch(`${URL}/rest/v1/${path}`, { headers: service });
  if (!res.ok) throw new Error(`rest ${res.status}: ${await res.text()}`);
  return await res.json();
}

Deno.serve(async (req) => {
  // CORS: only the web app's origin when ALLOWED_ORIGINS is set (review S-9)
  const json = (status: number, body: unknown) => jsonResponse(req, status, body);
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders(req) });
  try {
    // 1. Who is calling? Must be an active dispatcher/admin.
    const authHeader = req.headers.get("Authorization") ?? "";
    const userRes = await fetch(`${URL}/auth/v1/user`, { headers: { apikey: SERVICE, Authorization: authHeader } });
    if (!userRes.ok) return json(401, { error: "NOT_ALLOWED" });
    const caller = await userRes.json();
    const [me] = await rest<{ role: string; status: string }>(`profiles?id=eq.${caller.id}&select=role,status`);
    if (!me || me.status !== "active" || !["dispatcher", "admin"].includes(me.role)) {
      return json(403, { error: "NOT_ALLOWED" });
    }

    // 2. Is this e-mail invited (or an existing client/staff account to re-send the code)?
    const { email: raw } = await req.json().catch(() => ({}));
    const email = String(raw ?? "").trim().toLowerCase();
    // no LIKE wildcards (* % \\) in the address; "_" is valid in e-mails and is escaped (review S-12):
    // a crafted address must not match someone else's invitation
    if (!/^[^@\s*%\\]+@[^@\s*%\\]+\.[^@\s*%\\]+$/.test(email)) return json(400, { error: "INVALID_EMAIL" });
    const enc = encodeURIComponent(email.replace(/_/g, "\\_"));
    const [invitation] = await rest<{ role: string; client_id: string | null }>(
      `invitations?email=ilike.${enc}&accepted_at=is.null&select=role,client_id&limit=1`,
    );
    const [profile] = await rest<{ role: string }>(`profiles?email=ilike.${enc}&select=role&limit=1`);
    if (!invitation && (!profile || profile.role === "driver")) return json(404, { error: "NOT_FOUND" });
    const role = invitation?.role ?? profile?.role;
    if (role === "admin" && me.role !== "admin") return json(403, { error: "NOT_ALLOWED" });

    // 3. Create the account (the DB trigger turns the invitation into a profile with the right role).
    if (!profile) {
      let lang = "ru";
      if (invitation?.client_id) {
        const [client] = await rest<{ language: string }>(`clients?id=eq.${invitation.client_id}&select=language`);
        lang = client?.language ?? "ru";
      }
      const created = await fetch(`${URL}/auth/v1/admin/users`, {
        method: "POST",
        headers: service,
        body: JSON.stringify({ email, email_confirm: true, user_metadata: { lang } }),
      });
      if (!created.ok) return json(400, { error: "CREATE_FAILED", detail: await created.text() });
    }

    // 4. Send the code ("recovery" template = supabase/templates/login_code.html).
    const sent = await fetch(`${URL}/auth/v1/recover`, { method: "POST", headers: service, body: JSON.stringify({ email }) });
    if (!sent.ok) return json(502, { error: "EMAIL_FAILED", detail: await sent.text() });

    return json(200, { sent: true, email });
  } catch (e) {
    console.error("[invite-user]", e);
    return json(500, { error: "INTERNAL" });
  }
});
