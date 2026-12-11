#!/usr/bin/env bash
# Daily backup (TZ 9.5, review S-5): database dump + Storage files into an encrypted, incremental restic repository
# on a second server in Kazakhstan. Only changed file blocks travel and are stored, so a month of trip videos costs
# its own size once, not 14 times; nothing is kept on the main disk.
# cron:  20 2 * * *  /opt/avtovoz/infra/scripts/backup.sh >> /var/log/avtovoz-backup.log 2>&1
# Env (infra/.env): DB_URL, STORAGE_DIR, RESTIC_REPOSITORY (e.g. sftp:backup@10.0.0.2:/srv/restic/avtovoz),
#   RESTIC_PASSWORD_FILE (key file, chmod 600, a copy kept offline: without it the backup cannot be read),
#   BACKUP_KEEP_DAILY / _WEEKLY / _MONTHLY, DISK_ALERT_PERCENT. First run: `restic init`.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
cd "$here/.."
set -a; source .env; set +a
fail() { "$here/notify.sh" "бэкап не прошёл: $*"; echo "$(date -Is) backup FAILED: $*" >&2; exit 1; }
trap 'fail "строка $LINENO"' ERR

# the dump goes straight into the repository (no copy on the main disk)
pg_dump "$DB_URL" --format=custom --no-owner \
  | restic backup --stdin --stdin-filename db.dump --tag db --host avtovoz-prod --quiet
restic backup "$STORAGE_DIR" --tag storage --host avtovoz-prod --quiet

# retention lives on the backup server: a file deleted on the main server stays in older snapshots
restic forget --host avtovoz-prod --keep-daily "${BACKUP_KEEP_DAILY:-14}" --keep-weekly "${BACKUP_KEEP_WEEKLY:-8}" \
  --keep-monthly "${BACKUP_KEEP_MONTHLY:-12}" --prune --quiet
# a small sample of the data is read back every night; the full test is restore_check.sh (monthly)
restic check --read-data-subset=1% --quiet

used=$(df --output=pcent "$STORAGE_DIR" | tail -1 | tr -dc 0-9)
if (( used >= ${DISK_ALERT_PERCENT:-85} )); then
  "$here/notify.sh" "диск с файлами заполнен на ${used}%"
fi
echo "$(date -Is) backup ok, disk ${used}%"
