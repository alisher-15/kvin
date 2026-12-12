# Развёртывание в продакшене (сервер в Казахстане)

Требование ТЗ 9.5: данные хранятся на сервере в РК. Используется self-hosted Supabase (Docker) + Caddy (TLS) + свой сервер тайлов карт.

```
                ┌──────────── VPS в РК (Ubuntu 24.04, 4 vCPU / 8 ГБ / 200 ГБ SSD) ────────────┐
 iOS/Android ──►│ api.<домен>   Caddy ─► Kong ─► Auth · PostgREST · Realtime · Storage · Functions │
 Web (Flutter)─►│ app.<домен>   Caddy ─► статический Flutter web (CanvasKit локально)              │
 Карты ────────►│ tiles.<домен> Caddy ─► tileserver-gl (OpenStreetMap extract)                     │
                │ Postgres 17 + pg_cron + pg_net │ Edge Functions: driver-account, invite-user, push │
                └────────────────────────────────────────────────────────────────────────────────┘
          Push: FCM (Android) + APNs через FCM (iOS)      Бэкап: restic на второй сервер в РК
```

## 1. Сервер

1. Арендовать VPS у провайдера в РК (PS Cloud, Hoster.kz и т.п.). Снаружи открыты только 22 (SSH по ключу, без пароля), 80 и 443: `ufw default deny incoming && ufw allow 22,80,443/tcp && ufw enable`. Docker публикует порты мимо ufw, поэтому порты Supabase дополнительно привязаны к 127.0.0.1 (раздел 2, `docker-compose.supabase-ports.yml`).
2. Установить Docker Engine + compose plugin (2.24+), `git`, `postgresql-client`, `node` 22, `restic`.
3. DNS: `api.`, `app.`, `tiles.` → IP сервера.

## 2. Supabase (официальный docker-стек)

```bash
git clone --depth 1 https://github.com/supabase/supabase /opt/supabase-src
cp -r /opt/supabase-src/docker /opt/supabase && cd /opt/supabase
cp .env.example .env   # заполнить секреты: POSTGRES_PASSWORD, JWT_SECRET, ANON_KEY, SERVICE_ROLE_KEY, DASHBOARD_PASSWORD
                       # (DASHBOARD_PASSWORD — длинный случайный: openssl rand -base64 24)
```

В `.env` дополнительно:

| Переменная | Значение |
|---|---|
| `SITE_URL` / `API_EXTERNAL_URL` | `https://app.<домен>` / `https://api.<домен>` |
| `ENABLE_PHONE_SIGNUP` | `false`: водители входят по номеру и паролю, аккаунт создаёт диспетчер (функция `driver-account`); SMS не отправляются |
| `ENABLE_EMAIL_SIGNUP` / `ENABLE_EMAIL_AUTOCONFIRM` | `true` / `false` (клиенты и сотрудники; самостоятельную регистрацию по email блокирует триггер БД) |
| `SMTP_HOST`, `SMTP_PORT`, `SMTP_USER`, `SMTP_PASS` | SMTP корпоративной почты (см. раздел «Почта») |
| `SMTP_ADMIN_EMAIL` / `SMTP_SENDER_NAME` | `noreply@<домен>` / `Avtovoz` |
| `GOTRUE_MAILER_TEMPLATES_RECOVERY` | `https://app.<домен>/email/login_code.html` (копия `supabase/templates/login_code.html` в `infra/web/email/`) |
| `GOTRUE_MAILER_SUBJECTS_RECOVERY` | `Avtovoz: код входа / login code` |
| `GOTRUE_PASSWORD_MIN_LENGTH` | `8` |
| `GOTRUE_MAILER_SECURE_EMAIL_CHANGE_ENABLED` | `true` (смена e-mail подтверждается письмом; вместе с `ENABLE_EMAIL_AUTOCONFIRM=false` никто не сменит свой адрес на логин водителя `…@drivers.kvin.invalid`) |
| `GOTRUE_HOOK_SEND_SMS_ENABLED` | `false` (вход по SMS не используется; функция `send-sms` остаётся на будущее) |
| `GOTRUE_SMS_TEST_OTP` | **не задавать**: это тестовые номера с постоянным кодом, только для локального стенда |

Переменные GoTrue добавляются в секцию `auth.environment` файла `docker-compose.yml`.

Edge Functions: скопировать `supabase/functions/*` этого репозитория в `volumes/functions/` и задать переменные сервиса `functions`:

| Переменная | Назначение |
|---|---|
| `ALLOWED_ORIGINS` | `https://app.<домен>`: функции отвечают браузеру только с этого адреса (CORS; мобильным приложениям не мешает) |
| `PUSH_WEBHOOK_SECRET` | случайная строка (та же — в `app.config`, см. ниже) |
| `FCM_SERVICE_ACCOUNT` | JSON сервисного аккаунта Firebase (роль «Firebase Cloud Messaging API Admin») |

