# Перевозка любых грузов — спецификация для реализации

Полная версия (с обоснованием и вопросами заказчику): https://claude.ai/artifact/GXpS3g85oZ19ZEZih4iXc9
Дата: 03.12.2026. ⚙ — по умолчанию, ❓ — ждёт заказчика (делать настраиваемым).

## Согласованные решения
1. В заказе есть единица учёта (`car`, `t`, `m3`, `pallet`, `truck`) и общее количество. Вместимость грузовика берётся из его профиля в этой единице.
2. Сборных грузов нет: один рейс = один заказ = один клиент.
3. ❓ Ставка отложена: заказчик против цен в системе. Делаем настройку `prices_enabled` (по умолчанию true = как сейчас).
4. Приёмка как сейчас: рейс целиком, расхождение в комментарии.
5. «Погружен» и «Выгружен»: видео 15 с + 1–4 фото накладной/CMR — для ВСЕХ типов кузова.
6. Залог остаётся и при выключенных суммах; клиенту не виден.
7. Не-авто груз — одной строкой в заказе (без поштучного списка). Авто — список VIN, как сейчас.
8. Типы кузова (справочник в админке): car_carrier, tent, reefer, isotherm, container, flatbed.
9. ⚙ Один грузовик на водителя, в профиле тип кузова и вместимости. ⚙ Лента показывает только подходящие заказы. ⚙ Документы привязаны к типам кузова.

## Бизнес-правила
- BR-37 Справочник `body_types`: code, name{ru,kk,en,fa}, units cargo_unit[] (какие вместимости заполняются), temperature bool, sort, active.
- BR-38 Профиль грузовика: body_type_id + поля вместимости, нужные типу (payload_t, volume_m3, pallets, capacity_cars, container_ft 20/40).
- BR-39 Заказ: cargo_kind (`cars`|`general`). Для general: cargo_name, unit, quantity, cargo_weight_t?, cargo_volume_m3?, dangerous, temp_min/temp_max (°C), body_type_ids uuid[] (пусто = любые).
- BR-40 Совместимость `app.truck_fits_order`: кузов в списке допустимых; вместимость в единице заказа > 0; temp-груз → temperature-кузов; dangerous → одобрен документ с for_dangerous (ДОПОГ). Иначе заказ не виден в ленте, driver_book → ошибки `BODY_NOT_ALLOWED` / `ADR_REQUIRED`.
- BR-41 bookings.capacity = `app.truck_capacity(truck, unit)`: car→capacity_cars, t→payload_t, m3→volume_m3, pallet→pallets, truck→1.
- BR-13(изм.) Укомплектован, когда сумма capacity активных записей ≥ order_quantity (cars → число VIN, general → orders.quantity).
- BR-23(изм.) general: trips.planned_qty = min(capacity, остаток) по номеру в очереди. Пример 100 т, 22+22+20+25+22 → 22/22/20/25/11. Авто без изменений.
- BR-24(изм.) general: диспетчер правит planned_qty (≤ capacity) до «Погружен» вместо перемещения авто.
- BR-26(изм.) apply_trip_status: для loaded/unloaded нужны видео И ≥1 фото `loading_waybill`/`unloading_waybill`. Старые рейсы не трогаем. ⚙ seal_no — необязательное поле.
- BR-42 ⚙ loaded_qty — необязательный ввод водителем при «Погружен».
- BR-43 prices_enabled=false: ставка не вводится (RPC отклоняет), v_orders/v_trips отдают null ставок и водителю; payouts.rate_amount null; выплата = отметка «Рассчитан» (settled_at/settled_by); PDF без ставки.
- BR-44 Залог работает одинаково при любом грузе и режиме сумм; клиент не видит.

## Модель данных (миграция 20261203000100_multicargo.sql)
- enums `cargo_kind`, `cargo_unit`; таблица `body_types` + 6 строк.
- trucks: + body_type_id (всем существующим car_carrier, затем not null), payload_t numeric(6,2), volume_m3 numeric(6,1), pallets smallint, container_ft smallint; capacity_cars nullable; триггер «заполнены поля, требуемые типом».
- orders: + cargo_kind default 'cars', unit default 'car', quantity numeric(12,2), cargo_name, cargo_weight_t, cargo_volume_m3, dangerous bool default false, temp_min, temp_max, body_type_ids uuid[] default '{}'; rate_per_car → rate_per_unit (v_orders отдаёт ещё и rate_per_car для старых клиентов); права на колонки как в B-4.
- bookings.capacity, trips.capacity → numeric(12,2) check > 0. trips: + planned_qty, loaded_qty, seal_no.
- media_kind: + loading_waybill, unloading_waybill (Storage RLS как у видео).
- document_types: + body_type_ids uuid[] default '{}', for_dangerous bool default false. «Техпаспорт прицепа-автовоза» → car_carrier; добавить «Техпаспорт полуприцепа» для прочих.
- payouts: rate_amount nullable, + settled_at, settled_by. settings: prices_enabled=true, waybill_photos_max=4.
- Функции: order_cars_count→order_quantity (оставить алиас), order_free_capacity, redistribute (ветка general), trip_rate, driver_book, orders_feed, apply_trip_status, refresh_driver_verification (документы по кузову), staff_* RPC для плана и settled.

## Экраны
- Диспетчер: форма заказа (переключатель «Авто / Другой груз», поля груза, чипы кузовов, «Ставка за единицу» скрыта при prices off); карточка заказа (для general — карточка груза и таблица «План по машинам» с правкой плана); очередь (вместимость в единице + кузов); список заказов («100 т цемента», фильтр по виду груза); водители (кузов, вместимости, фильтр); рейс (фото накладных, пломба, план/факт); финансы и PDF по режиму сумм.
- Админ: справочник «Типы кузова»; в типах документов — привязка к кузовам и «для опасных»; настройка «Суммы в системе».
- Водитель: онбординг — сначала тип кузова, затем нужные поля, документы по типу; лента — только подходящие, «ваша машина возьмёт до 22 т», значки опасный/температура; рейс — фото накладной (1–4, камера, офлайн-очередь как у видео), пломба, факт количества; финансы по режиму сумм.
- Клиент: прогресс «в пути 3 из 5 машин, 66 из 100 т»; рейс — груз, количество, фото накладных рядом с видео.
- ~60 новых строк на 4 языка (ru/kk/en/fa, RTL).

## Критерии приёмки
1. Все старые pgTAP (221), e2e (54), UI-смоук проходят.
2. 100 т, 22+22+20+25+22 → укомплектован, планы 22/22/20/25/11.
3. Рефрижератор не видит заказ на тент; driver_book → BODY_NOT_ALLOWED.
4. dangerous без ДОПОГ → ADR_REQUIRED.
5. Автовоз без payload_t не видит заказы в тоннах; заказ в `truck` с допустимым car_carrier — видит.
6. «Погружен» без фото накладной или без видео отклоняется; офлайн-фото доходит.
7. prices off: ставки нет в API/Realtime у водителя и клиента; залог виден водителю; «Рассчитан» без суммы; PDF без ставки.
8. Клиент видит прогресс и фото накладных своих рейсов, чужие — нет.
9. Новые экраны на 4 языках, RTL.
