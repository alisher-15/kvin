# Отслеживание, границы и ревизия дизайна (план архитектора, 12.12.2026)

Источник: Claude Doc «KVIN: ревизия дизайна и улучшения» (25 слабых мест по ролям G/V/K/A и 10 идей по отслеживанию T-1…T-10).
Решение Алишера (11.12.2026): сделать всё, **кроме** уведомлений клиентам в вебе (почта и т.п., K-7 / T-7) и всего,
что касается погрузки, машин и регистрации водителей и машин (оставить как есть).

Ядро — **справочник КПП** (`checkpoints`) и **маршрут заказа как список КПП**. Из них следуют схема маршрута,
автоотметки границ, время на границе, «где сейчас» и примерный срок прибытия.

## Что делаем и что нет

| Пункт | Решение |
|---|---|
| G-1…G-8, V-1…V-3, K-1…K-6, A-1…A-6 | делаем |
| V-4 (скриншоты на iPhone) | только на устройстве → «Не проверено» в STATUS.md |
| K-7, T-7 (письма и уведомления веб-клиентам) | **не делаем** (решение Алишера) |
| G-6 (дневной режим) | крупный шрифт и высокий контраст водителю — переключатели в профиле, по умолчанию выключены; тема остаётся тёмной |
| T-1…T-6, T-8…T-10 | делаем |
| T-2 автоотметка | настройка `border_autodetect`, по умолчанию **вкл** |
| T-5 срок прибытия | вне ТЗ (раздел 12) → настройка `eta_enabled`, по умолчанию **выкл**, решает заказчик |
| T-6 ссылка-трекинг | можно отозвать; пересылать ли третьим лицам — вопрос заказчику |
| Координаты КПП | заполнены примерно, сверить с заказчиком; админ правит в «Справочник КПП» |

## База (миграция `20261214000100_tracking.sql`, `backward_compatible: true`)

### Таблицы
- `checkpoints`: `id uuid`, `code text unique`, `name jsonb` (ru обязателен, kk/en/fa), `country_a char(2)`, `country_b char(2)`,
  `lat`, `lon`, `radius_km numeric default 5 (0.5…30)`, `active bool default true`, `created_at`, `updated_at`.
  Чтение — все вошедшие; запись — только `staff_upsert_checkpoint` (админ). Сид ≈10 переходов на маршрутах
  Хоргос → Мешхед и Алматы → Ташкент (Нур Жолы/Хоргос, Кордай, Жибек Жолы, Капланбек, Алат–Фарап, Сарахс, Артык–Лотфабад, Бажгиран и т.п.).
- `border_crossings`: `id uuid`, `trip_id` (cascade), `checkpoint_id`, `arrived_at not null`, `left_at` (null = стоит на КПП),
  `from_country`, `to_country`, `source in ('auto','driver','staff')`, `event_id bigint` (запись в `trip_events`), `created_at`.
  `unique (trip_id, checkpoint_id, arrived_at)`; индекс по открытым. Чтение — как рейс (`app.can_view_trip`), запись только функциями.
- `cities`: `id`, `name jsonb`, `country_code`, `lat`, `lon`, `population`. ≈150 городов вдоль маршрутов (KZ, UZ, KG, TM, IR, CN-Синьцзян, TJ, RU-юг).
- `tracking_links`: `token text pk` (случайный, 24+ символа), `order_id`, `created_by`, `created_at`, `revoked_at`.
  Клиент видит ссылки своих заказов, персонал — все; запись только функциями.
- `orders.checkpoint_ids uuid[] not null default '{}'` — маршрут; пусто = подобрать автоматически.
- `trip_events`: + `checkpoint_id uuid`, `from_country char(2)`, `source text` (все nullable).

### Настройки (`settings`)
`border_autodetect` = true, `eta_enabled` = false, `eta_avg_kmh` = 45, `eta_road_factor` = 1.25,
`eta_border_default_hours` = 6, `stale_after_minutes` = 120 (когда «нет связи» видит и клиент, и диспетчер).