В `volumes/functions/main/index.ts` (роутер self-hosted) отключить проверку JWT для `push` (и `send-sms`, если его включат): у них своя проверка секретом.

Порты Supabase только на 127.0.0.1 (Caddy ходит к Kong по docker-сети):

```bash
docker compose -f docker-compose.yml -f /opt/avtovoz/infra/docker-compose.supabase-ports.yml up -d
ss -tlnp | grep -E ':(5432|6543|8000|8443|4000) '   # везде 127.0.0.1, нигде 0.0.0.0
```

## 2b. Studio (панель базы)

Caddy пропускает на `api.<домен>` только пути API (`/auth/v1`, `/rest/v1`, `/realtime/v1`, `/storage/v1`, `/functions/v1`), Studio снаружи не открывается. Чтобы зайти в Studio, на своём компьютере:

```bash
ssh -L 8000:127.0.0.1:8000 <пользователь>@<сервер>
# затем http://127.0.0.1:8000 в браузере, логин и DASHBOARD_PASSWORD из .env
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

Edge Functions `invite-user`, `driver-account` и `delete-account` не имеют внешних зависимостей (только `fetch`), поэтому стартуют даже без доступа к npm. Функции `push` при первом запуске нужен доступ к `registry.npmjs.org` (версия supabase-js закреплена).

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
| `infra/scripts/backup.sh` — дамп БД + файлы Storage в зашифрованный инкрементальный репозиторий restic на втором сервере в РК (14 дневных, 8 недельных, 12 месячных копий), выборочная проверка, оповещение о месте на диске | ежедневно 02:20 |
| `infra/scripts/restore_check.sh` — пробное восстановление последней копии во временную базу, итог в Telegram | 2-го числа 05:00 |
| `infra/scripts/healthcheck.sh` — API, веб, карты, диск, контейнеры, таймеры pg_cron, пуши; оповещение в Telegram | каждые 5 минут |
| `node infra/scripts/purge_orphans.mjs` — удаление файлов рейса, которые загрузили, но не зарегистрировали (старше 48 ч) | ежедневно 03:50 |
| `node infra/scripts/purge_old_media.mjs` — удаление видео старше `video_retention_months` | 1-го числа 03:40 |
| Обновление образов Supabase (`docker compose pull && up -d`) — после чтения changelog | вручную, раз в месяц |

Первый запуск бэкапа: на втором сервере пользователь `backup` с доступом только по ключу; на основном `openssl rand -base64 32 > /root/.avtovoz-restic-key && chmod 600 /root/.avtovoz-restic-key`, `restic init` (переменные из `infra/.env`). Копию ключа хранить вне серверов: без неё бэкап не прочитать. Старые копии удаляет только `restic forget` по правилу хранения, поэтому файл, удалённый на основном сервере, остаётся в прошлых копиях.

Восстановление: `restic snapshots`, затем `restic dump latest db.dump --tag db | pg_restore --clean --no-owner -d "$DB_URL"` и `restic restore latest --tag storage --target /` (файлы вернутся в `STORAGE_DIR`).

Оповещения: создать бота в Telegram через @BotFather, добавить его в чат дежурных, указать `TELEGRAM_BOT_TOKEN` и `TELEGRAM_CHAT_ID` в `infra/.env`. Из сервера уходит только текст оповещения, без данных пользователей. Сбор ошибок приложения (self-hosted GlitchTip, совместим с Sentry) — следующий шаг, когда будет второй сервер или запас памяти.

## 7. Проверка после развёртывания

1. Диспетчер добавляет водителя («Водители» → «Добавить водителя»), водитель входит по номеру и временному паролю и сразу задаёт свой.
2. `select * from cron.job;` — два задания `avtovoz-tick`, `avtovoz-daily`.
3. Push: создать уведомление (например, опубликовать заказ). В логах функции `push` будет `sent: N`.
4. `https://app.<домен>` открывается без обращений к `gstatic.com` (DevTools → Network).
5. Безопасность (чек-лист перед открытием водителям):
   - `ss -tlnp` и внешнее сканирование `nmap -Pn -p 1-65535 <ip>`: снаружи только 22, 80, 443;
   - `https://api.<домен>/` и `https://api.<домен>/project/default` отвечают 404 (Studio закрыта);
   - в `.env` Supabase нет `GOTRUE_SMS_TEST_OTP`, `ENABLE_PHONE_SIGNUP=false`, `DASHBOARD_PASSWORD` длинный;
   - `curl -sI https://app.<домен>` показывает `Strict-Transport-Security`, `Content-Security-Policy`, `X-Frame-Options: DENY`; в консоли браузера на панели диспетчера нет ошибок CSP;
   - у функций задан `ALLOWED_ORIGINS`;
   - `restic snapshots` показывает вчерашнюю копию, а `restore_check.sh` прошёл;
   - тестовое оповещение: `infra/scripts/notify.sh "проверка"` пришло в Telegram.
