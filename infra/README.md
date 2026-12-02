# Развёртывание в продакшене (сервер в Казахстане)

Требование ТЗ 9.5: данные хранятся на сервере в РК. Используется self-hosted Supabase (Docker) + Caddy (TLS) + свой сервер тайлов карт.

```
                ┌──────────── VPS в РК (Ubuntu 24.04, 4 vCPU / 8 ГБ / 200 ГБ SSD) ────────────┐
 iOS/Android ──►│ api.<домен>   Caddy ─► Kong ─► Auth (SMS hook) · PostgREST · Realtime · Storage │
 Web (Flutter)─►│ app.<домен>   Caddy ─► статический Flutter web (CanvasKit локально)              │
 Карты ────────►│ tiles.<домен> Caddy ─► tileserver-gl (OpenStreetMap extract)                     │
                │ Postgres 17 + pg_cron + pg_net │ Edge Functions: send-sms, push                    │
                └────────────────────────────────────────────────────────────────────────────────┘
                     SMS: Mobizon / SMSC.kz           Push: FCM (Android) + APNs через FCM (iOS)
```

## 1. Сервер

1. Арендовать VPS у провайдера в РК (PS Cloud, Hoster.kz и т.п.). Открыть порты 80/443, SSH по ключу.
2. Установить Docker Engine + compose plugin, `git`, `postgresql-client`, `node` 22.
3. DNS: `api.`, `app.`, `tiles.` → IP сервера.

## 2. Supabase (официальный docker-стек)

```bash
git clone --depth 1 https://github.com/supabase/supabase /opt/supabase-src
cp -r /opt/supabase-src/docker /opt/supabase && cd /opt/supabase
cp .env.example .env   # заполнить секреты: POSTGRES_PASSWORD, JWT_SECRET, ANON_KEY, SERVICE_ROLE_KEY, DASHBOARD_PASSWORD
```

В `.env` дополнительно:

| Переменная | Значение |
|---|---|
| `SITE_URL` / `API_EXTERNAL_URL` | `https://app.<домен>` / `https://api.<домен>` |
| `ENABLE_PHONE_SIGNUP` / `ENABLE_PHONE_AUTOCONFIRM` | `true` / `false` (водители, SMS) |
| `ENABLE_EMAIL_SIGNUP` / `ENABLE_EMAIL_AUTOCONFIRM` | `true` / `false` (клиенты и сотрудники; самостоятельную регистрацию по email блокирует триггер БД) |
| `SMTP_HOST`, `SMTP_PORT`, `SMTP_USER`, `SMTP_PASS` | SMTP корпоративной почты (см. раздел «Почта») |
| `SMTP_ADMIN_EMAIL` / `SMTP_SENDER_NAME` | `noreply@<домен>` / `Avtovoz` |
| `GOTRUE_MAILER_TEMPLATES_RECOVERY` | `https://app.<домен>/email/login_code.html` (копия `supabase/templates/login_code.html` в `infra/web/email/`) |
| `GOTRUE_MAILER_SUBJECTS_RECOVERY` | `Avtovoz: код входа / login code` |
| `GOTRUE_PASSWORD_MIN_LENGTH` | `8` |
| `GOTRUE_HOOK_SEND_SMS_ENABLED` | `true` |
| `GOTRUE_HOOK_SEND_SMS_URI` | `http://functions:9000/send-sms` |
| `GOTRUE_HOOK_SEND_SMS_SECRETS` | `v1,whsec_<base64-секрет>` (тот же — в `SEND_SMS_HOOK_SECRET` функции) |
| `GOTRUE_SMS_OTP_EXP` / `GOTRUE_SMS_MAX_FREQUENCY` | `300` / `60s` |

Переменные GoTrue добавляются в секцию `auth.environment` файла `docker-compose.yml`.

Edge Functions: скопировать `supabase/functions/*` этого репозитория в `volumes/functions/` и задать переменные сервиса `functions`:

| Переменная | Назначение |
|---|---|
| `SEND_SMS_HOOK_SECRET` | секрет хука (см. выше) |
| `SMS_PROVIDER` | `mobizon` или `smsc` (`log` — только для отладки) |
| `MOBIZON_API_KEY`, `MOBIZON_API_DOMAIN`, `MOBIZON_FROM` | ключ Mobizon (`api.mobizon.kz`), альфа-имя |
| `SMSC_LOGIN`, `SMSC_PASSWORD`, `SMSC_SENDER` | для SMSC.kz |
| `PUSH_WEBHOOK_SECRET` | случайная строка (та же — в `app.config`, см. ниже) |
| `FCM_SERVICE_ACCOUNT` | JSON сервисного аккаунта Firebase (роль «Firebase Cloud Messaging API Admin») |

В `volumes/functions/main/index.ts` (роутер self-hosted) отключить проверку JWT для `send-sms` и `push`: у них своя проверка секретом.

```bash
docker compose up -d
```

## 2a. Почта (письма с кодом для клиентов и сотрудников)