### Функции
- `app.distance_km(lat1, lon1, lat2, lon2)` — гаверсинус, без PostGIS.
- `app.nearest_city(lat, lon) → jsonb {name, country_code, km}` в пределах 150 км, иначе null.
- `app.order_route_checkpoints(order) → uuid[]`: `orders.checkpoint_ids`, а если пусто — для каждой пары соседних стран
  цепочки (страна погрузки, `transit_countries`…, страна выгрузки) активный КПП этой пары с минимальной суммой
  «предыдущая точка → КПП → место выгрузки».
- **Автоотметка (T-2)** в `ingest_locations` (рейс `in_transit` / `arrived`, настройка вкл): новые точки по времени.
  Точка внутри `radius_km` активного КПП и нет открытого пересечения этого КПП → `border_crossings` (`source auto`),
  пуш водителю `border_near`, клиенту `trip_at_border`. Точка дальше `radius_km × 1.5` при открытом пересечении →
  `left_at`, событие `trip_events` типа `border` (`country_code = to_country`, `checkpoint_id`, `from_country`, `source auto`),
  пуш клиенту `trip_border`. Направление: страна «до» = `to_country` последнего пересечения рейса, иначе страна погрузки;
  «после» — другая сторона КПП. Если такая же граница уже отмечена водителем в пределах 12 ч — второе событие не пишется.
- `driver_log_border(p_trip, p_country, p_at, p_lat, p_lon, p_checkpoint uuid default null)` — старый вызов из пяти
  аргументов работает. С `p_checkpoint`: закрывает открытое пересечение (или создаёт закрытое, `source driver`),
  событие с КПП. Повтор из офлайн-очереди не дублирует.
- `trip_route(p_trip) → jsonb` (кто видит рейс): `origin`, `destination` (name, country, lat, lon), `stops[]`
  (КПП маршрута плюс фактически пройденные: `checkpoint_id, code, name, country_a, country_b, lat, lon,
  arrived_at, left_at, from_country, to_country, hours, avg_hours, state: passed | at | next | ahead`),
  `current` (lat, lon, at, stale, city), `eta` ({from, to} или null), `status`, `client_stage`.
- `order_route(p_order) → jsonb` (кто видит заказ): `origin`, `destination`, `stops[]` (с `avg_hours`),
  `trucks[]` (`trip_id, plate, status, client_stage, last_lat, last_lon, last_point_at, stale, passed (число пройденных КПП),
  at_checkpoint_id, city, last_border {country, checkpoint_name, at}, eta`).
- `app.client_trip_stage(trip)` / `client_stage` в `v_trips` и `v_orders`: `searching` (опубликован, машин нет) · `found`
  (машины есть, никто не выехал) · `to_loading` · `in_transit` · `at_border` · `unloading` (`arrived`) · `delivered`
  (`unloaded`/`closed`/спор) · `cancelled`. Для заказа — самая «ранняя» стадия едущих машин, `delivered` когда все доставлены.
- `v_trips` + (в конец): `client_stage`, `near_city jsonb`, `at_checkpoint jsonb {checkpoint_id, name, arrived_at}`,
  `last_border jsonb {country, from_country, checkpoint_name, at}`, `stale bool`, `eta_from`, `eta_to`.
- `v_orders` + (в конец): `client_stage`, `trips_delivered int` (unloaded/disputed/closed), `checkpoint_ids`.
- `staff_set_order_route(p_order, p_checkpoints uuid[])` — диспетчер задаёт маршрут (пустой массив = авто).
- `staff_upsert_checkpoint(p jsonb) → uuid`, `staff_set_checkpoint_active(p_id, p_active)` — только админ.
- `staff_border_now()` — открытые пересечения активных рейсов: рейс, заказ, номер машины, водитель, КПП, с какого времени,
  часы, среднее по КПП (A-5, T-3).
