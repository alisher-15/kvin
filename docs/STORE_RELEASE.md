# Публикация в App Store и Google Play

## Что нужно от заказчика (начать сразу)

| # | Что | Зачем | Срок |
|---|---|---|---|
| 1 | **Apple Developer Program на юрлицо** + номер D-U-N-S | Публикация в App Store от имени компании | D-U-N-S до 2 недель, членство ~2 дня |
| 2 | **Google Play Console** на юрлицо | Публикация Android | 1–3 дня + верификация личности |
| 3 | **Firebase-проект** (бесплатный план) | Push-уведомления (FCM, для iOS через APNs-ключ) | 1 час |
| 4 | **Политика конфиденциальности** (URL) и **оферта** | Обязательны для сторов и для удержания залога (BR-22) | юрист |
| 5 | Название, иконка 1024×1024, цвета | Карточки в сторах | — |

## Подключение push (после шага 3)

1. В Firebase Console добавить приложения Android `kz.avtovoz.avtovoz` и iOS (тот же bundle id).
2. Скачать `google-services.json` → `app/android/app/`, `GoogleService-Info.plist` → `app/ios/Runner/` (через Xcode, «Add files»).
3. Android: в `app/android/settings.gradle.kts` добавить плагин `id("com.google.gms.google-services") version "4.4.2" apply false`, в `app/android/app/build.gradle.kts` — `id("com.google.gms.google-services")`.
4. iOS: в Apple Developer создать APNs Auth Key (.p8), загрузить его в Firebase → Cloud Messaging. В Xcode включить capability Push Notifications + Background Modes → Remote notifications.
5. Сервер: переменная `FCM_SERVICE_ACCOUNT` функции `push` (JSON сервисного аккаунта), см. `infra/README.md`.

Код регистрации токена уже в приложении (`lib/core/push.dart`) и включится сам. Пока Firebase не настроен, уведомления приходят внутри приложения через Realtime.

## Фоновая геолокация — ревью сторов (риск из ТЗ, раздел 13)

**Google Play.** В Play Console → Policy → App content → Location permissions нужно заполнить декларацию:
- Функция: «Отслеживание рейса автовоза — клиент видит, где находится его груз (легковые авто)».
- Почему фоном: водитель в пути блокирует экран, а трекинг должен продолжаться весь рейс.
- Видео-демонстрация (до 30 с): водитель нажимает «Еду на погрузку», видит системное уведомление «Avtovoz · GPS», блокирует экран, а клиент видит перемещение на карте.
- Трекинг включается только между «Еду на погрузку» и «Выгружен» (BR-27). Это нужно указать.

**App Store.** Тексты разрешений уже в `Info.plist` (RU + EN). В Review Notes:
- демо-аккаунты всех ролей (телефон + фиксированный код, см. ниже);
- пошаговый сценарий: войти водителем → «Мои рейсы» → «Еду на погрузку» → разрешить геолокацию «Всегда».

**Демо-аккаунты для ревьюеров.** Клиент и диспетчер — обычные email-аккаунты с паролем, созданные через приглашение. Для водителя завести тестовый номер в `GOTRUE_SMS_TEST_OTP` (формат `номер:код`), чтобы вход работал без SMS. После ревью их можно удалить.

## Сборка

```bash
cd app
# Android (нужен Android SDK + keystore заказчика, см. android/key.properties в .gitignore)
flutter build appbundle --release --dart-define-from-file=env/prod.json
# iOS (нужен macOS + Xcode + сертификаты заказчика)
flutter build ipa --release --dart-define-from-file=env/prod.json
```

Первая сборка в TestFlight и Google Play Internal testing запланирована на неделю 5 (ТЗ, раздел 14), чтобы заранее пройти вопросы ревью по геолокации.

## Иран: распространение

Google Play и App Store официально недоступны в Иране. Варианты:
- **Клиенты** пользуются веб-версией `https://app.<домен>`. Она работает без Google CDN.
- **Водители-граждане Ирана** (если будут) ставят APK с сайта компании или из Cafe Bazaar / Myket. Собирать командой `flutter build apk --release --split-per-abi`.
