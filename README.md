# Avtovoz — MVP платформы перевозки автомобилей автовозами

Три роли: **водитель** (iOS/Android), **клиент** (iOS/Android/Web), **диспетчер/администратор** (Web + мобильное).
Как вести разработку (правила, команды, процесс веток и PR): [`CLAUDE.md`](CLAUDE.md) · карта проекта: [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md)
ТЗ: [`docs/TZ.md`](docs/TZ.md) · статус и решения: [`docs/STATUS.md`](docs/STATUS.md) · деплой: [`infra/README.md`](infra/README.md) · сторы: [`docs/STORE_RELEASE.md`](docs/STORE_RELEASE.md)

## Архитектура

| Слой | Технология | Где |
|---|---|---|
| Приложение | Flutter 3.50 (один код: iOS, Android, Web), Riverpod, go_router, 4 языка RU/KZ/EN/FA + RTL | `app/` |
| Бизнес-логика | PostgreSQL: RLS по ролям + RPC-функции (очередь, залоги, 72 ч, резерв, распределение, статусы, выплаты), таймеры в `pg_cron` | `supabase/migrations/` |
| Бэкенд | Supabase self-hosted (Auth по SMS, PostgREST, Realtime, Storage) на сервере в РК | `infra/` |
| Вход | Водители: телефон + SMS-код. Клиенты и сотрудники: email + пароль, только по приглашению (письмо с кодом) | `supabase/migrations/…auth_by_role.sql`, `functions/invite-user` |
| Интеграции | Edge Functions: `send-sms` (Mobizon / SMSC.kz), `push` (FCM v1), `invite-user` (письмо с кодом) | `supabase/functions/` |
| Карты | OpenStreetMap-тайлы со своего сервера (tileserver-gl), `flutter_map` | `infra/` |

Ключевые свойства:
- **Офлайн у водителя.** GPS-точки, статусы, отметки границ и видео копятся в SQLite и уходят пачками, когда появляется связь. Видео всегда отправляется раньше статуса, который его требует.
- **Права доступа в БД.** Клиент видит только свои заказы, водитель — только авто своего рейса, документы водителей видит только диспетчер. Правила одинаковы для всех платформ и покрыты тестами.
- **Без зависимостей от Google.** Нет CDN, Google Maps и Firebase на вебе. Сделано из-за санкционных ограничений Ирана.

## Быстрый старт (локально)

Подробная пошаговая инструкция: [`docs/RUN_LOCAL.md`](docs/RUN_LOCAL.md).

```bash
npm ci                                   # Supabase CLI, deno, supabase-js
npx supabase start                       # Docker: Postgres + Auth + Storage + Realtime + Functions
                                         # (в сетях без ghcr.io: SUPABASE_INTERNAL_IMAGE_REGISTRY=docker.io)
./scripts/test-db.sh                     # 181 pgTAP-тест бизнес-правил
node e2e/scenario.mjs                    # сквозной сценарий через API + демо-данные

cd app
flutter pub get
flutter run -d chrome --dart-define-from-file=env/local.json        # веб: диспетчер/клиент
flutter run -d <android-device> --dart-define-from-file=env/local.json  # (для телефона заменить 127.0.0.1 на IP машины)
```

Вход: клиент и сотрудники — email и пароль `Demo12345`, водители — телефон и SMS-код `123456` (таблица в `docs/STATUS.md`). Письма с кодом локально смотреть в Mailpit: http://127.0.0.1:54324.

## Структура

```
app/                    Flutter-приложение
  lib/core/             конфиг, сессия и роутинг по ролям, ошибки, форматирование, storage, push
  lib/features/driver/  регистрация, лента заказов, запись/чек/резерв, рейс, видео, офлайн-синхронизация
  lib/features/client/  заказы, живая карта, рейс, приёмка/спор
  lib/features/staff/   сводка, водители, клиенты, заказы (Excel, очередь, рейсы), мониторинг, споры, финансы, отчёты PDF, админка, журнал
  l10n/strings.csv      все тексты интерфейса на 4 языках (единый файл для переводчика)
supabase/
  migrations/           схема, RLS, логика, RPC, storage
  tests/database/       pgTAP-тесты
  functions/            send-sms, push (+ notifications.json — тексты уведомлений)
  seed.sql              справочники + демо-аккаунты
e2e/                    API-сценарий и UI-тест (Playwright)
infra/                  Caddy, тайлы, бэкапы, очистка видео, инструкция деплоя
scripts/                test-db.sh, sync-i18n.sh
```

## Переводы

`app/l10n/strings.csv` открывается в Excel или Google Sheets. После правки запустить `./scripts/sync-i18n.sh`. Скрипт проверит, что плейсхолдеры `{n}` совпадают во всех языках.
