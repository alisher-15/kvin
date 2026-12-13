# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

KVIN (working name «Автовоз») is a freight platform for car carriers and other trucks on routes like Хоргос → Мешхед, with three roles: **driver** (iOS/Android), **client** (iOS/Android/Web) and **dispatcher/admin** (web panel, also on mobile). The app is one Flutter code base in `app/` (Riverpod, go_router, 4 languages RU/KZ/EN/FA with RTL). The backend is Supabase (Postgres + Auth + PostgREST + Realtime + Storage + Edge Functions) in `supabase/`, and nearly all business logic lives in Postgres: RLS per role, RPC functions and `pg_cron` timers. The README, the docs and the UI are in Russian; code and comments are in English. [docs/TZ.md](docs/TZ.md) is the customer's specification (BR-1…BR-34, sections 1–13). Read it before you change business logic. [docs/STATUS.md](docs/STATUS.md) is where we are against the TZ and the decisions still to confirm with the customer.

[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) is the map of the project: components, external services (VPS in Kazakhstan, SMS providers, FCM, mail, map tiles), data flows and the path of a change to users, with Mermaid diagrams; [docs/knowledge-graph.json](docs/knowledge-graph.json) is the same graph as nodes and edges with file paths. Update both when you add a component, an external service, an Edge Function or an env var.

## Commands

Backend (run from the repo root; needs Docker — OrbStack on the Mac):

```bash
npm ci                                   # Supabase CLI, deno, supabase-js
npx supabase start                       # Postgres + Auth + Storage + Realtime + Functions + Mailpit (:54324)
                                         # networks without ghcr.io: SUPABASE_INTERNAL_IMAGE_REGISTRY=docker.io
npx supabase db reset                    # re-apply all migrations + seed.sql on a clean DB
./scripts/test-db.sh                     # pgTAP business-rule tests (supabase/tests/database/)
./scripts/test-db.sh supabase/tests/database/07_r2_r5.test.sql   # one file
./scripts/check-migrations.sh            # every new migration declares backward_compatible (see below)
node e2e/scenario.mjs                    # end-to-end API scenario (TZ section 5); leaves demo data
./scripts/demo.sh                        # realistic demo data for the customer (docs/DEMO.md)
(cd supabase/functions && npx deno check */index.ts && npx deno test -A _shared/render_test.ts)
```

App (run from `app/`; see [app/AGENTS.md](app/AGENTS.md)):

```bash
flutter pub get
python3 tool/gen_l10n.py && flutter gen-l10n        # after any change to l10n/strings.csv
flutter analyze && flutter test
flutter run -d chrome --dart-define-from-file=env/local.json          # web: dispatcher / client
flutter run -d <iphone|simulator> --dart-define-from-file=env/local.json   # driver; on a phone replace 127.0.0.1 with the Mac's IP
flutter build web --release --no-web-resources-cdn --dart-define-from-file=env/local.json
```

Browser tests (Playwright against the web build, from the repo root, after `node e2e/scenario.mjs`):

```bash
(cd app && flutter build web --dart-define-from-file=env/local.json && python3 -m http.server 8080 -d build/web) &
node e2e/ui_smoke.cjs                    # dispatcher + client flows, Farsi/RTL, screenshots in e2e/screenshots
```

Translations: `app/l10n/strings.csv` is the single source (opens in Excel for the translator). After editing it run `./scripts/sync-i18n.sh`: it checks that `{n}` placeholders match in all 4 languages. Push texts are in `supabase/functions/_shared/notifications.json`.

Demo logins: dispatcher@avtovoz.demo / client@avtovoz.demo / admin@avtovoz.demo, password `Demo12345`; drivers +7 700 000 00 11…13 (car carriers), …21–25 (tents), …26 (reefer), password `Demo12345` (created by `e2e/scenario.mjs` / `scripts/demo.sh` through `functions/driver-account`). Login code e-mails locally: Mailpit http://127.0.0.1:54324. Full guide: [docs/RUN_LOCAL.md](docs/RUN_LOCAL.md).

## Flutter and packages

