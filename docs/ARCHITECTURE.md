# Карта проекта KVIN

Обзор для нового разработчика и для ИИ-агента: из чего состоит KVIN, с какими внешними системами
он говорит, как проходят данные, как собрать, проверить, задеплоить и выпустить приложение.
Правила бизнес-логики — в [CLAUDE.md](../CLAUDE.md) и [TZ.md](TZ.md); статус и решения — в
[STATUS.md](STATUS.md); здесь карта и ссылки на них. Машиночитаемая версия этого графа —
[knowledge-graph.json](knowledge-graph.json) (узлы и связи с путями к файлам).

Секретов здесь нет и быть не должно: только имена переменных окружения и где они задаются.

## 1. Одним абзацем

KVIN (рабочее название «Автовоз») — платформа перевозки автомобилей и других грузов по маршрутам
вроде Хоргос → Мешхед. Одно приложение **Flutter** (iOS, Android, Web) обслуживает три роли:
водителя, клиента и диспетчера (веб-панель). Бэкенд — **self-hosted Supabase**: почти вся логика
в **PostgreSQL** (RLS, RPC, `pg_cron`), вход по SMS для водителей и по почте для клиентов и
сотрудников, файлы рейса в Storage, уведомления через Edge Functions. По ТЗ п. 9.5 всё живёт на
**VPS в Казахстане** (Docker: Supabase + Caddy + tileserver-gl с картами OpenStreetMap). На вебе
нет Google, CDN и Firebase — из-за ограничений в Иране.

## 2. Граф системы

```mermaid
flowchart LR
  subgraph clients["Клиенты"]
    driver["Водитель<br/>iOS / Android<br/>app/lib/features/driver"]
    client["Клиент<br/>iOS / Android / Web<br/>app/lib/features/client"]
    staff["Диспетчер / админ<br/>Web (и мобильное)<br/>app/lib/features/staff"]
  end
  subgraph vps["VPS в Казахстане · infra/"]
    caddy["Caddy<br/>HTTPS: api. / app. / tiles."]
    web[("Flutter web<br/>статикой, CanvasKit локально")]
    subgraph supa["Supabase self-hosted"]
      kong["Kong"]
      auth["Auth<br/>пароли, письма с кодом"]
      rest["PostgREST<br/>RPC + views"]
      rt["Realtime<br/>живая карта"]
      storage[("Storage<br/>видео, фото накладных,<br/>документы")]
      fn["Edge Functions<br/>push · invite-user ·<br/>driver-account · delete-account<br/>(send-sms не подключён)"]
      pg[("PostgreSQL<br/>RLS, RPC, pg_cron<br/>supabase/migrations")]
    end
    tiles["tileserver-gl<br/>OSM-выгрузка"]
    backup["infra/scripts: backup.sh (restic, шифрованный)<br/>restore_check.sh · healthcheck.sh<br/>purge_old_media.mjs (12 мес) · purge_orphans.mjs"]
  end
  subgraph ext["Внешние сервисы"]
    sms["Mobizon / SMSC.kz<br/>SMS-коды (пока не используются)"]
    tg["Telegram Bot API<br/>оповещения админу"]
    fcm["FCM v1 → APNs<br/>push"]
    smtp["SMTP<br/>письма с кодом"]
  end
  subgraph delivery["Сборка и выпуск"]
    git["git: ветка → PR → main"]
    ci["GitHub Actions CI<br/>Backend · App ·<br/>Web build · Browser tests"]
    stores["App Store / Google Play<br/>(TestFlight)"]
  end
  driver -->|HTTPS| caddy
  client -->|HTTPS| caddy
  staff -->|HTTPS| caddy
  caddy --> web
  caddy --> kong --> auth & rest & rt & storage & fn
  caddy --> tiles
  rest --> pg
  rt --> pg
  auth -->|"send-sms hook"| fn --> sms
  auth --> smtp
  pg -->|"pg_net: события"| fn --> fcm --> driver
  backup --> pg
  backup --> storage
  backup -->|"сбой, диск, бэкап"| tg
  git --> ci
  ci -->|"зелёный main, вручную по infra/README.md"| vps
  git -->|"flutter build ipa / appbundle, вручную"| stores --> driver
```

## 3. Компоненты