- `checkpoint_stats(p_days default 7)` — среднее и максимум часов по КПП (видят все роли; без персональных данных).
- `staff_border_analytics(p_weeks default 8)`, `staff_route_analytics(p_weeks default 8)` — по неделям (T-10).
- `create_tracking_link(p_order) → text` (клиент своего заказа или персонал; возвращает действующую, если есть),
  `revoke_tracking_link(p_token)`, `public_tracking(p_token) → jsonb` — доступна `anon`. Отдаёт номер заказа, маршрут,
  схему, машины (номер, статус, стадия, позиция, город, границы), трек (до 500 точек на машину), срок.
  **Не отдаёт** деньги, залог, телефоны, имена водителей, клиента, документы, медиа. Ошибки `LINK_INVALID`
  (нет/отозвана) и `LINK_EXPIRED` (все рейсы приняты/закрыты/отменены больше 7 дней назад или заказ отменён).
- Пуши: `border_near` (водителю), `trip_at_border` (клиенту), `trip_border` (+ параметр `checkpoint`).

## Приложение

Общие виджеты (`features/common/route_widgets.dart`, пишет агент «клиент/водитель», остальные используют):
- `RouteScheme(route: Json, {compact})` — линия метро: погрузка — КПП — выгрузка, пройденное сплошным, остаток пунктиром,
  у КПП время и часы на границе, машины точками (для `order_route`).
- `RouteMap(route: Json, {height, tracks})` — карта: старт и финиш, флажки КПП, пройденное сплошной линией, остаток пунктиром,
  все машины колонны (T-8, K-3, G-8).
- `whereNowLine(l, lang, trip)` — «Туркменистан, около Мары, 20 мин назад» / «Нет связи с 14:20, последняя точка: Мары» (T-4, K-5).
- `clientStageLabel`, `statusTone` в `core/labels.dart` (G-1, G-2): цвет — чей ход: золото — нужен ты, синий — едет,
  зелёный — готово, красный — проблема.
- `countryName(l, code)` — названия стран на 4 языках (V-1, K-2).

| Роль | Что меняется |
|---|---|
| Водитель | отметка границы — КПП маршрута с названием и странами, «Вы на КПП Сарахс? Отметить» (V-1); строка «Дальше: граница UZ → TM, КПП Алат» над главной кнопкой (V-2); условия принятия заказа тремя строками на экране и подтверждение удержанием кнопки (V-3); крупный шрифт и высокий контраст в профиле (G-6) |
| Клиент | наверху рейса — схема маршрута и строка «где сейчас и когда приедет» (K-1); граница словами (K-2); карта заказа с маршрутом и колонной, у машины последняя граница (K-3); полоса с двумя отметками и «Ищем машины» (K-4); «Нет связи с …» (K-5); на широком экране список слева, карта справа (K-6); понятные стадии (G-2); кнопка «Поделиться ссылкой» (T-6) и публичная страница `/t/:token` без входа |
| Диспетчер | хлебные крошки и «Назад» в шапке веба (G-3); шапка заказа из крупных цифр (A-1); в режиме «кто первый» вкладка «Машины» без стрелок, один статус (A-2); рейс в две колонки (A-3); мониторинг: поиск, фильтры, «сначала проблемы», группы точек при отдалении, переключатель «по КПП» (A-4, T-3); плитка «На границе сейчас» (A-5); строка очереди на телефоне — одна кнопка + «⋯» (A-6); маршрут заказа (выбор КПП); отчёт по рейсу с таблицей границ и выгрузка в Excel (T-9); экран «Аналитика» (T-10) |
| Админ | «Справочник КПП»; переключатели автоотметки и срока прибытия, скорость и время на границе по умолчанию, «нет связи через N мин» |
| Все | колокольчик: группировка по рейсу/заказу, важное отдельно, «Прочитать все» (G-5); подписи разделов обычным регистром (G-7); пустые состояния говорят, что дальше (G-4) |

## Тесты
- pgTAP `10_tracking.test.sql`: автоотметка (подъехал → прошёл, направление, пуши, повтор точек), подтверждение водителем и
  отсутствие дубля, старый вызов `driver_log_border`, выключенная автоотметка, подбор маршрута, `trip_route` / `order_route`,
  стадии клиента, «нет связи», ближайший город, срок прибытия вкл/выкл, `staff_border_now`, аналитика, RLS новых таблиц,
  ссылка-трекинг (anon читает, нет денег и телефонов, отзыв, истечение, чужой заказ).
