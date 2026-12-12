#!/usr/bin/env bash
# Sends one line to the ops Telegram chat (review S-10). Silent when TELEGRAM_BOT_TOKEN is not set.
#   notify.sh "Диск заполнен на 91%"
# Env (infra/.env): TELEGRAM_BOT_TOKEN, TELEGRAM_CHAT_ID. Telegram is reachable from Kazakhstan; only the alert
# text leaves the server, never user data.
set -uo pipefail
[[ -z "${TELEGRAM_BOT_TOKEN:-}" || -z "${TELEGRAM_CHAT_ID:-}" ]] && exit 0
curl -fsS -m 15 "https://api.telegram.org/bot${TELEGRAM_BOT_TOKEN}/sendMessage" \
  --data-urlencode "chat_id=${TELEGRAM_CHAT_ID}" \
  --data-urlencode "text=KVIN $(hostname): $*" >/dev/null || echo "$(date -Is) telegram alert failed: $*" >&2