| Компонент | Где | Что делает |
|---|---|---|
| Приложение Flutter | `app/` | Один код для трёх ролей; роль определяет оболочку (`core/router.dart`) |
| Водитель | `app/lib/features/driver/` | Вход по телефону и паролю от диспетчера, профиль и 6 документов, лента, бронь/чек/резерв, рейс, видео и накладные, офлайн-очередь SQLite |
| Клиент | `app/lib/features/client/` | Заказы, живая карта, рейс, приёмка и спор |
| Диспетчер | `app/lib/features/staff/` | Сводка, «Входящие», водители (создание аккаунта и сброс пароля), клиенты, заказы (Excel, очередь, план по машинам), мониторинг, споры, финансы, PDF, админка, журнал, удаление аккаунтов |
| Схема и логика | `supabase/migrations/` | Таблицы, RLS, RPC, триггеры, `pg_cron`-таймеры |
| Отслеживание и границы | `supabase/migrations/20261214000100_tracking.sql`, [TRACKING_DESIGN.md](TRACKING_DESIGN.md) | Справочник КПП, маршрут заказа как список КПП, автоотметка границ по GPS, время на границе, ближайший город, стадии для клиента, срок прибытия, аналитика, ссылка-трекинг `/t/:token` без входа |
| Тесты БД | `supabase/tests/database/` | pgTAP по правилам BR-n |
| Edge Functions | `supabase/functions/` | `push` (+ `_shared/notifications.json`), `invite-user`, `driver-account` (диспетчер создаёт водителя и сбрасывает пароль), `delete-account`, `send-sms` (не подключён); общий `_shared/cors.ts` (`ALLOWED_ORIGINS`) |
| Сквозные тесты | `e2e/` | `scenario.mjs` (API, раздел 5 ТЗ), `ui_smoke.cjs` (Playwright по веб-сборке), демо-данные |
| Инфраструктура | `infra/` | Caddy (только пути API, заголовки, CSP), закрытые порты Supabase, tileserver, бэкап restic и проверка восстановления, оповещения, очистка медиа и осиротевших файлов, инструкция деплоя |
| Переводы | `app/l10n/strings.csv` | Все тексты на RU/KZ/EN/FA в одном файле |

## 4. Внешние системы

| Система | Зачем | Переменные |
|---|---|---|
| VPS в РК | Прод: Supabase, веб, тайлы (ТЗ 9.5) | `DOMAIN`, `ACME_EMAIL` (Caddy) |
| Mobizon / SMSC.kz | SMS-коды водителям (пока не используются: вход по паролю) | `SMS_PROVIDER`, `MOBIZON_API_KEY`, `MOBIZON_API_DOMAIN`, `MOBIZON_FROM`, `SMSC_LOGIN`, `SMSC_PASSWORD`, `SMSC_SENDER`, `SMS_TEMPLATE`, `SEND_SMS_HOOK_SECRET` |
| FCM v1 (+ APNs) | Push водителям и клиентам | `FCM_SERVICE_ACCOUNT`, `PUSH_WEBHOOK_SECRET` |
| Telegram Bot API | Оповещения админу: сервис недоступен, диск, бэкап, ошибки `pg_cron`, очередь пушей | `TELEGRAM_BOT_TOKEN`, `TELEGRAM_CHAT_ID` (`infra/.env`) |
| restic-репозиторий в РК | Зашифрованные бэкапы БД и Storage | `RESTIC_REPOSITORY`, `RESTIC_PASSWORD` (`infra/.env`) |
| Браузерные клиенты Edge Functions | Разрешённые источники CORS | `ALLOWED_ORIGINS` |
| SMTP | Письма с кодом клиентам и сотрудникам | настройки Auth в `infra/README.md` §2a |
| OpenStreetMap (свой tileserver) | Карты без Google | `TILE_URL`, `TILE_ATTRIBUTION` (dart-define) |
| App Store / Google Play | Выпуск приложения | аккаунты заказчика, `docs/STORE_RELEASE.md` |

Приложение получает `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `TILE_URL`, `TILE_ATTRIBUTION`,
`WEB_APP_URL` через `--dart-define-from-file=env/<среда>.json`.

## 5. Потоки данных

### Рейс водителя

```mermaid
sequenceDiagram
  participant D as Водитель (приложение)
  participant Q as Офлайн-очередь SQLite
  participant S as Storage
  participant DB as PostgreSQL (RPC)
  participant C as Клиент
  D->>DB: driver_book (бронь 30 мин)
  D->>S: чек оплаты залога
  DB-->>D: место в очереди / резерв 3 ч
  D->>Q: GPS (90 с / 500 м), границы, статусы, видео и накладные
  Q->>S: файл (всегда раньше статуса)
  Q->>DB: статус «Погружен» / «Выгружен» (проверка BR-26)
  DB-->>C: Realtime: карта, статус, телефон водителя с «Прибыл»
  C->>DB: приёмка или спор
  DB->>DB: выплата = ставка + залог − удержание
