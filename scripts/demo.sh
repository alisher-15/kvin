#!/usr/bin/env bash
# Demo helper (docs/DEMO.md).
#   ./scripts/demo.sh up               start Docker (OrbStack) + Supabase + web panel, print what to open
#   ./scripts/demo.sh reset            clean database + fresh demo data (dates relative to now)
#   ./scripts/demo.sh save [name]      snapshot database + files      -> demo-snapshots/<name>
#   ./scripts/demo.sh restore [name]   bring a snapshot back; dates are moved forward so that
#                                      "on the road 20 min ago" is again 20 min ago
#   ./scripts/demo.sh check            is everything up?
#   ./scripts/demo.sh web              (re)build and serve the dispatcher web panel on :8080
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT=$(pwd)
DB=${DB_CONTAINER:-supabase_db_avtovoz}
ST=${STORAGE_CONTAINER:-supabase_storage_avtovoz}
SNAP_DIR="$ROOT/demo-snapshots"
psql_admin() { docker exec -i "$DB" psql -U supabase_admin -d postgres -v ON_ERROR_STOP=1 -qtA "$@"; }
say() { printf '\n\033[1;33m▶ %s\033[0m\n' "$*"; }
lan_ip() { ipconfig getifaddr en0 2>/dev/null || ipconfig getifaddr en1 2>/dev/null || echo "?"; }

# tables that make up the demo state (data only; the schema comes from migrations)
TABLES_SQL="select format('%I.%I', schemaname, tablename) from pg_tables
  where (schemaname = 'public')
     or (schemaname = 'auth' and tablename not in ('schema_migrations'))
     or (schemaname = 'storage' and tablename = 'objects')
  order by 1"

docker_up() {
  if ! docker info >/dev/null 2>&1; then
    say "Starting OrbStack (Docker)"
    orb start >/dev/null 2>&1 || open -a OrbStack
    for _ in $(seq 1 60); do docker info >/dev/null 2>&1 && break; sleep 2; done
  fi
  docker info >/dev/null 2>&1 || { echo "Docker does not answer. Run: orb stop && orb start"; exit 1; }
}

supabase_up() {
  if curl -s -m 5 -o /dev/null http://127.0.0.1:54321/rest/v1/ && docker ps --format '{{.Names}}' | grep -q supabase_edge_runtime; then
    return
  fi
  say "Starting Supabase"
  npx supabase stop >/dev/null 2>&1 || true
  npx supabase start >/dev/null
}

web() {
  say "Building the web panel (≈1 min)"
  (cd app && flutter build web --release --dart-define-from-file=env/local.json >/dev/null)
  pkill -f "http.server 8080" 2>/dev/null || true
  nohup python3 -m http.server 8080 --bind 0.0.0.0 -d app/build/web >/tmp/kvin-web.log 2>&1 &
  sleep 1
}

check() {
  local ok=1
  docker info >/dev/null 2>&1 && echo "✓ Docker" || { echo "✗ Docker (orb stop && orb start)"; ok=0; }
  curl -s -m 5 -o /dev/null http://127.0.0.1:54321/rest/v1/ && echo "✓ Supabase API :54321" || { echo "✗ Supabase (npx supabase start)"; ok=0; }
  docker ps --format '{{.Names}}' 2>/dev/null | grep -q supabase_edge_runtime && echo "✓ Edge Functions" || { echo "✗ Edge Functions (npx supabase stop && npx supabase start)"; ok=0; }
  curl -s -m 3 -o /dev/null http://127.0.0.1:8080/ && echo "✓ Web panel http://localhost:8080" || { echo "✗ Web panel (./scripts/demo.sh web)"; ok=0; }
  local n; n=$(docker exec "$DB" psql -U postgres -qtAc "select count(*) from public.orders" 2>/dev/null || echo 0)
  [ "${n:-0}" -gt 0 ] && echo "✓ Demo data: $n orders" || { echo "✗ No demo data (./scripts/demo.sh reset)"; ok=0; }
  local ip; ip=$(lan_ip)
  local dev; dev=$(grep -o '"SUPABASE_URL": *"[^"]*"' app/env/device.json 2>/dev/null | grep -o 'http://[0-9.]*' || true)
  if [ "$dev" = "http://$ip" ]; then echo "✓ Mac IP $ip = iPhone build"; else echo "! Mac IP is $ip, iPhone build points to ${dev:-?}: rebuild for the iPhone (docs/DEMO.md, step 5)"; fi
  [ $ok = 1 ]
}

