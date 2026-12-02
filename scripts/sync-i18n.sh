#!/usr/bin/env bash
# Single sources of truth for texts:
#   app/l10n/strings.csv                         -> UI strings (4 languages)
#   supabase/functions/_shared/notifications.json -> notification texts (push + in-app)
set -euo pipefail
cd "$(dirname "$0")/.."
cp supabase/functions/_shared/notifications.json app/assets/notifications.json
(cd app && python3 tool/gen_l10n.py && flutter gen-l10n)
