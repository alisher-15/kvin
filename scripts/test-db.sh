#!/usr/bin/env bash
# Runs pgTAP tests against the local Supabase stack (npx supabase start must be running).
set -euo pipefail
cd "$(dirname "$0")/.."
DB_URL=${DB_URL:-postgresql://postgres:postgres@127.0.0.1:54322/postgres}
psql "$DB_URL" -q -v ON_ERROR_STOP=1 -f supabase/test_helpers.sql
SUPABASE_INTERNAL_IMAGE_REGISTRY=${SUPABASE_INTERNAL_IMAGE_REGISTRY:-docker.io} npx supabase test db "$@"
