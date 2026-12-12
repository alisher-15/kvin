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