```

### Остальные потоки

- **Заказ:** диспетчер создаёт заказ (Авто / Другой груз) или импортирует из Excel → публикация →
  push подходящим водителям (`push`) → очередь → распределение (8+2 или `planned_qty`).
- **Вход:** водитель → телефон и пароль; аккаунт и временный пароль создаёт диспетчер (`driver-account`),
  при первом входе водитель задаёт свой; клиент и сотрудник → приглашение письмом с кодом (`invite-user`).
- **Оповещения:** `pg_cron` `avtovoz-alerts` (10 мин, `app.trip_alerts`) → пуши «нет GPS», «стоит», «не выехал»
  владельцу заказа (и клиенту о стоянке); всё ждущее диспетчера собрано в «Входящих» (`staff_inbox`).
- **Удаление аккаунта:** `request_account_deletion` → блокировка входа → экран «Удаление аккаунтов».
- **Отчёт рейса:** PDF с векторной схемой трека и QR-кодом на страницу рейса.
- **Границы:** `ingest_locations` сохраняет точки и сразу проверяет их по справочнику КПП
  (`checkpoints`): точка в радиусе КПП → `border_crossings` (машина на КПП, пуш водителю
  `border_near`, клиенту `trip_at_border`); точка дальше радиуса × 1,5 → КПП пройден, событие
  `border` в `trip_events`, пуш `trip_border`. Отметка водителя (`driver_log_border`) закрывает то же
  пересечение, второй записи нет. Настройка `border_autodetect`.
- **Где сейчас и маршрут:** `trip_route` / `order_route` отдают схему (погрузка — КПП — выгрузка),
  позицию, ближайший город (`cities`), «нет связи» (`alert_no_gps_hours`) и срок прибытия
  (`app.trip_eta`, только при `trip_eta_enabled` ≠ 0). Диспетчер задаёт маршрут
  `staff_set_order_route`, админ правит КПП `staff_upsert_checkpoint`.
- **Ссылка-трекинг:** клиент или диспетчер создаёт ссылку (`create_tracking_link`), страница
  `/t/:token` читает `public_tracking` без входа (роль `anon`): маршрут, машины, границы, трек;
  без денег, телефонов, имён, документов и медиа; ссылку можно отозвать.

## 6. Роли

| Роль | Видит | Не видит |
|---|---|---|
| Водитель | Подходящие его кузову заказы, свой рейс | Чужие рейсы, залог других, ставки при `prices_enabled = false` |
| Клиент | Свои заказы, рейсы, карту, имя и телефон водителя (с настройки) | Залог, документы водителей, чужие заказы |
| Диспетчер | Всё по заказам, водителям, спорам, финансам | — |
| Администратор | + справочники (кузова, документы, КПП), настройки, сотрудники | — |
| Без входа (по ссылке) | Номер заказа, маршрут, машины (номер, статус, позиция, границы), трек | Деньги, залог, телефоны, имена, документы, медиа |

## 7. Где что лежит

```
app/lib/core/        конфиг, сессия и роутинг, ошибки, формат, storage, push, тема KVIN
app/lib/features/    auth, driver, client, staff, common
app/l10n/            strings.csv → gen_l10n
supabase/migrations/ схема, RLS, логика, RPC, storage, мультигруз, R-2…R-5, «кто первый», отслеживание и КПП
supabase/tests/      pgTAP
supabase/functions/  Edge Functions
e2e/                 API-сценарий, UI-тест, демо
infra/               прод на VPS в РК
docs/                ТЗ, статус, дизайн, запуск, сторы, эта карта
.claude/skills/      скиллы для дизайна, анимаций, iOS и разбора задач (grill-me)
```

## 8. Как работать

### Локально

Пошагово — [RUN_LOCAL.md](RUN_LOCAL.md). Коротко: `npm ci && npx supabase start`, затем
`node e2e/scenario.mjs` или `./scripts/demo.sh`, затем `cd app && flutter run
--dart-define-from-file=env/local.json`.

### Проверки (как в CI)

```bash
./scripts/check-migrations.sh && ./scripts/test-db.sh && node e2e/scenario.mjs
(cd supabase/functions && npx deno check */index.ts && npx deno test -A _shared/render_test.ts)
cd app && python3 tool/gen_l10n.py && flutter gen-l10n && flutter analyze && flutter test
flutter build web --release --no-web-resources-cdn --dart-define-from-file=env/local.json
node ../e2e/ui_smoke.cjs        # с веб-сборкой на :8080
```

### Путь изменения до пользователей

```mermaid
flowchart LR
  br["ветка + PR в main"] --> ci["CI: 4 задачи зелёные"] --> merge["merge в main"]
  merge --> dep["Деплой на VPS (пока вручную):<br/>бэкап → git pull → supabase db push<br/>→ веб-сборка в /srv/web"]
  merge --> q{"изменилось<br/>приложение?"}
  q -- "только веб" --> dep
  q -- "iOS / Android" --> build["вручную: flutter build ipa / appbundle<br/>→ TestFlight / Play"]
```

- **База и веб** выкатываются по [infra/README.md](../infra/README.md). Миграции обязаны
  объявлять `backward_compatible`: старые сборки приложения живут на телефонах неделями.
- **Мобильное приложение** выпускается вручную ([STORE_RELEASE.md](STORE_RELEASE.md)).

## 9. Подводные камни

- Flutter 3.50, Riverpod 3, go_router 18, Xcode 27 новее обучающих данных моделей: читайте
  исходники пакетов и [app/AGENTS.md](../app/AGENTS.md), а не память.
- Веб собирается только с `--no-web-resources-cdn`, иначе не открывается в Иране.
- Новый код ошибки из БД без строки в `strings.csv` валит `flutter test`.
- Статус рейса нельзя отправлять мимо офлайн-очереди: файл должен уйти раньше статуса.
- Телефон +7 — ровно 11 цифр; опечатка создаёт новый аккаунт.
- Данные пользователей — только на сервере в РК; не предлагать облака вне Казахстана.
- Камера, фоновый GPS и push проверяются только на реальном телефоне; симулятор не показывает.