1. Создать корпоративную почту на домене компании: Google Workspace или Яндекс 360 (лучше доставляемость; почта у хостинга дешевле, но чаще попадает в спам). Завести ящик `noreply@<домен>` для отправки и `support@<домен>` для ответов.
2. В DNS домена настроить:
   - **SPF** — TXT-запись провайдера, например `v=spf1 include:_spf.google.com ~all`;
   - **DKIM** — ключ из админки почты;
   - **DMARC** — `_dmarc` TXT `v=DMARC1; p=quarantine; rua=mailto:support@<домен>`.
   Без этих записей письма с кодом будут уходить в спам, особенно на Gmail и Mail.ru.
3. SMTP-параметры ящика `noreply@` указать в `.env` Supabase (`SMTP_*`, см. таблицу выше). Для Google Workspace это пароль приложения, для Яндекс 360 — пароль приложения почты.
4. Объём — десятки писем в месяц (приглашения и сбросы пароля), лимитов корпоративного ящика хватает с запасом. Если появятся массовые рассылки, их подключают через отдельный сервис рассылок.

Edge Function `invite-user` не имеет внешних зависимостей (только `fetch`), поэтому стартует даже без доступа к npm. Функциям `push` и `send-sms` при первом запуске нужен доступ к `registry.npmjs.org`.

## 3. База данных

```bash
cd /opt/avtovoz            # этот репозиторий
export DB_URL="postgresql://postgres:<POSTGRES_PASSWORD>@127.0.0.1:5432/postgres"
npx supabase db push --db-url "$DB_URL"                  # миграции supabase/migrations
psql "$DB_URL" -f <(sed -n '1,/DEMO accounts/p' supabase/seed.sql)   # справочники без демо-аккаунтов
psql "$DB_URL" -c "select app.bootstrap_admin('admin@<домен>', 'Имя администратора');"
# создать пользователя-администратора (email подтверждён, без пароля), затем в приложении «Первый вход» -> код из письма -> пароль
curl -X POST https://api.<домен>/auth/v1/admin/users -H "apikey: $SERVICE_ROLE_KEY" -H "Authorization: Bearer $SERVICE_ROLE_KEY" \
  -H 'Content-Type: application/json' -d '{"email":"admin@<домен>","email_confirm":true}'
psql "$DB_URL" -c "insert into app.config values
  ('push_webhook_url', 'http://functions:9000/push'),
  ('push_webhook_secret', '<PUSH_WEBHOOK_SECRET>')
  on conflict (key) do update set value = excluded.value;"
```

Таймеры (бронь 30 мин, резерв 3 ч, сроки документов) работают через `pg_cron` — задания создаются миграцией, отдельный cron не нужен.

## 4. Карты (OpenStreetMap, без Google/Mapbox)

Google Maps и Mapbox не используются: из-за санкций они недоступны иранским пользователям.

```bash
mkdir -p infra/tiles && cd infra/tiles
# выгрузки Geofabrik: KZ, UZ, KG, TM, TJ, IR, AF, CN-Xinjiang при необходимости
for c in kazakhstan uzbekistan kyrgyzstan turkmenistan tajikistan iran; do
  wget https://download.geofabrik.de/asia/$c-latest.osm.pbf
done
# сборка mbtiles (OpenMapTiles-схема) — Planetiler, ~20-40 мин на этот регион
docker run --rm -v "$PWD":/data ghcr.io/onthegomap/planetiler:latest \
  --osm-path=/data/kazakhstan-latest.osm.pbf --output=/data/central-asia.mbtiles --download --force
```

Для нескольких стран: склеить выгрузки (`osmium merge *.pbf -o region.osm.pbf`) и подать `region.osm.pbf`. Приложение собирается с `TILE_URL=https://tiles.<домен>/styles/basic-preview/{z}/{x}/{y}.png`.

## 5. Веб-приложение и Caddy

```bash
cd app
flutter build web --release --no-web-resources-cdn --dart-define-from-file=env/prod.json
rsync -a build/web/ ../infra/web/
cd ../infra && cp .env.example .env   # DOMAIN, ACME_EMAIL
docker compose -f docker-compose.edge.yml --env-file .env up -d
```

`--no-web-resources-cdn` обязателен: без него Flutter грузит движок CanvasKit с `gstatic.com`, и в Иране, а также в закрытых сетях, веб-версия не откроется. Это проверено: в тестовой песочнице без этого флага приложение не стартовало.

## 6. Резервные копии и обслуживание

| Задача | Расписание (cron) |
|---|---|
| `infra/scripts/backup.sh` — дамп БД + файлы Storage, хранение 14 дней, копия на второй ресурс в РК | ежедневно 02:20 |
| `node infra/scripts/purge_old_media.mjs` — удаление видео старше `video_retention_months` | 1-го числа 03:40 |
| Обновление образов Supabase (`docker compose pull && up -d`) — после чтения changelog | вручную, раз в месяц |

Восстановление: `pg_restore --clean --no-owner -d "$DB_URL" db-<дата>.dump` и распаковка `storage-<дата>.tar.gz` в `volumes/storage`.

## 7. Проверка после развёртывания

1. Вход по реальному номеру: SMS пришло, код принимается.
2. `select * from cron.job;` — два задания `avtovoz-tick`, `avtovoz-daily`.
3. Push: создать уведомление (например, опубликовать заказ). В логах функции `push` будет `sent: N`.
4. `https://app.<домен>` открывается без обращений к `gstatic.com` (DevTools → Network).