[app/AGENTS.md](app/AGENTS.md): Flutter 3.50 / Dart 3.14, Riverpod 3, go_router 18, supabase_flutter 2 and the iOS 27 / Xcode 27 toolchain are newer than your training data. Before writing code against them, read the installed package's source and changelog in `~/.pub-cache` (or `app/.dart_tool/package_config.json` for the path), not memory.

## Architecture

**Logic in the database.** The app never decides business rules by itself. Every state change is an RPC (`driver_*`, `client_*`, `staff_*` functions in `supabase/migrations/*_rpc.sql` and later migrations) that checks the role, locks rows and raises an error code (`RAISE EXCEPTION 'CODE'`, e.g. `ALREADY_ENGAGED`, `PRICES_DISABLED`, `DEDUCTION_TOO_LARGE`). The app maps codes to texts in 4 languages (`app/lib/core/errors.dart` + `strings.csv`); a new code needs a new string, or `flutter test` fails. Views (`v_orders`, `v_trips`) shape what each role may read. Timers (30 min booking, 3 h reserve, 72 h rule) are `pg_cron` jobs.

**Access (RLS).** A client sees only their own orders; a driver sees only the cars and cargo of their trip; drivers' documents are visible to staff only; the client reads the driver's name and phone only through `v_trips` (`app.trip_driver_phone`, from the status in setting `driver_phone_from_status`). Every new table gets RLS in the same migration and a test in `03_rls_isolation` or the feature's test file. Storage buckets follow the same rules (`*_storage_realtime.sql`).

