// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class LRu extends L {
  LRu([String locale = 'ru']) : super(locale);

  @override
  String get appTitle => 'KVIN';

  @override
  String get save => 'Сохранить';

  @override
  String get cancel => 'Отмена';

  @override
  String get close => 'Закрыть';

  @override
  String get confirm => 'Подтвердить';

  @override
  String get retry => 'Повторить';

  @override
  String get next => 'Далее';

  @override
  String get done => 'Готово';

  @override
  String get edit => 'Изменить';

  @override
  String get delete => 'Удалить';

  @override
  String get add => 'Добавить';

  @override
  String get search => 'Поиск';

  @override
  String get refresh => 'Обновить';

  @override
  String get yes => 'Да';

  @override
  String get no => 'Нет';

  @override
  String get loading => 'Загрузка…';

  @override
  String get errorGeneric => 'Что-то пошло не так';

  @override
  String get noData => 'Пока пусто';

  @override
  String get required => 'Обязательное поле';

  @override
  String get language => 'Язык';

  @override
  String get logout => 'Выйти';

  @override
  String get notifications => 'Уведомления';

  @override
  String get markAllRead => 'Прочитать все';

  @override
  String get call => 'Позвонить';

  @override
  String get open => 'Открыть';

  @override
  String get details => 'Подробнее';

  @override
  String get comment => 'Комментарий';

  @override
  String get reason => 'Причина';

  @override
  String get status => 'Статус';

  @override
  String get total => 'Итого';

  @override
  String get phone => 'Телефон';

  @override
  String get settings => 'Настройки';

  @override
  String get copy => 'Скопировать';

  @override
  String get copied => 'Скопировано';

  @override
  String get saved => 'Сохранено';

  @override
  String get filterAll => 'Все';

  @override
  String get profile => 'Профиль';

  @override
  String get download => 'Скачать';

  @override
  String get loginTitle => 'Вход';

  @override
  String get loginSubtitle => 'Перевозка автомобилей и грузов';

  @override
  String get phoneLabel => 'Номер телефона';

  @override
  String get sendCode => 'Получить код';

  @override
  String codeSentTo(String phone) {
    return 'Код отправлен на $phone';
  }

  @override
  String get codeLabel => 'Код из SMS';

  @override
  String get signIn => 'Войти';

  @override
  String get changePhone => 'Изменить номер';

  @override
  String get resendCode => 'Отправить код ещё раз';

  @override
  String get invalidCode => 'Неверный или устаревший код';

  @override
  String get blockedTitle => 'Доступ заблокирован';

  @override
  String get blockedText =>
      'Ваш аккаунт заблокирован. Свяжитесь с диспетчером.';

  @override
  String get roleDriver => 'Водитель';

  @override
  String get roleClient => 'Клиент';

  @override
  String get roleDispatcher => 'Диспетчер';

  @override
  String get roleAdmin => 'Администратор';

  @override
  String get onboardingTitle => 'Регистрация водителя';

  @override
  String get stepProfile => 'Профиль';

  @override
  String get stepTruck => 'Машина и кузов';

  @override
  String get stepDocuments => 'Документы';

  @override
  String get fullName => 'ФИО';

  @override
  String get citizenship => 'Гражданство';

  @override
  String get extraContact => 'Доп. контакт (WhatsApp / Telegram)';

  @override
  String get acceptTerms =>
      'Я принимаю публичную оферту (включая правила залога) и даю согласие на обработку персональных данных';

  @override
  String get tractorPlate => 'Госномер тягача';

  @override
  String get trailerPlate => 'Госномер прицепа';

  @override
  String get truckModel => 'Марка / модель';

  @override
  String get capacity => 'Вместимость, авто';

  @override
  String get documentsHint =>
      'Сфотографируйте каждый документ. Диспетчер проверит их, обычно в течение дня.';

  @override
  String get takePhoto => 'Камера';

  @override
  String get fromGallery => 'Галерея / файл';

  @override
  String get expiresAt => 'Действует до';

  @override
  String docPages(String n) {
    return 'Фото: $n';
  }

  @override
  String get submit => 'Отправить';

  @override
  String get verifIncomplete => 'Заполните профиль, автовоз и все документы';

  @override
  String get verifPending => 'Документы на проверке';

  @override
  String get verifRejected => 'Есть отклонённые документы';

  @override
  String get verifExpired => 'Истёк срок документа';

  @override
  String get verifVerified => 'Проверен';

  @override
  String get docPending => 'На проверке';

  @override
  String get docApproved => 'Принят';

  @override
  String get docRejected => 'Отклонён';

  @override
  String get docMissing => 'Не загружен';

  @override
  String rejectReasonText(String reason) {
    return 'Причина: $reason';
  }

  @override
  String get tabOrders => 'Заказы';

  @override
  String get tabMyTrips => 'Мои рейсы';

  @override
  String get noOrders => 'Сейчас нет открытых заказов для вашей машины';

  @override
  String get loadingAt => 'Погрузка';

  @override
  String carsCount(String n) {
    return 'Авто: $n';
  }

  @override
  String freePlaces(String n) {
    return 'Свободно мест: $n';
  }

  @override
  String get onlyReserve => 'Мест нет — только резерв';

  @override
  String get ratePerCar => 'Ставка за авто';

  @override
  String get deposit => 'Залог';

  @override
  String reserveCount(String n) {
    return 'В резерве: $n';
  }

  @override
  String get transit => 'Транзит';

  @override
  String get bookAction => 'Записаться';

  @override
  String get joinReserve => 'Встать в резерв';

  @override
  String get completeVerification =>
      'Пройдите проверку документов, чтобы записываться на заказы';

  @override
  String bookingTitle(String number) {
    return 'Запись на заказ №$number';
  }

  @override
  String holdTimer(String time) {
    return 'Место забронировано ещё на $time';
  }

  @override
  String payDeposit(String amount) {
    return 'Переведите залог $amount и загрузите чек';
  }

  @override
  String get paymentDetails => 'Реквизиты для перевода';

  @override
  String get uploadReceipt => 'Загрузить чек';

  @override
  String get replaceReceipt => 'Заменить чек';

  @override
  String get receiptOnReview => 'Чек на проверке у диспетчера';

  @override
  String queueNo(String n) {
    return 'Вы №$n в очереди';
  }

  @override
  String reserveNo(String n) {
    return 'Вы №$n в резерве';
  }

  @override
  String get reserveOfferTitle => 'Вам предложено место!';

  @override
  String offerTimer(String time) {
    return 'Оплатите залог в течение $time';
  }

  @override
  String get cancelBooking => 'Отменить запись';

  @override
  String get leaveReserve => 'Выйти из резерва';

  @override
  String get cancelConfirmTitle => 'Отменить запись?';

  @override
  String cancelRefundYes(String deadline) {
    return 'Залог вернётся: бесплатная отмена до $deadline.';
  }

  @override
  String cancelRefundNo(String deadline) {
    return 'Залог не вернётся: бесплатная отмена была возможна до $deadline.';
  }

  @override
  String get cancelNoDeposit => 'Залог ещё не внесён — отмена без последствий.';

  @override
  String freeCancelUntil(String deadline) {
    return 'Бесплатная отмена до $deadline';
  }

  @override
  String get bkHold => 'Бронь';

  @override
  String get bkOnReview => 'Чек на проверке';

  @override
  String get bkConfirmed => 'В очереди';

  @override
  String get bkCompleted => 'Завершено';

  @override
  String get bkRejected => 'Чек отклонён';

  @override
  String get bkExpired => 'Бронь истекла';

  @override
  String get bkCancelledByDriver => 'Отменено вами';

  @override
  String get bkCancelledByCompany => 'Отменено компанией';

  @override
  String get bkNoShow => 'Неявка';

  @override
  String get bkReserve => 'Резерв';

  @override
  String get bkReserveOffered => 'Предложено место';

  @override
  String get bkOfferExpired => 'Предложение истекло';

  @override
  String get bkReserveLeft => 'Вне резерва';

  @override
  String get depPending => 'На проверке';

  @override
  String get depConfirmed => 'Внесён';

  @override
  String get depToRefund => 'К возврату';

  @override
  String get depRefunded => 'Возвращён';

  @override
  String get depForfeited => 'Удержан';

  @override
  String get depSettled => 'Зачтён в выплату';

  @override
  String get depRejected => 'Отклонён';

  @override
  String tripTitle(String number) {
    return 'Рейс · заказ №$number';
  }

  @override
  String get cars => 'Авто';

  @override
  String get carDocuments => 'Документы на авто';

  @override
  String get noCarsYet => 'Авто ещё не распределены';

  @override
  String get actToLoading => 'Еду на погрузку';

  @override
  String get actAtLoading => 'Я на погрузке';

  @override
  String get actLoaded => 'Погружен — видео и накладная';

  @override
  String get actArrived => 'Прибыл на выгрузку';

  @override
  String get actUnloaded => 'Выгружен — видео и накладная';

  @override
  String get actBorder => 'Граница пройдена';

  @override
  String get chooseCountry => 'В какую страну въехали?';

  @override
  String get trackingOn => 'Геолокация передаётся';

  @override
  String get trackingOff => 'Геолокация не передаётся';

  @override
  String pendingSync(String n) {
    return 'Ждут отправки: $n';
  }

  @override
  String get allSynced => 'Всё отправлено';

  @override
  String get locationPermissionNeeded =>
      'Разрешите доступ к геолокации «Всегда» — иначе клиент не увидит машину на карте';

  @override
  String get batteryHint =>
      'Отключите экономию батареи для приложения (Xiaomi, Huawei, Samsung), иначе телефон может остановить трекинг';

  @override
  String get openSettings => 'Открыть настройки';

  @override
  String get recordVideo => 'Видеофиксация';

  @override
  String recording(String s) {
    return 'Запись: $s с';
  }

  @override
  String get videoHint => 'Снимите машину с грузом целиком — до 15 секунд';

  @override
  String get startRecording => 'Начать запись';

  @override
  String get stopRecording => 'Остановить';

  @override
  String get retake => 'Переснять';

  @override
  String get useVideo => 'Отправить видео';

  @override
  String get mobileOnly => 'Эта функция доступна в мобильном приложении';

  @override
  String get callDispatcher => 'Позвонить диспетчеру';

  @override
  String get tsFormed => 'Сформирован';

  @override
  String get tsToLoading => 'Едет на погрузку';

  @override
  String get tsAtLoading => 'На погрузке';

  @override
  String get tsInTransit => 'В пути';

  @override
  String get tsArrived => 'Прибыл';

  @override
  String get tsUnloaded => 'Выгружен';

  @override
  String get tsDisputed => 'Спор';

  @override
  String get tsClosed => 'Закрыт';

  @override
  String get tsCancelled => 'Отменён';

  @override
  String get finance => 'Финансы';

  @override
  String get rate => 'Ставка';

  @override
  String get toPay => 'К выплате';

  @override
  String get payoutToPay => 'Ожидает выплаты';

  @override
  String get payoutPaid => 'Выплачено';

  @override
  String get myOrders => 'Мои заказы';

  @override
  String orderTitle(String number) {
    return 'Заказ №$number';
  }

  @override
  String get delivered => 'Доставлено';

  @override
  String get inTransitCount => 'В пути';

  @override
  String get trucks => 'Машины';

  @override
  String updatedAgo(String ago) {
    return 'Обновлено $ago';
  }

  @override
  String get noPosition => 'Нет данных о местоположении';

  @override
  String get timeline => 'Хронология';

  @override
  String get videos => 'Видео';

  @override
  String get loadingVideo => 'Видео погрузки';

  @override
  String get unloadingVideo => 'Видео выгрузки';

  @override
  String get disputePhoto => 'Фото претензии';

  @override
  String get acceptTrip => 'Принять рейс';

  @override
  String get rejectTrip => 'Отклонить';

  @override
  String get rejectHint => 'Опишите проблему';

  @override
  String get addPhotos => 'Добавить фото';

  @override
  String get acceptConfirm =>
      'Подтвердите, что все авто получены без претензий';

  @override
  String get waitingAcceptance => 'Ждёт вашей приёмки';

  @override
  String get decisionAccepted => 'Принято';

  @override
  String get decisionRejected => 'Отклонено';

  @override
  String get driver => 'Водитель';

  @override
  String get truck => 'Машина';

  @override
  String minutesAgo(String n) {
    return '$n мин назад';
  }

  @override
  String hoursAgo(String n) {
    return '$n ч назад';
  }

  @override
  String daysAgo(String n) {
    return '$n дн назад';
  }

  @override
  String get justNow => 'только что';

  @override
  String borderEvent(String country) {
    return 'Граница: $country';
  }

  @override
  String get osDraft => 'Черновик';

  @override
  String get osPublished => 'Идёт запись';

  @override
  String get osStaffed => 'Укомплектован';

  @override
  String get osInProgress => 'В работе';

  @override
  String get osCompleted => 'Завершён';

  @override
  String get osCancelled => 'Отменён';

  @override
  String get dashboard => 'Сводка';

  @override
  String get drivers => 'Водители';

  @override
  String get clients => 'Клиенты';

  @override
  String get orders => 'Заказы';

  @override
  String get monitoring => 'Мониторинг';

  @override
  String get disputes => 'Споры';

  @override
  String get deposits => 'Залоги';

  @override
  String get payouts => 'Выплаты';

  @override
  String get admin => 'Администрирование';

  @override
  String get audit => 'Журнал действий';

  @override
  String get dashAttention => 'Требует внимания';

  @override
  String get dashNothingPending => 'Без задач';

  @override
  String get dashDriversPending => 'Водители на проверке';

  @override
  String get dashReceipts => 'Чеки на проверке';

  @override
  String get dashDisputes => 'Открытые споры';

  @override
  String get dashAwaiting => 'Ждут приёмки клиентом';

  @override
  String get dashRefunds => 'Залоги к возврату';

  @override
  String get dashPayouts => 'Выплаты к выполнению';

  @override
  String get dashActiveTrips => 'Активные рейсы';

  @override
  String get dashStale => 'Нет связи с машиной';

  @override
  String get dashOpenOrders => 'Открытые заказы';

  @override
  String get approve => 'Принять';

  @override
  String get reject => 'Отклонить';

  @override
  String get block => 'Заблокировать';

  @override
  String get unblock => 'Разблокировать';

  @override
  String get blocked => 'Заблокирован';

  @override
  String get enterReason => 'Укажите причину';

  @override
  String get newClient => 'Новый клиент';

  @override
  String get companyName => 'Компания';

  @override
  String get contactName => 'Контактное лицо';

  @override
  String get addClientUser => 'Добавить пользователя клиента';

  @override
  String get newOrder => 'Новый заказ';

  @override
  String get client => 'Клиент';

  @override
  String get origin => 'Пункт погрузки';

  @override
  String get destination => 'Пункт выгрузки';

  @override
  String get transitCountries => 'Страны транзита (коды через запятую: UZ, TM)';

  @override
  String get loadingDate => 'Дата и время погрузки';

  @override
  String get notes => 'Примечание';

  @override
  String get publish => 'Опубликовать';

  @override
  String get unpublish => 'Снять с публикации';

  @override
  String get cancelOrder => 'Отменить заказ';

  @override
  String get reschedule => 'Перенести дату';

  @override
  String get importExcel => 'Импорт из Excel';

  @override
  String get downloadTemplate => 'Шаблон Excel';

  @override
  String get addCar => 'Добавить авто';

  @override
  String get vin => 'VIN';

  @override
  String get make => 'Марка';

  @override
  String get model => 'Модель';

  @override
  String get year => 'Год';

  @override
  String get color => 'Цвет';

  @override
  String importPreview(String bad, String ok) {
    return 'Строк: $ok, с ошибками: $bad';
  }

  @override
  String importDone(String n) {
    return 'Импортировано авто: $n';
  }

  @override
  String get uploadDocs => 'Загрузить документы';

  @override
  String get bulkDocsHint =>
      'Можно выбрать много файлов сразу: если имя файла начинается с VIN, он привяжется к авто автоматически';

  @override
  String unmatchedFiles(String files) {
    return 'Не удалось привязать: $files';
  }

  @override
  String get tabCars => 'Авто';

  @override
  String get tabQueue => 'Очередь';

  @override
  String get tabTrips => 'Рейсы';

  @override
  String get reserve => 'Резерв';

  @override
  String get receipt => 'Чек';

  @override
  String get confirmReceipt => 'Подтвердить залог';

  @override
  String get rejectReceipt => 'Отклонить чек';

  @override
  String get removeBooking => 'Снять с заказа';

  @override
  String get moveUp => 'Выше';

  @override
  String get moveDown => 'Ниже';

  @override
  String get moveCar => 'Переместить в рейс';

  @override
  String get manualMode => 'Ручное распределение';

  @override
  String get resetDistribution => 'Вернуть авто-распределение';

  @override
  String unassignedCars(String n) {
    return 'Не распределено авто: $n';
  }

  @override
  String get markNoShow => 'Неявка';

  @override
  String get manualStatus => 'Сменить статус вручную';

  @override
  String get closeTrip => 'Закрыть рейс';

  @override
  String get resolution => 'Решение по спору';

  @override
  String get tripRate => 'Ставка рейса';

  @override
  String get markRefunded => 'Отметить возврат';

  @override
  String get markPaid => 'Отметить выплату';

  @override
  String get exportPdf => 'PDF-отчёт';

  @override
  String get exportExcel => 'Выгрузить в Excel';

  @override
  String get documentTypes => 'Типы документов';

  @override
  String get locations => 'Пункты';

  @override
  String get staffUsers => 'Сотрудники';

  @override
  String get inviteStaff => 'Пригласить сотрудника';

  @override
  String get settingDeposit => 'Залог по умолчанию, ₸';

  @override
  String get settingFreeCancel => 'Бесплатная отмена, часов до погрузки';

  @override
  String get settingHold => 'Бронь места, минут';

  @override
  String get settingReserve => 'Ответ резервиста, часов';

  @override
  String get settingPayment => 'Реквизиты для оплаты залога';

  @override
  String get settingRetention => 'Хранение видео, месяцев';

  @override
  String get settingDispatcherPhone => 'Телефон диспетчера для водителей';

  @override
  String get nameRu => 'Название (RU)';

  @override
  String get nameKk => 'Название (KZ)';

  @override
  String get nameEn => 'Название (EN)';

  @override
  String get nameFa => 'Название (FA)';

  @override
  String get countryCode => 'Страна (код ISO)';

  @override
  String get latitude => 'Широта';

  @override
  String get longitude => 'Долгота';

  @override
  String get hasExpiry => 'Есть срок действия';

  @override
  String get requiredDoc => 'Обязательный';

  @override
  String get appliesTo => 'Относится к';

  @override
  String get pages => 'Фото / страниц';

  @override
  String get reportTrip => 'Отчёт по рейсу';

  @override
  String get reportOrder => 'Отчёт по заказу';

  @override
  String generatedAt(String date) {
    return 'Сформирован $date';
  }

  @override
  String get route => 'Маршрут';

  @override
  String get all => 'Все';

  @override
  String get action => 'Действие';

  @override
  String get user => 'Пользователь';

  @override
  String get when => 'Когда';

  @override
  String get closedByDispatcher => 'Закрыт диспетчером';

  @override
  String get track => 'Трек';

  @override
  String countPoints(String n) {
    return 'Точек: $n';
  }

  @override
  String get queueEmpty => 'Пока никто не записался';

  @override
  String get driverDocs => 'Документы водителя';

  @override
  String get sum => 'Сумма';

  @override
  String get noTrip => 'Рейс ещё не сформирован';

  @override
  String get pickFile => 'Выбрать файл';

  @override
  String get staleBadge => 'Нет данных';

  @override
  String get battery => 'Батарея';

  @override
  String get selectRole => 'Роль';

  @override
  String get errNotAllowed => 'Недостаточно прав';

  @override
  String get errNotEligible => 'Сначала пройдите проверку документов';

  @override
  String get errNoCapacity => 'Мест больше нет — можно встать в резерв';

  @override
  String get errAlreadyEngaged => 'У вас уже есть активная запись или рейс';

  @override
  String get errOrderNotOpen => 'Запись на этот заказ закрыта';

  @override
  String get errLoadingPassed => 'Время погрузки уже прошло';

  @override
  String get errHasCapacity => 'Есть свободные места — запишитесь напрямую';

  @override
  String get errBookingExpired => 'Время брони истекло';

  @override
  String get errInvalidPath => 'Ошибка загрузки файла';

  @override
  String get errInvalidState => 'Действие недоступно в текущем статусе';

  @override
  String get errInvalidTransition => 'Нельзя пропускать шаги';

  @override
  String get errVideoRequired => 'Сначала снимите видео';

  @override
  String get errVideoTooLong => 'Видео длиннее 15 секунд';

  @override
  String get errFileNotUploaded => 'Файл ещё не загрузился, попробуйте снова';

  @override
  String get errFileTooSmall => 'Файл пустой или повреждён, снимите заново';

  @override
  String get errInvalidFileType => 'Неверный тип файла: нужно видео или фото';

  @override
  String get errNoCars => 'В рейсе нет авто';

  @override
  String get errTripInProgress => 'Рейс уже начат — обратитесь к диспетчеру';

  @override
  String get errTripCancelled => 'Рейс отменён';

  @override
  String get errCommentRequired => 'Нужен комментарий';

  @override
  String get errReasonRequired => 'Укажите причину';

  @override
  String get errPhoneTaken => 'Этот номер уже зарегистрирован';

  @override
  String get errPasswordNotChanged =>
      'Новый пароль должен отличаться от временного';

  @override
  String get errAccountNotSaved => 'Аккаунт не сохранён, попробуйте ещё раз';

  @override
  String get errInvalidPhone => 'Неверный номер телефона';

  @override
  String get errCapacityExceeded => 'В автовозе нет свободного места';

  @override
  String get errCarLocked => 'Авто уже погружено — менять нельзя';

  @override
  String get errInvalidTrip => 'Неверный рейс';

  @override
  String get errHasBookings => 'В заказе есть активные записи';

  @override
  String get errOrderClosed => 'Заказ закрыт';

  @override
  String get errOrderLockedFields =>
      'Эти поля меняются только через «Перенести дату» / отмену';

  @override
  String get errTermsRequired => 'Нужно принять оферту';

  @override
  String get errDocExpired => 'Срок документа уже истёк';

  @override
  String get errValidation => 'Проверьте заполнение полей';

  @override
  String get errNotFound => 'Не найдено';

  @override
  String get errNetwork =>
      'Нет связи. Попробуйте позже — данные рейса отправятся сами';

  @override
  String get errTrackingInactive => 'Трекинг для рейса не активен';

  @override
  String get errInvalidList => 'Список изменился, обновите страницу';

  @override
  String get errUseRpc => 'Действие выполняется отдельной кнопкой';

  @override
  String get history => 'История';

  @override
  String get bkCancelledByDriverStaff => 'Отменено водителем';

  @override
  String holdUntil(String time) {
    return 'Бронь до $time';
  }

  @override
  String offerUntil(String time) {
    return 'Предложение действует до $time';
  }

  @override
  String get tabStaffLogin => 'Клиент / сотрудник';

  @override
  String get emailLabel => 'Email';

  @override
  String get passwordLabel => 'Пароль';

  @override
  String get passwordRepeat => 'Повторите пароль';

  @override
  String get firstLoginOrForgot => 'Первый вход или забыли пароль';

  @override
  String get sendCodeEmail => 'Отправить код на почту';

  @override
  String codeSentEmail(String email) {
    return 'Код отправлен на $email. Если письма нет, проверьте папку «Спам».';
  }

  @override
  String get codeFromEmail => 'Код из письма';

  @override
  String get newPassword => 'Новый пароль (минимум 8 символов)';

  @override
  String get setPasswordAndLogin => 'Сохранить пароль и войти';

  @override
  String get passwordsMismatch => 'Пароли не совпадают';

  @override
  String get passwordTooShort => 'Минимум 8 символов';

  @override
  String get invalidCredentials => 'Неверный email или пароль';

  @override
  String inviteSent(String email) {
    return 'Код для входа отправлен на $email';
  }

  @override
  String get staffLoginHint =>
      'Аккаунт создаёт диспетчер. Код для первого входа придёт на вашу почту.';

  @override
  String get sendLoginCode => 'Отправить код входа';

  @override
  String get contactPhoneOptional => 'Телефон для связи (необязательно)';

  @override
  String get errInvalidEmail => 'Неверный email';

  @override
  String get errEmailTaken => 'Этот email уже используется';

  @override
  String get dashEmptyTrips => 'Автовозы без авто';

  @override
  String get noCarsWarning => 'Нет авто — снимите водителя с возвратом залога';

  @override
  String get freePlacesLabel => 'Свободно мест';

  @override
  String get queueNoLabel => 'Номер в очереди';

  @override
  String get unassignedLabel => 'Не распределено';

  @override
  String get verificationStatus => 'Проверка документов';

  @override
  String get cargo => 'Груз';

  @override
  String get cargoKind => 'Вид груза';

  @override
  String get cargoKindCars => 'Авто';

  @override
  String get cargoKindGeneral => 'Другой груз';

  @override
  String get cargoName => 'Наименование груза';

  @override
  String get quantity => 'Количество';

  @override
  String get unit => 'Единица учёта';

  @override
  String get unitCar => 'авто';

  @override
  String get unitT => 'т';

  @override
  String get unitM3 => 'м³';

  @override
  String get unitPallet => 'палл.';

  @override
  String get unitTruck => 'маш.';

  @override
  String get unitTLong => 'Тонны';

  @override
  String get unitM3Long => 'Кубометры';

  @override
  String get unitPalletLong => 'Паллеты';

  @override
  String get unitTruckLong => 'Машины целиком';

  @override
  String get cargoWeight => 'Вес груза, т';

  @override
  String get cargoVolume => 'Объём груза, м³';

  @override
  String get dangerous => 'Опасный груз (ДОПОГ)';

  @override
  String get temperature => 'Температура';

  @override
  String get tempMin => 'Температура от, °C';

  @override
  String get tempMax => 'Температура до, °C';

  @override
  String tempRange(String from, String to) {
    return '$from…$to °C';
  }

  @override
  String get bodyType => 'Тип кузова';

  @override
  String get bodyTypes => 'Типы кузова';

  @override
  String get allowedBodies => 'Допустимые кузова';

  @override
  String get anyBody => 'Любой подходящий кузов';

  @override
  String get ratePerUnit => 'Ставка за единицу';

  @override
  String get planByTruck => 'План по машинам';

  @override
  String get plan => 'План';

  @override
  String get fact => 'Факт';

  @override
  String get editPlan => 'Изменить план';

  @override
  String planLeft(String n) {
    return 'Без машины: $n';
  }

  @override
  String get sealNo => 'Пломба №';

  @override
  String get loadedQty => 'Фактически погружено';

  @override
  String get loadedQtyHint => 'Необязательно: если отличается от плана';

  @override
  String get waybillPhotos => 'Фото накладной / CMR';

  @override
  String waybillHint(String max) {
    return 'Сфотографируйте накладную или CMR: от 1 до $max фото';
  }

  @override
  String get loadingWaybill => 'Накладная при погрузке';

  @override
  String get unloadingWaybill => 'Накладная при выгрузке';

  @override
  String get photosDone => 'Готово';

  @override
  String truckTakes(String qty) {
    return 'Ваша машина возьмёт до $qty';
  }

  @override
  String progressTrucks(String n, String total) {
    return 'В пути $n из $total машин';
  }

  @override
  String progressQty(String n, String total) {
    return '$n из $total';
  }

  @override
  String get pricesEnabled => 'Суммы в системе';

  @override
  String get pricesEnabledHint =>
      'Если выключить, ставки и выплаты не вводятся и никому не показываются, выплата отмечается как «Рассчитан». Залог работает как прежде.';

  @override
  String get settingWaybillMax => 'Фото накладной: максимум';

  @override
  String get markSettled => 'Отметить «Рассчитан»';

  @override
  String get payoutSettled => 'Рассчитан';

  @override
  String get payloadT => 'Грузоподъёмность, т';

  @override
  String get volumeM3 => 'Объём кузова, м³';

  @override
  String get palletsCount => 'Паллетомест';

  @override
  String get containerFt => 'Контейнер, футов';

  @override
  String get bodyFirstHint =>
      'Сначала выберите тип кузова: от него зависят поля и список документов';

  @override
  String get forDangerous => 'Для опасных грузов (ДОПОГ)';

  @override
  String get forBodies => 'Для кузовов (пусто — для всех)';

  @override
  String get temperatureBody => 'С температурным режимом';

  @override
  String get capacitiesToFill => 'Какие вместимости заполняет водитель';

  @override
  String get optionalDoc => 'Необязательный';

  @override
  String get code => 'Код';

  @override
  String get errBodyNotAllowed => 'Ваша машина не подходит для этого заказа';

  @override
  String get errAdrRequired =>
      'Нужно свидетельство ДОПОГ (ADR) — загрузите его в документах';

  @override
  String get errWaybillRequired => 'Сначала сфотографируйте накладную (CMR)';

  @override
  String get errPricesDisabled => 'Суммы в системе выключены';

  @override
  String get errTooManyPhotos => 'Слишком много фото';

  @override
  String get errNoCargo => 'В рейсе нет груза';

  @override
  String get errNotCarsOrder => 'В этом заказе нет списка авто';

  @override
  String get errNotGeneralOrder =>
      'План задаётся только для заказов «Другой груз»';

  @override
  String get capacityGeneric => 'Вместимость';

  @override
  String freeQty(String n) {
    return 'Свободно: $n';
  }

  @override
  String get freeQtyLabel => 'Свободно';

  @override
  String ratePerUnitOf(String unit) {
    return 'Ставка за $unit';
  }

  @override
  String get cameraUnavailable => 'Камера недоступна на этом устройстве';

  @override
  String get cameraDenied =>
      'Нет доступа к камере. Разрешите его в настройках телефона';

  @override
  String get debugTestFile => 'Тестовый файл (только отладка)';

  @override
  String get loadedTitle => 'Погружен';

  @override
  String get optionalField => 'Необязательно';

  @override
  String get pageNotFound => 'Такой страницы нет';

  @override
  String get goHome => 'На главную';

  @override
  String get deleteAccount => 'Удалить аккаунт';

  @override
  String get deleteAccountConfirm =>
      'Вход будет заблокирован сразу. Когда диспетчер закроет рейсы и расчёты, ваши личные данные и документы будут удалены, а финансовые записи останутся без имени. Отменить заявку нельзя.';

  @override
  String get deleteAccountDone => 'Заявка принята, вход заблокирован';

  @override
  String get deletionRequests => 'Удаление аккаунтов';

  @override
  String get anonymize => 'Обезличить';

  @override
  String get anonymizeConfirm =>
      'Личные данные и файлы документов будут удалены без возможности восстановления. Продолжить?';

  @override
  String get anonymized => 'Обезличен';

  @override
  String get deletionReady => 'Можно обезличить';

  @override
  String get blockerActiveBooking => 'Активная запись';

  @override
  String get blockerActiveTrip => 'Незавершённый рейс';

  @override
  String get blockerDepositOpen => 'Залог не закрыт';

  @override
  String get blockerPayoutOpen => 'Выплата не проведена';

  @override
  String get deletionRequestedText => 'Аккаунт удаляется по вашей заявке.';

  @override
  String get deduction => 'Удержание';

  @override
  String get deductionReason => 'Причина удержания';

  @override
  String deductionMax(String amount) {
    return 'Не больше $amount';
  }

  @override
  String get errDeductionTooLarge => 'Удержание больше суммы выплаты';

  @override
  String get errDeductionOnlyDispute =>
      'Удержание возможно только при закрытии спора';

  @override
  String get errDeletionBlocked => 'Сначала закройте рейсы и расчёты';

  @override
  String get errNoDeletionRequest => 'Нет заявки на удаление';

  @override
  String get errOtherTripActive => 'Сначала выгрузите текущий рейс';

  @override
  String get acceptOrder => 'Принять заказ';

  @override
  String get acceptOrderTitle => 'Принять заказ?';

  @override
  String acceptOrderText(String amount, String minutes) {
    return 'Заказ закрепится за вами. В течение $minutes мин переведите залог $amount и загрузите чек, иначе заказ уйдёт другим. Если откажетесь после загрузки чека, залог сгорит.';
  }

  @override
  String get orderTaken => 'Заказ уже взял другой водитель';

  @override
  String get cancelForfeit =>
      'Залог сгорит: после загрузки чека отказ без возврата. Заказчику придёт уведомление, заказ отдадут другому водителю.';

  @override
  String get cancelBeforeDeposit =>
      'Залог ещё не внесён, отказ бесплатный. Заказ снова увидят другие водители.';

  @override
  String get refuseOrder => 'Отказаться от заказа';

  @override
  String get managerTitle => 'Ваш менеджер';

  @override
  String get managerHint =>
      'Позвоните менеджеру: он скажет, куда и когда подъехать.';

  @override
  String get managerAfterDeposit =>
      'Номер менеджера появится после подтверждения залога.';

  @override
  String get callManager => 'Позвонить менеджеру';

  @override
  String get manager => 'Менеджер';

  @override
  String get managerNone => 'Не назначен';

  @override
  String get orderMode => 'Сценарий заказа';

  @override
  String get orderModeFirstCome => 'Кто первый принял, тот и везёт';

  @override
  String get orderModeQueue => 'Очередь по чекам и резерв';

  @override
  String get loadingTimeLock => 'Не брать заказ после времени погрузки';

  @override
  String get staffPhone => 'Телефон для водителей';

  @override
  String get errManagerNotStaff =>
      'Менеджером может быть только диспетчер или админ';

  @override
  String get errReserveDisabled =>
      'Резерв выключен: заказ берёт тот, кто первым примет';

  @override
  String get cancelRefundGranted =>
      'Залог вернётся: диспетчер разрешил отказ без потерь.';

  @override
  String get stgSearching => 'Ищем машины';

  @override
  String get stgFound => 'Машины найдены';

  @override
  String get stgToLoading => 'Едет на погрузку';

  @override
  String get stgInTransit => 'В пути';

  @override
  String get stgAtBorder => 'На границе';

  @override
  String get stgUnloading => 'На выгрузке';

  @override
  String get stgDelivered => 'Доставлено';

  @override
  String get stgCancelled => 'Отменён';

  @override
  String get ctyKZ => 'Казахстан';

  @override
  String get ctyUZ => 'Узбекистан';

  @override
  String get ctyKG => 'Кыргызстан';

  @override
  String get ctyTM => 'Туркменистан';

  @override
  String get ctyIR => 'Иран';

  @override
  String get ctyCN => 'Китай';

  @override
  String get ctyRU => 'Россия';

  @override
  String get ctyTJ => 'Таджикистан';

  @override
  String get ctyAZ => 'Азербайджан';

  @override
  String get ctyGE => 'Грузия';

  @override
  String get ctyTR => 'Турция';

  @override
  String get ctyAF => 'Афганистан';

  @override
  String trkWhereNow(String ago, String city, String country) {
    return '$country, около $city, $ago';
  }

  @override
  String trkLastPointAgo(String ago) {
    return 'Последняя точка: $ago';
  }

  @override
  String trkNoSignalSince(String city, String time) {
    return 'Нет связи с $time, последняя точка: $city';
  }

  @override
  String trkNoSignalSinceShort(String time) {
    return 'Нет связи с $time';
  }

  @override
  String trkAtCheckpointSince(String name, String time) {
    return 'На КПП $name с $time';
  }

  @override
  String trkCrossedInto(String country) {
    return 'Въехал в $country';
  }

  @override
  String trkCheckpoint(String name) {
    return 'КПП $name';
  }

  @override
  String trkHoursAtBorder(String hours) {
    return 'на границе $hours';
  }

  @override
  String trkHoursShort(String n) {
    return '$n ч';
  }

  @override
  String trkMinShort(String n) {
    return '$n мин';
  }

  @override
  String get trkLoadingPoint => 'Погрузка';

  @override
  String get trkUnloadingPoint => 'Выгрузка';

  @override
  String trkPassedAt(String time) {
    return 'Пройден $time';
  }

  @override
  String trkWaitingSince(String time) {
    return 'Стоит с $time';
  }

  @override
  String get trkNext => 'Следующий';

  @override
  String trkUsually(String hours) {
    return 'обычно $hours';
  }

  @override
  String trkEta(String dates) {
    return 'Прибудет примерно $dates';
  }

  @override
  String trkNextBorder(String checkpoint, String dir) {
    return 'Дальше: граница $dir, $checkpoint';
  }

  @override
  String trkNextUnloading(String city) {
    return 'Дальше: выгрузка, $city';
  }

  @override
  String get trkRouteNotReady => 'Маршрут ещё не построен';

  @override
  String get trkNoEvents => 'Отметок пока нет';

  @override
  String get trkSearching => 'Ищем машины…';

  @override
  String get trkAtCheckpointNow => 'На КПП';

  @override
  String get navBack => 'Назад';

  @override
  String get analytics => 'Аналитика';

  @override
  String tripCrumb(String plate) {
    return 'Рейс $plate';
  }

  @override
  String get checkpointsDirectory => 'Справочник КПП';

  @override
  String get orderNeed => 'Нужно';

  @override
  String get orderTakenCount => 'Взяли';

  @override
  String get orderMoving => 'В пути';

  @override
  String onTrucks(String n) {
    return 'на $n машинах';
  }

  @override
  String get moreActions => 'Ещё';

  @override
  String get searchTripsHint => 'Номер, водитель, заказ, клиент';

  @override
  String get sortProblemsFirst => 'Сначала проблемы';

  @override
  String get byCheckpoint => 'По КПП';

  @override
  String get onMap => 'На карте';

  @override
  String get longAtBorder => 'Долго на границе';

  @override
  String hoursAtCheckpoint(String h) {
    return '$h на КПП';
  }

  @override
  String usuallyHours(String h) {
    return 'обычно $h';
  }

  @override
  String sinceTime(String time) {
    return 'с $time';
  }

  @override
  String get nobodyAtBorder =>
      'Сейчас на границе никого нет. Машины появятся здесь, когда подъедут к КПП.';

  @override
  String get noTripsMatch =>
      'Ничего не нашлось. Сбросьте фильтры или измените поиск.';

  @override
  String get clearFilters => 'Сбросить фильтры';

  @override
  String get dashAtBorder => 'На границе сейчас';

  @override
  String dashAtBorderLongest(String checkpoint, String h) {
    return 'дольше всех $h на $checkpoint';
  }

  @override
  String get routeAuto => 'Автоматически по странам маршрута';

  @override
  String get routeEdit => 'Изменить маршрут';

  @override
  String get routePickHint =>
      'Отметьте КПП в порядке проезда. Ничего не отмечено — подберём автоматически.';

  @override
  String get routeResetAuto => 'Сбросить на авто';

  @override
  String get bordersTitle => 'Границы';

  @override
  String get colCheckpoint => 'КПП';

  @override
  String get colDirection => 'Откуда → куда';

  @override
  String get borderArrived => 'Прибыл';

  @override
  String get borderLeft => 'Убыл';

  @override
  String get hoursOnBorder => 'Часов на границе';

  @override
  String get exportBorders => 'Границы в Excel';

  @override
  String get noBordersYet => 'Границ пока нет';

  @override
  String weeksN(String n) {
    return '$n нед.';
  }

  @override
  String get weekCol => 'Неделя';

  @override
  String get crossingsCol => 'Переходов';

  @override
  String get avgHoursCol => 'Среднее, ч';

  @override
  String get maxHoursCol => 'Максимум, ч';

  @override
  String get tripsCol => 'Рейсов';

  @override
  String get avgTransitCol => 'В пути, дн.';

  @override
  String get avgBorderCol => 'На границах, ч';

  @override
  String get analyticsByRoute => 'По маршрутам';

  @override
  String get analyticsEmpty => 'Данных пока мало: нужно около месяца рейсов.';

  @override
  String get addCheckpoint => 'Добавить КПП';

  @override
  String get countryA => 'Страна A';

  @override
  String get countryB => 'Страна B';

  @override
  String get radiusKm => 'Радиус, км';

  @override
  String get checkpointActive => 'Активен';

  @override
  String get checkpointInactive => 'Выключен';

  @override
  String get noCheckpoints =>
      'КПП ещё нет. Добавьте первый — от него зависят схема маршрута и автоотметка границ.';

  @override
  String get settingBorderAutodetect => 'Автоотметка границ по GPS';

  @override
  String get settingBorderAutodetectHint =>
      'Машина в радиусе КПП — отмечаем прибытие, отъехала — переход границы';

  @override
  String get settingEtaEnabled => 'Примерный срок прибытия';

  @override
  String get settingEtaEnabledHint =>
      'Вне ТЗ: включает заказчик. Видят клиент и диспетчер';

  @override
  String get settingEtaKmh => 'Средняя скорость для срока, км/ч';

  @override
  String get settingEtaBorderHours => 'Часов на границе по умолчанию';

  @override
  String get settingStaleMinutes => '«Нет связи» через, мин';

  @override
  String get trackingSettings => 'Отслеживание и границы';

  @override
  String get mediaTitle => 'Фото и видео';

  @override
  String get trkShareLink => 'Поделиться ссылкой';

  @override
  String get trkRevokeLink => 'Отозвать ссылку';

  @override
  String get trkShareTitle => 'Ссылка для отслеживания';

  @override
  String get trkShareText =>
      'По ссылке без входа видно маршрут, машины и границы заказа. Цены, телефоны и документы не показываются.';

  @override
  String get trkLinkCopied => 'Ссылка скопирована';

  @override
  String get trkLinkRevoked => 'Ссылка отозвана, она больше не откроется';

  @override
  String get trkRevokeConfirm =>
      'Отозвать ссылку? По ней больше нельзя будет открыть заказ.';

  @override
  String trkDeliveredOf(String n, String total) {
    return 'Доставлено $n из $total';
  }

  @override
  String trkMovingN(String n) {
    return 'В пути: $n';
  }

  @override
  String trkPublicTitle(String number) {
    return 'Отслеживание заказа №$number';
  }

  @override
  String get trkPublicHint =>
      'Страница обновляется сама каждые несколько минут';

  @override
  String get errLinkInvalid =>
      'Ссылка не найдена или отозвана. Попросите отправителя прислать новую.';

  @override
  String get errLinkExpired => 'Ссылка больше не действует: заказ завершён.';

  @override
  String get trkSelectOrder =>
      'Выберите заказ слева, чтобы увидеть карту и машины';

  @override
  String get trkNoOrdersClient =>
      'Заказов пока нет. Когда диспетчер оформит ваш заказ, он появится здесь.';

  @override
  String get trkNoTrucksYet =>
      'Ищем машины — как только водитель возьмёт заказ, он появится здесь';

  @override
  String get trkNoMediaYet => 'Видео и фото накладной появятся после погрузки';

  @override
  String get trkLastBorder => 'Последняя граница';

  @override
  String trkAtCheckpointQ(String name) {
    return 'Вы на КПП $name?';
  }

  @override
  String get trkMarkPassed => 'Отметить прохождение';

  @override
  String get trkOtherBorder => 'Другая граница';

  @override
  String get trkRouteCheckpoints => 'КПП по маршруту';

  @override
  String trkBorderMarked(String name) {
    return 'Граница отмечена: $name';
  }

  @override
  String get trkBorderSheetTitle => 'Какую границу прошли?';

  @override
  String trkCondDeposit(String amount) {
    return 'Залог $amount — переведите по реквизитам после принятия';
  }

  @override
  String trkCondTime(String minutes) {
    return '$minutes мин на перевод и загрузку чека';
  }

  @override
  String get trkCondForfeit =>
      'Откажетесь после проверки чека — залог не вернётся';

  @override
  String get trkHoldToAccept => 'Удерживайте — принять заказ';

  @override
  String get trkHoldHint => 'Удерживайте кнопку секунду';

  @override
  String get trkDisplay => 'Экран';

  @override
  String get trkBigFont => 'Крупный шрифт';

  @override
  String get trkHighContrast => 'Высокий контраст';

  @override
  String get trkBigFontHint => 'Текст и кнопки крупнее — удобно в кабине';

  @override
  String get trkHighContrastHint =>
      'Ярче второстепенный текст — лучше видно на солнце';

  @override
  String get trkImportant => 'Важное';

  @override
  String get trkGeneral => 'Общие';

  @override
  String get trkNoNotifications =>
      'Уведомлений пока нет. Здесь появятся новости о ваших заказах и рейсах.';

  @override
  String get trkNoTripsDriver =>
      'Рейсов пока нет. Возьмите заказ во вкладке «Заказы».';

  @override
  String get trkNoCarsYet =>
      'Список авто появится, когда диспетчер распределит машины';

  @override
  String get trkWhereNowTitle => 'Где сейчас';

  @override
  String get trkOpenOrder => 'Открыть заказ';

  @override
  String trkShowMore(String n) {
    return 'Ещё $n';
  }

  @override
  String get settingNoGpsHours => '«Нет данных» о машине через, ч';

  @override
  String get ctyIntoKZ => 'Казахстан';

  @override
  String get ctyIntoUZ => 'Узбекистан';

  @override
  String get ctyIntoKG => 'Кыргызстан';

  @override
  String get ctyIntoTM => 'Туркменистан';

  @override
  String get ctyIntoIR => 'Иран';

  @override
  String get ctyIntoCN => 'Китай';

  @override
  String get ctyIntoRU => 'Россию';

  @override
  String get ctyIntoTJ => 'Таджикистан';

  @override
  String get ctyIntoAZ => 'Азербайджан';

  @override
  String get ctyIntoGE => 'Грузию';

  @override
  String get ctyIntoTR => 'Турцию';

  @override
  String get ctyIntoAF => 'Афганистан';

  @override
  String get trkNoOrdersDriver =>
      'Сейчас нет заказов для вашей машины. Когда появится подходящий, придёт уведомление; потяните вниз, чтобы обновить.';

  @override
  String get errDeletionRequested =>
      'Пользователь попросил удалить аккаунт, разблокировать нельзя';

  @override
  String get invalidPhoneOrPassword => 'Неверный телефон или пароль';

  @override
  String get driverLoginHint =>
      'Логин и пароль выдаёт диспетчер. Забыли пароль? Попросите диспетчера сбросить его.';

  @override
  String get changePassword => 'Сменить пароль';

  @override
  String get changeTempPasswordTitle => 'Придумайте свой пароль';

  @override
  String get changeTempPasswordText =>
      'Сейчас у вас временный пароль от диспетчера. Придумайте свой, чтобы входить могли только вы.';

  @override
  String get passwordChanged => 'Пароль изменён';

  @override
  String get addDriver => 'Добавить водителя';

  @override
  String get driverAccountCreated => 'Аккаунт водителя создан';

  @override
  String get driverPasswordReset => 'Пароль водителя сброшен';

  @override
  String get driverCredentialsText =>
      'Передайте водителю логин и временный пароль. При первом входе приложение попросит придумать свой пароль. Временный пароль больше не будет показан.';

  @override
  String get loginLabel => 'Логин';

  @override
  String get tempPassword => 'Временный пароль';

  @override
  String get resetPassword => 'Сбросить пароль';

  @override
  String get resetPasswordConfirm =>
      'Старый пароль перестанет работать, водитель выйдет из приложения на всех телефонах.';

  @override
  String get tempPasswordNotChanged => 'Временный пароль не сменён';

  @override
  String get copyLoginPassword => 'Скопировать логин и пароль';

  @override
  String credentialsCopyText(String login, String password) {
    return 'Вход в KVIN: логин $login, пароль $password';
  }

  @override
  String get newPasswordSame => 'Новый пароль должен отличаться от старого';

  @override
  String get gpsSuspect => 'Подозрительный GPS';

  @override
  String get gpsMocked => 'Телефон сообщил о приложении подмены геолокации';

  @override
  String gpsSpeedJump(String kmh) {
    return 'Скачок точки: $kmh км/ч, так грузовик не едет';
  }

  @override
  String get gpsChecked => 'Проверено';

  @override
  String get inbox => 'Входящие';

  @override
  String get inboxEmpty => 'Всё разобрано, ничего не ждёт';

  @override
  String get inboxReceipt => 'Чек залога на проверку';

  @override
  String get inboxDriverDocs => 'Документы водителя на проверку';

  @override
  String get inboxRefused => 'Водитель отказался после залога';

  @override
  String get inboxRefund => 'Вернуть залог водителю';

  @override
  String get inboxDispute => 'Спор по рейсу';

  @override
  String get inboxNoGps => 'Нет GPS от машины';

  @override
  String get tripNotes => 'Заметки диспетчера';

  @override
  String get addNote => 'Добавить заметку';

  @override
  String pickedCount(String n) {
    return 'Выбрано: $n';
  }

  @override
  String get etaLabel => 'Прибытие';

  @override
  String etaApprox(String time) {
    return 'примерно $time';
  }

  @override
  String kmLeft(String km) {
    return 'осталось $km км';
  }

  @override
  String get batterySettings => 'Настройки батареи';

  @override
  String get copyOrder => 'Создать похожий';
}
