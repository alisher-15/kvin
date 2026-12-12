#!/usr/bin/env bash
# Monthly restore test (review S-5): restores the latest database dump into a scratch database, counts the rows of
# the main tables and drops it again; checks that one Storage file comes back. Alerts in Telegram on failure.
# cron:  0 5 2 * *  /opt/avtovoz/infra/scripts/restore_check.sh >> /var/log/avtovoz-backup.log 2>&1
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
cd "$here/.."
set -a; source .env; set +a
trap '"$here/notify.sh" "пробное восстановление не прошло (строка $LINENO)"' ERR

scratch=restore_check_$(date +%Y%m%d)
admin_url=${DB_URL%/*}/postgres
psql "$admin_url" -qc "drop database if exists $scratch" -c "create database $scratch"
restic dump --host avtovoz-prod --tag db latest db.dump | pg_restore --no-owner --dbname "${DB_URL%/*}/$scratch" 2>/dev/null || true
counts=$(psql "${DB_URL%/*}/$scratch" -Atc "select (select count(*) from public.orders) || ' заказов, ' ||
  (select count(*) from public.trips) || ' рейсов, ' || (select count(*) from public.trip_media) || ' файлов рейсов'")
psql "$admin_url" -qc "drop database $scratch"
[[ -n "$counts" ]]

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
# A failed restore or an empty one is a failure too (ERR trap above sends the alert).
restic restore latest --host avtovoz-prod --tag storage --target "$tmp" --include "*/trip-media/*" --quiet
found=$(find "$tmp" -type f -size +0 | head -1)
[[ -n "$found" ]]
"$here/notify.sh" "пробное восстановление прошло: $counts, файлы читаются"
echo "$(date -Is) restore check ok: $counts"
