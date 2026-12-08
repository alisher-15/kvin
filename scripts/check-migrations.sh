#!/usr/bin/env bash
# Every migration from CUTOFF on must declare on its first line whether the previous app build
# can run on the schema after it:  -- backward_compatible: true   (or false)
# Rule and examples: CLAUDE.md, "Migrations: required rule".
set -euo pipefail
shopt -s nullglob
cd "$(dirname "$0")/.."
CUTOFF=20261208000000
fail=0
for f in supabase/migrations/*.sql; do
  v=$(basename "$f" | cut -d_ -f1)
  [[ "$v" < "$CUTOFF" ]] && continue
  if ! head -n 1 "$f" | grep -Eq '^-- backward_compatible: (true|false)$'; then
    echo "::error file=$f::first line must be '-- backward_compatible: true' or '-- backward_compatible: false'"
    fail=1
  fi
done
[[ $fail -eq 0 ]] && echo "migrations: ok"
exit $fail