- `e2e/scenario.mjs`: блок «Tracking» — GPS через КПП → автоотметка, ссылка без входа.
- `flutter test`: стадии и тона статусов, названия стран на 4 языках, новые коды ошибок.

## Отклонения от плана (агент API)

Что в базе сделано не буквально по плану выше. Приложение и тесты пишутся против этого.

**Настройки.** Ключи общие с веткой review-fixes, чтобы не было двух переключателей:
`eta_enabled` → **`trip_eta_enabled`** (число, `0` = выкл, `1` = вкл; админ пишет 1/0; база понимает и `true`/`false`),
`stale_after_minutes` → **`alert_no_gps_hours`** (часы, по умолчанию `2`). Обе вставляются `on conflict do nothing`.
Наш срок прибытия — `app.trip_eta` (с границами); `public.trip_eta` (по прямой) принадлежит той ветке, здесь не создаётся.
Остальные ключи как в плане: `border_autodetect` (true), `eta_avg_kmh` (45), `eta_road_factor` (1.25), `eta_border_default_hours` (6).

**Справочники.** 10 КПП (координаты примерные — сверить с заказчиком), 168 городов. Писать в `checkpoints`, `border_crossings`,
`cities`, `tracking_links` напрямую нельзя никому (у `authenticated` отозваны insert/update/delete/truncate), только функциями.
`border_crossings` в публикации Realtime.

**Автоотметка.**
- Пуш водителю `border_near` — только если машина подъехала не раньше 2 ч назад (старая офлайн-пачка не будит водителя);
  `trip_at_border` клиенту — только за пересечения, которые после пачки ещё открыты (пачка «подъехал и проехал» даёт один `trip_border`).
  Ни того ни другого, если эта граница уже отмечена водителем (событие той же страны в пределах 12 ч).
- Учитываются только КПП, у которых **обе** страны есть в странах маршрута заказа (S1): точка в посёлке Кордай на рейсе
  Алматы → Ташкент не «въезд в Киргизию». Другой КПП той же границы маршрута по-прежнему засчитывается (Жибек Жолы вместо Яллама).
- КПП рядом с местом погрузки (в пределах 2 радиусов, не меньше 10 км) считается, только если его дальняя сторона
  есть в маршруте: погрузка в Хоргосе не «въезд в Китай».
- КПП рядом с местом **выгрузки** (те же 2 радиуса, не меньше 10 км) считается, только когда машина уже на его дальней стороне (M5):
  дальняя сторона — страна выгрузки, и точка ближе к месту выгрузки, чем сам КПП (минус 0,5 км на шум GPS). Стоять внутри радиуса
  с ближней стороны — это может быть сама выгрузка, пересечение не открывается. Когда дальняя сторона достигнута, пишется сразу
  закрытое пересечение: «подъехал» — первая точка этой стоянки внутри радиуса, «проехал» — точка за КПП; событие и пуш `trip_border`
  как обычно, пуша «на границе» нет.
- Повторный заезд на тот же КПП в пределах 12 ч до/после уже записанного пересечения не создаёт новое.
- Отметка водителя, кроме своего КПП, закрывает открытое автопересечение той же границы на другом КПП
  (водитель сказал «прошёл» — машина больше не «на границе»).
- Открытое пересечение закрывается, когда рейс уходит с дороги (M5): триггер на смену статуса `trips` → `arrived`, `unloaded`,
  `disputed`, `closed` (сюда приходят `driver_set_status`, ручной статус диспетчера `staff_set_trip_status`, офлайн-синхронизация
  и закрытие рейса). `left_at` — последняя точка GPS рейса (не раньше прибытия на КПП и не позже «сейчас»), событие `border`
  пишется как обычно (или берётся событие водителя той же границы за 12 ч), пуш `trip_border`. Для `cancelled` — только `left_at`,
  без события и пуша. Поздняя пачка точек, пришедшая после «Прибыл», тоже не оставляет машину «на границе».
- Гонка (M6): `ingest_locations`, `process_geofence` и `driver_log_border` сначала блокируют строку рейса (`for update`),
  две одновременные пачки одного рейса идут по очереди и не открывают два пересечения.