**Login by role** (`*_auth_by_role.sql`, `20261213000100_driver_password_login.sql`, `functions/invite-user`, `functions/driver-account`). Drivers: phone + password. There is no self sign-up and no SMS to drivers (the customer's decision, Dec 2026: an internal project, SMS is too expensive): staff create the account in «Водители» → «Добавить водителя» (`driver-account` action `create`, login = phone, internal e-mail `<phone>@drivers.kvin.invalid`), get a 10-digit temporary password (expires after `driver_temp_password_hours`, 72 h) and reset it the same way; `profiles.must_change_password` sends the driver to «Новый пароль» on first sign-in. `functions/send-sms` stays for a later SMS login but is not wired. Clients and staff: email + password, by invitation only (a letter with a code, `supabase/templates/login_code.html`; this flow and its limits are unchanged on purpose). A +7 phone must have 11 digits, otherwise a typo creates a new account. FCM pushes stay (free).

**First come** (`20261211000100_first_come.sql`, customer's scenario since Dec 2026, setting `order_mode` = `first_come`, the default). Publishing pushes every suitable free driver; the first to take the order holds it 30 min for the deposit transfer and check (`driver_book` locks the order row, the second driver gets `NO_CAPACITY`); there is no reserve (`RESERVE_DISABLED`) and no 72 h rule. After the deposit is confirmed the driver sees the order's manager (`orders.manager_id`, default `clients.manager_id`, phone via `staff_set_phone`) in `driver_my_bookings`. Refusing after the check forfeits the deposit, pushes `driver_refused` to admins and the manager and `order_reopened` to free suitable drivers. The loading-time limit (`LOADING_PASSED`) only applies when `loading_time_lock` is on (default off). `order_mode` = `queue` brings back the old scenario below; keep both working and tested.

**Queue, deposits, reserve, distribution** (`*_logic.sql`, `order_mode` = `queue`). Booking holds a place for 30 min until the driver uploads a payment check; the queue is ordered by check time; reserve drivers get an offered place for 3 h; one active booking, reserve or trip per driver (BR-14, unique index; `bookings.on_trip` allows one more booking while on the road). Cars or cargo units are distributed automatically (8+2 per carrier, `planned_qty` for cargo); after the first manual move the order switches to manual distribution.

**Any cargo** ([docs/MULTICARGO_DESIGN.md](docs/MULTICARGO_DESIGN.md), migration `20261203000100_multicargo.sql`). An order is «Авто» (VINs) or «Другой груз» (unit `t`/`m3`/`pallet`/`truck`, weight, volume, ADR, temperature, allowed bodies). `body_types` decides the truck's required capacities and documents; `app.truck_fit_error` hides unsuitable orders and refuses booking (`BODY_NOT_ALLOWED`, `ADR_REQUIRED`).

**Trip and proof.** Statuses go forward only; «Погружен» and «Выгружен» need a video **and** 1–4 waybill/CMR photos (BR-26). The dispatcher can set a status by hand with a reason (A-11). `driver_add_media` registers only a file that is already in Storage under `{trip}/{loading|unloading}/`, with the right type and at least `media_min_video_bytes` / `media_min_photo_bytes` (size read from Storage, not from the app); uploads are allowed only in the status window and up to `trip_media_files_max`; orphan files are removed by `infra/scripts/purge_orphans.mjs`. GPS: points flagged `mck` (mock location) or jumping faster than `gps_max_speed_kmh` mark the trip `gps_suspect_at` for staff (`staff_clear_gps_suspect`).

**Alerts and inbox** (`20261213000300_review_ux.sql`). `pg_cron` job `avtovoz-alerts` (every 10 min, `app.trip_alerts`) pushes the order's owner once per episode: no GPS for `alert_no_gps_hours`, standing for `alert_standing_hours` (client too), not on the way `alert_not_departed_hours` before loading; the client gets `trip_driver_found`. `staff_inbox()` is one list of what waits for staff (receipts, documents, refusals, refunds, disputes, no GPS, suspicious GPS). Arrival time for the client is off until the customer decides (`trip_eta_enabled`); see Tracking and borders.

**Tracking and borders** ([docs/TRACKING_DESIGN.md](docs/TRACKING_DESIGN.md), migration `20261214000100_tracking.sql`). `checkpoints` is the КПП directory (approximate coordinates, to be checked with the customer; admin edits it via `staff_upsert_checkpoint`); an order's route is `orders.checkpoint_ids` (empty = picked by `app.order_route_checkpoints` from loading country, `transit_countries`, unloading country). `ingest_locations` runs the geofence on the points stored by that call: inside `radius_km` → open `border_crossings` row (pushes `border_near` to the driver, `trip_at_border` to the client), farther than radius × 1.5 → closed, one `border` event in `trip_events` with `checkpoint_id` and push `trip_border`. A driver mark (`driver_log_border`, old 5-argument call still works) or an event for the same country within 12 h is the same border: never a second event. Only checkpoints whose both countries are on the order's route count (a town near another border must not create a crossing); a checkpoint near the unloading place counts only once the truck is on its far side; open crossings close when the trip reaches `arrived` or later. ETA is cached in `trips.eta_cache` (written by `ingest_locations`, status and settings triggers), read via `app.eta_now`. `trip_route` / `order_route` return the scheme, position, nearest town (`cities`), stages (`client_stage` in `v_trips` / `v_orders`) and ETA; `public_tracking(token)` is the only anon RPC and never returns money, deposit, phones, names, documents or media (`LINK_INVALID`, `LINK_EXPIRED`). Settings: `border_autodetect` (true), `trip_eta_enabled` (numeric, 0 = off: ETA is outside the TZ, the customer decides), `eta_avg_kmh` (45), `eta_road_factor` (1.25), `eta_border_default_hours` (6), `alert_no_gps_hours` (2, «no connection» for client and dispatcher). There is one ETA, `app.trip_eta` (border-aware); `public.trip_eta(p_trip)` from `20261213000300_review_ux.sql` is kept for old builds and returns the same estimate (`eta` = latest arrival, `km_left`).

**Driver offline.** GPS points (throttled 90 s / 500 m), statuses, border marks and media are queued in SQLite (`features/driver/local_db.dart`, `sync_service.dart`) and sent in batches when the network returns. A file always goes before the status that requires it; the server deduplicates GPS and border marks. Never send a status straight to the API from a screen.

**Money switch.** Setting `prices_enabled` (default `true`). With `false` rates can't be entered (`PRICES_DISABLED`), drivers get no rates from any API, payouts have no amount and are marked «Рассчитан». The customer hasn't decided yet (STATUS.md): keep both modes working and tested. The deposit is never shown to the client. Payout = rate + deposit − deduction; a deduction exists only when a dispute is closed (`staff_close_trip`).

**Account deletion** (`request_account_deletion`, `functions/delete-account`, staff screen «Удаление аккаунтов»). Blocks login at once (status `blocked`, ban in `auth.users`, refresh and push tokens dropped), frees bookings without a check and reserve places, notifies dispatchers. When a new personal field is added to `profiles`, clear it there too.

**No Google on the web.** No CDNs, Google Maps or Firebase on the web build (sanctions in Iran): web is built with `--no-web-resources-cdn`, map tiles are OpenStreetMap from our own tileserver (`infra/`), PDFs draw the track as vectors. Don't add a package that loads anything from a third-party host at runtime on the web.

**Data stays in Kazakhstan.** TZ 9.5 (personal data law): production database and storage are on a VPS in Kazakhstan (`infra/README.md`, 200 GB disk; trip media ≈15–20 MB, kept 12 months). Don't propose Supabase Cloud, R2 or S3 outside Kazakhstan for user data.

**Design.** KVIN dark brand theme (`app/lib/core/theme.dart`, `widgets.dart`); the customer wants dark. Screenshots of the reference design are in `docs/design-audit/` and `docs/screenshots/`. Design and animation skills are in `.claude/skills/` (`apple-design`, `mobile-native`, `emil-design-eng`, …): use them for UI work.

## Workflow

Work on a branch named for the task and open a PR into `main`. GitHub Actions (`.github/workflows/ci.yml`) runs four jobs on every PR and on `main`: **Backend** (migrations check, pgTAP, API scenario, Edge Functions), **App** (gen-l10n, analyze, test), **Web build** and **Browser tests** (Playwright `ui_smoke`). Merge only when all four are green. Before pushing, run the same checks locally. While the repository has no GitHub remote, the same rule holds locally: merge into `main` only after the four checks pass on the Mac.

- One task per branch and PR. The PR title is in Russian and says what changed for the user («Водитель видит план по машинам в ленте»), not the code; the body lists the parts: база, приложение, e2e, документы.
- A change in a rule touches all its layers in the same PR: migration + pgTAP test, app screen + strings in 4 languages, `e2e/scenario.mjs` / `ui_smoke.cjs` when the flow or a UI text changes, and this file or `docs/` when a rule changes.
- `main` is always releasable: a red `main` is fixed first, in a PR named «Исправить красный main: …».
- Update [docs/STATUS.md](docs/STATUS.md) in the PR that finishes a TZ item: what was done, test counts, what is not checked on devices, and decisions to confirm with the customer.
- Things only a real phone can check (camera, background GPS, push, offline 30+ min) go to the «Не проверено» list in STATUS.md with the device and date once checked.
- Dependabot (`.github/dependabot.yml`) opens weekly grouped minor/patch PRs; they go through CI like any other PR and are merged by hand. Majors (Flutter SDK, Supabase CLI, Riverpod, go_router) are planned by hand.
- Production deploy is manual for now, by `infra/README.md`. Mobile releases are manual too (`docs/STORE_RELEASE.md`; TestFlight needs the Apple Developer account).

## Migrations: required rule

Name migration files `YYYYMMDDNNNNNN_description.sql` (Supabase CLI order). Every migration from `20261208000000` on must start with a line

```sql
-- backward_compatible: true
```

(or `false`): can the app build from before this migration run on the schema after it? Use `true` for new tables, nullable or default columns, new functions, new optional RPC arguments (keep the old signature working, as `staff_close_trip` did) and looser constraints. Use `false` for NOT NULL without a default, drops, renames, changed RPC signatures and stricter constraints. Phones keep old app builds for weeks, so split a breaking change into two releases: first add, then tighten or drop after the old build is gone from stores. `scripts/check-migrations.sh` (run in CI) fails on a migration without the line. Never edit a migration that is already on `main`; write a new one. A new `public` function is not executable by `anon` (default privileges revoked in `20261213000200_review_security.sql`, guarded by `10_review_security`): grant it to `authenticated` explicitly.

## Tests

pgTAP tests run against the local Supabase stack (`scripts/test-db.sh`, helpers in `supabase/test_helpers.sql`); each business rule BR-n has a test, named after it. `e2e/scenario.mjs` runs the whole TZ section 5 scenario through the real API on a clean DB (`npx supabase db reset` first) and leaves the demo data the browser tests use. `flutter test` checks formatting, the Excel template, error codes and push texts in 4 languages. When a test changes on purpose, say why in STATUS.md («Старые тесты, изменённые намеренно»).
