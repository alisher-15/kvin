// R-5 / BR-34: anonymise an account that asked to be deleted and remove its document files.
// Called by a dispatcher / admin with their JWT: { "user_id": "<uuid>" }.
// 1. RPC staff_anonymize_user as the caller (checks role, request, open trips and settlements; wipes the
//    personal data in the DB; repeat calls are allowed and only retry the files).
// 2. With the service key: every file under "<user_id>/" in bucket driver-docs is removed (SQL cannot delete
//    Storage objects). Receipts stay: they are financial records.
// No external dependencies: plain fetch to PostgREST and Storage.

const URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const ANON = Deno.env.get("SUPABASE_ANON_KEY")!;
const BUCKET = "driver-docs";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });
const service = { apikey: SERVICE, Authorization: `Bearer ${SERVICE}`, "Content-Type": "application/json" };

// All object paths under a folder (Storage "list" is one level deep; folders have id = null).
async function listAll(prefix: string): Promise<string[]> {
  const out: string[] = [];
  for (let offset = 0; ; offset += 100) {
    const res = await fetch(`${URL}/storage/v1/object/list/${BUCKET}`, {
      method: "POST",
      headers: service,
      body: JSON.stringify({ prefix, limit: 100, offset }),
    });
    if (!res.ok) throw new Error(`list ${res.status}: ${await res.text()}`);
    const items: { name: string; id: string | null }[] = await res.json();
    for (const it of items) {
      const path = `${prefix}/${it.name}`;
      if (it.id === null) out.push(...await listAll(path));
      else out.push(path);
    }
    if (items.length < 100) return out;
  }
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  try {
    const { user_id: userId } = await req.json().catch(() => ({}));
    if (!/^[0-9a-f-]{36}$/i.test(String(userId ?? ""))) return json(400, { error: "VALIDATION" });

    // 1. Business rules and DB anonymisation run as the caller.
    const rpc = await fetch(`${URL}/rest/v1/rpc/staff_anonymize_user`, {
      method: "POST",
      headers: { apikey: ANON, Authorization: req.headers.get("Authorization") ?? "", "Content-Type": "application/json" },
      body: JSON.stringify({ p_user: userId }),
    });
    if (!rpc.ok) {
      const err = await rpc.json().catch(() => ({}));
      return json(rpc.status === 401 ? 401 : 400, { error: err.message ?? "RPC_FAILED", detail: err.details });
    }
    const folder: string = await rpc.json();

    // 2. Files.
    const paths = await listAll(folder);
    if (paths.length > 0) {
      const del = await fetch(`${URL}/storage/v1/object/${BUCKET}`, {
        method: "DELETE",
        headers: service,
        body: JSON.stringify({ prefixes: paths }),
      });
      if (!del.ok) return json(502, { error: "FILES_FAILED", detail: await del.text() });
    }
    return json(200, { anonymized: true, files_removed: paths.length });
  } catch (e) {
    console.error("[delete-account]", e);
    return json(500, { error: "INTERNAL" });
  }
});