**Пуши.** `trip_border`: текст `{plate}: {country}{checkpoint}`, где `checkpoint` — готовый хвост на 4 языках
(«, КПП Жибек Жолы – Гишт-Куприк»); у старых событий его нет, и текст прежний («777ABC02: Узбекистан»). Параметры всех трёх
пушей: `trip_id, order_id, order_number, plate, country, from_country, checkpoint_id, checkpoint_name {ru,kk,en,fa}, checkpoint`.
`trip_at_border` и `border_near` пишут `{checkpoint_name}`.

**`trip_route(p_trip uuid) → jsonb`** (кто видит рейс, иначе `NOT_FOUND`):
`{trip_id, order_id, status, client_stage, origin, destination, stops[], current, stale, eta}`;
`origin`/`destination` = `{id, name {ru..}, country, lat, lon}`;
`stops[]` = `{checkpoint_id, code, name, country_a, country_b, lat, lon, on_route, arrived_at, left_at, from_country, to_country,
source, hours, avg_hours, state: passed|at|next|ahead}`. Пересечение не на КПП маршрута встаёт **вместо** неиспользованного КПП
маршрута той же границы (прошёл Жибек Жолы вместо Яллама), иначе после пройденного до него; у него `on_route = false`.
Старая отметка без КПП (только страна) засчитывает КПП маршрута этой границы как `passed`.
`current` = `{lat, lon, at, stale, city}` или null; `city` = `{name, country_code, km}` (150 км) или null;
`eta` = `{from, to, km, border_hours}` или null.

**`order_route(p_order uuid) → jsonb`** (кто видит заказ; водитель получает только свои машины):
`{order_id, status, client_stage, route_auto, origin, destination, stops[], trucks[]}`;
`stops[]` = `{checkpoint_id, code, name, country_a, country_b, lat, lon, from_country, to_country, avg_hours}`;
`trucks[]` = `{trip_id, plate, status, client_stage, last_lat, last_lon, last_point_at, stale, passed, at_checkpoint_id, city,
last_border {country, from_country, checkpoint_name, at} | null, eta}`.

**`public_tracking(p_token text) → jsonb`** (anon):
`{order {number, status, client_stage, loading_at, cargo_kind, unit, cargo_name, quantity, cars_count, origin, destination},
origin, destination, stops[], trucks[], eta, generated_at}`; `trucks[]` — как в `order_route` плюс
`borders[] {checkpoint_id, name, from_country, to_country, arrived_at, left_at, hours}` и `track [[lat, lon, at], …]` (≤ 300 точек);
`eta` — самое позднее `to` машин. Ошибки `LINK_INVALID` (нет / отозвана), `LINK_EXPIRED` (заказ отменён или все рейсы,
кроме отменённых, завершены больше 7 дней назад; M4: `unloaded`/`disputed` считаются завершёнными с `unloaded_at`, `closed` —
с `closed_at`; если все рейсы отменены, а заказ нет — ссылка живёт, заказ ищет машины). Трек — не больше **300** точек на машину (M4):
отрезок времени делится на 299 равных шагов, из каждого берётся первая точка (одна выборка по индексу `(trip_id, recorded_at)`),
плюс последняя точка; все точки рейса не читаются.

**Виды.** `v_trips` + `client_stage, near_city, at_checkpoint {checkpoint_id, code, name, arrived_at, from_country, to_country,
hours, avg_hours}, last_border {country, from_country, checkpoint_id, checkpoint_name, at}, stale, eta_from, eta_to`;
`v_orders` + `client_stage, trips_delivered, checkpoint_ids`. Всё в конце, старые колонки на месте.

