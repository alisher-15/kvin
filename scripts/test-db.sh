#!/usr/bin/env bash
# Runs pgTAP tests against the local Supabase stack (npx supabase start must be running).
set -euo pipefail
cd "$(dirname "$0")/.."
DB_URL=${DB_URL:-postgresql://postgres:postgres@127.0.0.1:54322/postgres}
if command -v psql >/dev/null 2>&1; then
  psql "$DB_URL" -q -v ON_ERROR_STOP=1 -f supabase/test_helpers.sql
else
  # no local psql client: run it inside the Supabase db container
  docker exec -i "${DB_CONTAINER:-supabase_db_avtovoz}" psql -U postgres -d postgres -q -v ON_ERROR_STOP=1 < supabase/test_helpers.sql
fi
SUPABASE_INTERNAL_IMAGE_REGISTRY=${SUPABASE_INTERNAL_IMAGE_REGISTRY:-docker.io} npx supabase test db "$@"
