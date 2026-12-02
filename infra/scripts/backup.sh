#!/usr/bin/env bash
# Daily backup (TZ 9.5): database dump + storage files, kept BACKUP_KEEP_DAYS days.
# cron:  20 2 * * *  /opt/avtovoz/infra/scripts/backup.sh >> /var/log/avtovoz-backup.log 2>&1
set -euo pipefail
cd "$(dirname "$0")/.."
set -a; source .env; set +a

stamp=$(date +%Y%m%d-%H%M)
mkdir -p "$BACKUP_DIR"
pg_dump "$DB_URL" --format=custom --no-owner --file "$BACKUP_DIR/db-$stamp.dump"
tar -C "$STORAGE_DIR" -czf "$BACKUP_DIR/storage-$stamp.tar.gz" .

find "$BACKUP_DIR" -type f -mtime +"$BACKUP_KEEP_DAYS" -delete

if [[ -n "${BACKUP_REMOTE:-}" ]]; then
  rsync -a --delete "$BACKUP_DIR/" "$BACKUP_REMOTE/"
fi
echo "$(date -Is) backup ok: $stamp"