**Срок прибытия хранится (M3).** `v_trips` больше не считает ETA для каждой строки. Новая колонка `trips.eta_cache jsonb`
(`{from, to, km, border_hours}`, nullable, `grant select` для `authenticated`) пишется: `ingest_locations` — тем же `update`,
что и позиция (одна запись строки на пачку); триггер на смену статуса (`in_transit` — посчитать, иначе `null`); `driver_log_border`;
`staff_set_order_route` (рейсы заказа в пути); триггер на `settings` при смене `trip_eta_enabled`, `eta_avg_kmh`, `eta_road_factor`,
`eta_border_default_hours` (все рейсы в пути). Читают `v_trips.eta_from/eta_to`, `trip_route.eta`, `order_route.trucks[].eta`
и публичная страница через `app.eta_now(eta_cache, status)`: `null`, если рейс не `in_transit` или переключатель выключен;
`from` не в прошлом, `to` не меньше `from` + 1 ч (то же правило, что при расчёте, поэтому результат совпадает с живым расчётом
на момент последней точки). Колонки `v_trips` и их порядок не изменились. `app.trip_eta(p_trip)` остался (живой расчёт из
последней позиции), считает теперь `app.trip_eta_calc(p_trip, lat, lon, at)`. Пересчёт из настроек, маршрута и отметки водителя
сдвигает `trips.updated_at`; «нет связи» от этого зависит только у рейса без единой точки GPS.

**Остальные функции.**
- `staff_set_order_route(p_order uuid, p_checkpoints uuid[])` — диспетчер/админ; повторы убираются, порядок сохраняется;
  `ORDER_CLOSED` для завершённого/отменённого заказа, `VALIDATION 'checkpoint'` для неизвестного КПП.
- `staff_upsert_checkpoint(p jsonb) → uuid` (`{id?, code, name {ru, kk, en, fa}, country_a, country_b, lat, lon, radius_km, active}`;
  при правке можно передать только меняемые поля), `staff_set_checkpoint_active(p_id uuid, p_active boolean)` — только админ.
  Ошибки `VALIDATION` с полем `code | name | country | coordinates | radius_km | number | checkpoint`.
- `staff_border_now()` → `trip_id, order_id, order_number, plate, driver_name, status, checkpoint_id, checkpoint_code,
  checkpoint_name, country_a, country_b, from_country, to_country, arrived_at, hours, avg_hours, last_lat, last_lon, last_point_at`.
- `checkpoint_stats(p_days int default 7)` → `checkpoint_id, code, name, country_a, country_b, lat, lon, radius_km, active,
  crossings, avg_hours, max_hours, open_now` (все КПП, и выключенные; любой вошедший; `p_days` 1…365).
  `open_now` (сколько машин стоит сейчас) — сведения по всему парку, поэтому только персоналу; клиенту и водителю `null` (m8).
- `staff_border_analytics(p_weeks int default 8)` → `week, checkpoint_id, code, name, crossings, avg_hours, median_hours, max_hours`;
  `staff_route_analytics(p_weeks int default 8)` → `week, origin_id, origin_name, destination_id, destination_name, trips,
  avg_days, min_days, max_days, avg_border_hours` (`p_weeks` 1…104).
- `create_tracking_link(p_order uuid) → text` (24 символа; `ORDER_CLOSED` для отменённого заказа),
  `revoke_tracking_link(p_token text)`; чужой заказ — `NOT_FOUND`.
- `driver_log_border(p_trip, p_country, p_at, p_lat, p_lon, p_checkpoint uuid default null)`: `p_country` можно не передавать,
  если есть `p_checkpoint` (сторона берётся по направлению); `VALIDATION 'checkpoint'`, если страна — не сторона этого КПП.

**Новые коды ошибок:** только `LINK_INVALID`, `LINK_EXPIRED`. Остальные уже были: `NOT_FOUND`, `NOT_ALLOWED`, `VALIDATION`,
`ORDER_CLOSED`, `INVALID_STATE`.

**Тесты:** pgTAP в `12_tracking.test.sql` (10 и 11 заняты в другой ветке).

**Демо** (`e2e/demo_seed.mjs`): машины стоят на КПП Жибек Жолы, Алат – Фарап, Баджгиран по 3–15 ч, пересечения отмечает
автоотметка; одна машина заказа «16 машин Хоргос → Тегеран» сейчас стоит на Алат – Фарап; у этого заказа маршрут задан явно.
`./scripts/demo.sh restore` старого снимка (до этой миграции) больше не стирает справочники КПП и городов.
