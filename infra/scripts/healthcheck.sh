#!/usr/bin/env bash
# Uptime and health check every 5 minutes (review S-10). Alerts in Telegram once per problem, and once when it is
# fixed, so the chat does not fill up.
# cron:  */5 * * * *  /opt/avtovoz/infra/scripts/healthcheck.sh >> /var/log/avtovoz-health.log 2>&1
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
cd "$here/.."
set -a; source .env; set +a
state_dir=/var/lib/avtovoz-health; mkdir -p "$state_dir"

check() {   # check <name> <message> <command...>
  local name=$1 msg=$2; shift 2
  if "$@" >/dev/null 2>&1; then
    [[ -f "$state_dir/$name" ]] && { rm -f "$state_dir/$name"; "$here/notify.sh" "снова работает: $msg"; }
  else
    [[ -f "$state_dir/$name" ]] || { touch "$state_dir/$name"; "$here/notify.sh" "не работает: $msg"; }
  fi
}

check api   "API (вход, база)"            curl -fsS -m 10 "https://api.${DOMAIN}/auth/v1/health" -H "apikey: ${SUPABASE_ANON_KEY}"
check web   "веб-панель app.${DOMAIN}"     curl -fsS -m 10 -o /dev/null "https://app.${DOMAIN}/"
check tiles "карты tiles.${DOMAIN}"       curl -fsS -m 10 -o /dev/null "https://tiles.${DOMAIN}/health"
check disk  "место на диске < ${DISK_ALERT_PERCENT:-85}%" \
  bash -c "(( \$(df --output=pcent / | tail -1 | tr -dc 0-9) < ${DISK_ALERT_PERCENT:-85} ))"
check containers "все контейнеры Supabase запущены" \
  bash -c "! docker ps -a --format '{{.Names}} {{.Status}}' | grep -E 'Restarting|\\(unhealthy\\)|Exited \\([1-9]' | grep -q ."
# (one-shot init containers end with "Exited (0)" and are fine; a crash, a restart loop or a failed health check is not)
# timers of the business logic (bookings, offers) run in pg_cron: a failed run in the last hour is an alert
check cron  "таймеры в базе (pg_cron)" \
  bash -c "[[ \$(psql '$DB_URL' -Atc \"select count(*) from cron.job_run_details where status = 'failed' and start_time > now() - interval '1 hour'\") == 0 ]]"
# pushes: notifications older than 10 min that never reached FCM although the user has a token
check push  "пуш-уведомления (FCM)" \
  bash -c "[[ \$(psql '$DB_URL' -Atc \"select count(*) from public.notifications n where n.push_sent_at is null and n.created_at between now() - interval '2 hours' and now() - interval '10 minutes' and exists (select 1 from public.device_tokens t where t.user_id = n.user_id)\") -lt 5 ]]"