reset() {
  say "Clean database"
  npx supabase db reset >/dev/null
  say "Demo data (≈1 min)"
  node e2e/demo_seed.mjs
}

save() {
  local name=${1:-demo}
  local dir="$SNAP_DIR/$name"
  mkdir -p "$dir"
  say "Saving database → $dir"
  local tables; tables=$(psql_admin -c "$TABLES_SQL" | sed 's/^/-t /' | tr '\n' ' ')
  # shellcheck disable=SC2086
  docker exec "$DB" pg_dump -U supabase_admin -d postgres --data-only --disable-triggers $tables | gzip > "$dir/db.sql.gz"
  psql_admin -c "select now()" > "$dir/taken_at"
  say "Saving files (photos, videos, documents)"
  docker exec "$ST" tar -C /mnt -czf - . > "$dir/storage.tar.gz"
  du -sh "$dir" | awk '{print "Snapshot size: " $1}'
}

restore() {
  local name=${1:-demo}
  local dir="$SNAP_DIR/$name"
  [ -f "$dir/db.sql.gz" ] || { echo "No snapshot $dir"; exit 1; }
  say "Restoring database from $dir"
  npx supabase db reset >/dev/null   # schema from migrations
  # only the tables the snapshot has: reference data that a migration added later (checkpoints, cities)
  # stays when an older snapshot is restored
  local tables; tables=$(gunzip -c "$dir/db.sql.gz" | sed -n 's/^COPY \([^ ]*\) .*/\1/p' | sort -u | paste -sd, -)
  {
    echo "set session_replication_role = replica;"
    echo "truncate $tables cascade;"
    gunzip -c "$dir/db.sql.gz"
    cat <<SQL
-- move every date forward by the time passed since the snapshot
do \$\$
declare r record; shift interval := now() - '$(cat "$dir/taken_at")'::timestamptz;
begin
  for r in select table_schema, table_name, column_name from information_schema.columns c
            join pg_tables t on t.schemaname = c.table_schema and t.tablename = c.table_name
           where c.table_schema = 'public' and c.data_type = 'timestamp with time zone'
  loop
    execute format('update %I.%I set %I = %I + \$1 where %I is not null',
                   r.table_schema, r.table_name, r.column_name, r.column_name, r.column_name) using shift;
  end loop;
end \$\$;
set session_replication_role = origin;
SQL
  } | psql_admin >/dev/null
  say "Restoring files"
  docker exec "$ST" sh -c 'rm -rf /mnt/* && true'
  docker exec -i "$ST" tar -C /mnt -xzf - < "$dir/storage.tar.gz"
  echo "Done."
}

up() {
  docker_up
  supabase_up
  curl -s -m 3 -o /dev/null http://127.0.0.1:8080/ || web
  check || true
  cat <<EOF

Web panel:        http://localhost:8080   (dispatcher@avtovoz.demo / Demo12345)
Mail (codes):     http://127.0.0.1:54324
Database admin:   http://127.0.0.1:54323
EOF
}

cmd=${1:-up}; shift || true
case "$cmd" in
  up) up ;;
  reset) docker_up; supabase_up; reset ;;
  save) save "$@" ;;
  restore) docker_up; supabase_up; restore "$@" ;;
  check) check ;;
  web) web ;;
  *) sed -n 2,10p "$0"; exit 1 ;;
esac
