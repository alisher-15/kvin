// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Kazakh (`kk`).
class LKk extends L {
  LKk([String locale = 'kk']) : super(locale);

  @override
  String get appTitle => 'KVIN';

  @override
  String get save => 'Сақтау';

  @override
  String get cancel => 'Бас тарту';

  @override
  String get close => 'Жабу';

  @override
  String get confirm => 'Растау';

  @override
  String get retry => 'Қайталау';

  @override
  String get next => 'Келесі';

  @override
  String get done => 'Дайын';

  @override
  String get edit => 'Өзгерту';

  @override
  String get delete => 'Жою';

  @override
  String get add => 'Қосу';

  @override
  String get search => 'Іздеу';

  @override
  String get refresh => 'Жаңарту';

  @override
  String get yes => 'Иә';

  @override
  String get no => 'Жоқ';

  @override
  String get loading => 'Жүктелуде…';

  @override
  String get errorGeneric => 'Бірдеңе дұрыс болмады';

  @override
  String get noData => 'Әзірге бос';

  @override
  String get required => 'Міндетті өріс';

  @override
  String get language => 'Тіл';

  @override
  String get logout => 'Шығу';

  @override
  String get notifications => 'Хабарламалар';

  @override
  String get markAllRead => 'Барлығын оқу';

  @override
  String get call => 'Қоңырау шалу';

  @override
  String get open => 'Ашу';

  @override
  String get details => 'Толығырақ';

  @override
  String get comment => 'Түсініктеме';

  @override
  String get reason => 'Себеп';

  @override
  String get status => 'Мәртебе';

  @override
  String get total => 'Барлығы';

  @override
  String get phone => 'Телефон';

  @override
  String get settings => 'Баптаулар';

  @override
  String get copy => 'Көшіру';

  @override
  String get copied => 'Көшірілді';

  @override
  String get saved => 'Сақталды';

  @override
  String get filterAll => 'Барлығы';

  @override
  String get profile => 'Профиль';

  @override
  String get download => 'Жүктеп алу';

  @override
  String get loginTitle => 'Кіру';

  @override
  String get loginSubtitle => 'Автокөлік пен жүк тасымалы';

  @override
  String get phoneLabel => 'Телефон нөмірі';

  @override
  String get sendCode => 'Кодты алу';

  @override
  String codeSentTo(String phone) {
    return 'Код $phone нөміріне жіберілді';
  }

  @override
  String get codeLabel => 'SMS-тегі код';

  @override
  String get signIn => 'Кіру';

  @override
  String get changePhone => 'Нөмірді өзгерту';

  @override
  String get resendCode => 'Кодты қайта жіберу';

  @override
  String get invalidCode => 'Код қате немесе ескірген';

  @override
  String get blockedTitle => 'Қолжетімділік бұғатталды';

  @override
  String get blockedText => 'Аккаунтыңыз бұғатталды. Диспетчерге хабарласыңыз.';

  @override
  String get roleDriver => 'Жүргізуші';

  @override
  String get roleClient => 'Клиент';

  @override
  String get roleDispatcher => 'Диспетчер';

  @override
  String get roleAdmin => 'Әкімші';

  @override
  String get onboardingTitle => 'Жүргізушіні тіркеу';

  @override
  String get stepProfile => 'Профиль';

  @override
  String get stepTruck => 'Көлік және шанақ';

  @override
  String get stepDocuments => 'Құжаттар';

  @override
  String get fullName => 'Аты-жөні';

  @override
  String get citizenship => 'Азаматтығы';

  @override
  String get extraContact => 'Қосымша байланыс (WhatsApp / Telegram)';

  @override
  String get acceptTerms =>
      'Мен жария офертаны (кепіл ережелерін қоса) қабылдаймын және дербес деректерді өңдеуге келісім беремін';

  @override
  String get tractorPlate => 'Тартқыштың мемлекеттік нөмірі';

  @override
  String get trailerPlate => 'Тіркеменің мемлекеттік нөмірі';

  @override
  String get truckModel => 'Маркасы / моделі';

  @override
  String get capacity => 'Сыйымдылығы, көлік';

  @override
  String get documentsHint =>
      'Әр құжатты суретке түсіріңіз. Диспетчер оларды әдетте бір күн ішінде тексереді.';

  @override
  String get takePhoto => 'Камера';

  @override
  String get fromGallery => 'Галерея / файл';

  @override
  String get expiresAt => 'Жарамдылық мерзімі';

  @override
  String docPages(String n) {
    return 'Фото: $n';
  }

  @override
  String get submit => 'Жіберу';

  @override
  String get verifIncomplete =>
      'Профильді, автовозды және барлық құжаттарды толтырыңыз';

  @override
  String get verifPending => 'Құжаттар тексерілуде';

  @override
  String get verifRejected => 'Қабылданбаған құжаттар бар';

  @override
  String get verifExpired => 'Құжаттың мерзімі өтті';

  @override
  String get verifVerified => 'Тексерілді';

  @override
  String get docPending => 'Тексерілуде';

  @override
  String get docApproved => 'Қабылданды';

  @override
  String get docRejected => 'Қабылданбады';

  @override
  String get docMissing => 'Жүктелмеген';

  @override
  String rejectReasonText(String reason) {
    return 'Себебі: $reason';
  }

  @override
  String get tabOrders => 'Тапсырыстар';

  @override
  String get tabMyTrips => 'Менің рейстерім';

  @override
  String get noOrders => 'Қазір сіздің көлігіңізге ашық тапсырыс жоқ';

  @override
  String get loadingAt => 'Тиеу';

  @override
  String carsCount(String n) {
    return 'Көлік: $n';
  }

  @override
  String freePlaces(String n) {
    return 'Бос орын: $n';
  }

  @override
  String get onlyReserve => 'Орын жоқ — тек резерв';

  @override
  String get ratePerCar => 'Бір көлікке ставка';

  @override
  String get deposit => 'Кепіл';

  @override
  String reserveCount(String n) {
    return 'Резервте: $n';
  }

  @override
  String get transit => 'Транзит';

  @override
  String get bookAction => 'Жазылу';

  @override
  String get joinReserve => 'Резервке тұру';

  @override
  String get completeVerification =>
      'Тапсырыстарға жазылу үшін құжаттарды тексеруден өтіңіз';

  @override
  String bookingTitle(String number) {
    return '№$number тапсырысқа жазылу';
  }

  @override
  String holdTimer(String time) {
    return 'Орын тағы $time брондалған';
  }

  @override
  String payDeposit(String amount) {
    return '$amount кепілін аударып, чекті жүктеңіз';
  }

  @override
  String get paymentDetails => 'Аударым деректемелері';

  @override
  String get uploadReceipt => 'Чекті жүктеу';

  @override
  String get replaceReceipt => 'Чекті ауыстыру';

  @override
  String get receiptOnReview => 'Чек диспетчерде тексерілуде';

  @override
  String queueNo(String n) {
    return 'Сіз кезекте №$n';
  }

  @override
  String reserveNo(String n) {
    return 'Сіз резервте №$n';
  }

  @override
  String get reserveOfferTitle => 'Сізге орын ұсынылды!';

  @override
  String offerTimer(String time) {
    return 'Кепілді $time ішінде төлеңіз';
  }

  @override
  String get cancelBooking => 'Жазылудан бас тарту';

  @override
  String get leaveReserve => 'Резервтен шығу';

  @override
  String get cancelConfirmTitle => 'Жазылудан бас тарту керек пе?';

  @override
  String cancelRefundYes(String deadline) {
    return 'Кепіл қайтарылады: $deadline дейін тегін бас тартуға болады.';
  }

  @override
  String cancelRefundNo(String deadline) {
    return 'Кепіл қайтарылмайды: тегін бас тарту $deadline дейін ғана мүмкін еді.';
  }

  @override
  String get cancelNoDeposit => 'Кепіл әлі енгізілмеген — бас тарту зардапсыз.';

  @override
  String freeCancelUntil(String deadline) {
    return 'Тегін бас тарту $deadline дейін';
  }

  @override
  String get bkHold => 'Бронь';

  @override
  String get bkOnReview => 'Чек тексерілуде';

  @override
  String get bkConfirmed => 'Кезекте';

  @override
  String get bkCompleted => 'Аяқталды';

  @override
  String get bkRejected => 'Чек қабылданбады';

  @override
  String get bkExpired => 'Бронь мерзімі өтті';

  @override
  String get bkCancelledByDriver => 'Сіз бас тарттыңыз';

  @override
  String get bkCancelledByCompany => 'Компания бас тартты';

  @override
  String get bkNoShow => 'Келмеді';

  @override
  String get bkReserve => 'Резерв';

  @override
  String get bkReserveOffered => 'Орын ұсынылды';

  @override
  String get bkOfferExpired => 'Ұсыныс мерзімі өтті';

  @override
  String get bkReserveLeft => 'Резервтен тыс';

  @override
  String get depPending => 'Тексерілуде';

  @override
  String get depConfirmed => 'Енгізілді';

  @override
  String get depToRefund => 'Қайтаруға';

  @override
  String get depRefunded => 'Қайтарылды';

  @override
  String get depForfeited => 'Ұсталды';

  @override
  String get depSettled => 'Төлемге есептелді';

  @override
  String get depRejected => 'Қабылданбады';

  @override
  String tripTitle(String number) {
    return 'Рейс · тапсырыс №$number';
  }

  @override
  String get cars => 'Көліктер';

  @override
  String get carDocuments => 'Көлік құжаттары';

  @override
  String get noCarsYet => 'Көліктер әлі бөлінбеген';

  @override
  String get actToLoading => 'Тиеуге бара жатырмын';

  @override
  String get actAtLoading => 'Мен тиеудемін';

  @override
  String get actLoaded => 'Тиелді — видео және жүкқұжат';

  @override
  String get actArrived => 'Түсіруге келдім';

  @override
  String get actUnloaded => 'Түсірілді — видео және жүкқұжат';

  @override
  String get actBorder => 'Шекарадан өттім';

  @override
  String get chooseCountry => 'Қай елге кірдіңіз?';

  @override
  String get trackingOn => 'Геолокация жіберілуде';

  @override
  String get trackingOff => 'Геолокация жіберілмейді';

  @override
  String pendingSync(String n) {
    return 'Жіберуді күтуде: $n';
  }

  @override
  String get allSynced => 'Барлығы жіберілді';

  @override
  String get locationPermissionNeeded =>
      'Геолокацияға «Әрдайым» рұқсат беріңіз — әйтпесе клиент көлікті картадан көрмейді';

  @override
  String get batteryHint =>
      'Қолданба үшін батареяны үнемдеуді өшіріңіз (Xiaomi, Huawei, Samsung), әйтпесе телефон трекингті тоқтатуы мүмкін';

  @override
  String get openSettings => 'Баптауларды ашу';

  @override
  String get recordVideo => 'Бейнетіркеу';

  @override
  String recording(String s) {
    return 'Жазба: $s с';
  }

  @override
  String get videoHint => 'Көлікті жүгімен толық түсіріңіз — 15 секундқа дейін';

  @override
  String get startRecording => 'Жазуды бастау';

  @override
  String get stopRecording => 'Тоқтату';

  @override
  String get retake => 'Қайта түсіру';

  @override
  String get useVideo => 'Видеоны жіберу';

  @override
  String get mobileOnly => 'Бұл функция мобильді қолданбада қолжетімді';

  @override
  String get callDispatcher => 'Диспетчерге қоңырау шалу';

  @override
  String get tsFormed => 'Құрылды';

  @override
  String get tsToLoading => 'Тиеуге бара жатыр';

  @override
  String get tsAtLoading => 'Тиеуде';

  @override
  String get tsInTransit => 'Жолда';

  @override
  String get tsArrived => 'Келді';

  @override
  String get tsUnloaded => 'Түсірілді';

  @override
  String get tsDisputed => 'Дау';

  @override
  String get tsClosed => 'Жабылды';

  @override
  String get tsCancelled => 'Тоқтатылды';

  @override
  String get finance => 'Қаржы';

  @override
  String get rate => 'Ставка';

  @override
  String get toPay => 'Төлеуге';

  @override
  String get payoutToPay => 'Төлемді күтуде';

  @override
  String get payoutPaid => 'Төленді';

  @override
  String get myOrders => 'Менің тапсырыстарым';

  @override
  String orderTitle(String number) {
    return 'Тапсырыс №$number';
  }

  @override
  String get delivered => 'Жеткізілді';

  @override
  String get inTransitCount => 'Жолда';

  @override
  String get trucks => 'Жүк көліктері';

  @override
  String updatedAgo(String ago) {
    return 'Жаңартылды $ago';
  }

  @override
  String get noPosition => 'Орналасқан жері туралы дерек жоқ';

  @override
  String get timeline => 'Хронология';

  @override
  String get videos => 'Видео';

  @override
  String get loadingVideo => 'Тиеу видеосы';

  @override
  String get unloadingVideo => 'Түсіру видеосы';

  @override
  String get disputePhoto => 'Талап фотосы';

  @override
  String get acceptTrip => 'Рейсті қабылдау';

  @override
  String get rejectTrip => 'Қабылдамау';

  @override
  String get rejectHint => 'Мәселені сипаттаңыз';

  @override
  String get addPhotos => 'Фото қосу';

  @override
  String get acceptConfirm => 'Барлық көлік талапсыз алынғанын растаңыз';

  @override
  String get waitingAcceptance => 'Сіздің қабылдауыңызды күтуде';

  @override
  String get decisionAccepted => 'Қабылданды';

  @override
  String get decisionRejected => 'Қабылданбады';

  @override
  String get driver => 'Жүргізуші';

  @override
  String get truck => 'Жүк көлігі';

  @override
  String minutesAgo(String n) {
    return '$n мин бұрын';
  }

  @override
  String hoursAgo(String n) {
    return '$n сағ бұрын';
  }

  @override
  String daysAgo(String n) {
    return '$n күн бұрын';
  }

  @override
  String get justNow => 'жаңа ғана';

  @override
  String borderEvent(String country) {
    return 'Шекара: $country';
  }

  @override
  String get osDraft => 'Жоба';

  @override
  String get osPublished => 'Жазылу жүріп жатыр';

  @override
  String get osStaffed => 'Жасақталды';

  @override
  String get osInProgress => 'Орындалуда';

  @override
  String get osCompleted => 'Аяқталды';

  @override
  String get osCancelled => 'Тоқтатылды';

  @override
  String get dashboard => 'Жиынтық';

  @override
  String get drivers => 'Жүргізушілер';

  @override
  String get clients => 'Клиенттер';

  @override
  String get orders => 'Тапсырыстар';

  @override
  String get monitoring => 'Мониторинг';

  @override
  String get disputes => 'Даулар';

  @override
  String get deposits => 'Кепілдер';

  @override
  String get payouts => 'Төлемдер';

  @override
  String get admin => 'Әкімшілік';

  @override
  String get audit => 'Әрекеттер журналы';

  @override
  String get dashAttention => 'Назар аударуды қажет етеді';

  @override
  String get dashNothingPending => 'Тапсырма жоқ';

  @override
  String get dashDriversPending => 'Тексерудегі жүргізушілер';

  @override
  String get dashReceipts => 'Тексерудегі чектер';

  @override
  String get dashDisputes => 'Ашық даулар';

  @override
  String get dashAwaiting => 'Клиент қабылдауын күтуде';

  @override
  String get dashRefunds => 'Қайтарылатын кепілдер';

  @override
  String get dashPayouts => 'Орындалатын төлемдер';

  @override
  String get dashActiveTrips => 'Белсенді рейстер';

  @override
  String get dashStale => 'Көлікпен байланыс жоқ';

  @override
  String get dashOpenOrders => 'Ашық тапсырыстар';

  @override
  String get approve => 'Қабылдау';

  @override
  String get reject => 'Қабылдамау';

  @override
  String get block => 'Бұғаттау';

  @override
  String get unblock => 'Бұғаттан шығару';

  @override
  String get blocked => 'Бұғатталған';

  @override
  String get enterReason => 'Себебін көрсетіңіз';

  @override
  String get newClient => 'Жаңа клиент';

  @override
  String get companyName => 'Компания';

  @override
  String get contactName => 'Байланыс тұлғасы';

  @override
  String get addClientUser => 'Клиент пайдаланушысын қосу';

  @override
  String get newOrder => 'Жаңа тапсырыс';

  @override
  String get client => 'Клиент';

  @override
  String get origin => 'Тиеу пункті';

  @override
  String get destination => 'Түсіру пункті';

  @override
  String get transitCountries => 'Транзит елдері (кодтар үтір арқылы: UZ, TM)';

  @override
  String get loadingDate => 'Тиеу күні мен уақыты';

  @override
  String get notes => 'Ескертпе';

  @override
  String get publish => 'Жариялау';

  @override
  String get unpublish => 'Жариялауды алып тастау';

  @override
  String get cancelOrder => 'Тапсырыстан бас тарту';

  @override
  String get reschedule => 'Күнін ауыстыру';

  @override
  String get importExcel => 'Excel-ден импорттау';

  @override
  String get downloadTemplate => 'Excel үлгісі';

  @override
  String get addCar => 'Көлік қосу';

  @override
  String get vin => 'VIN';

  @override
  String get make => 'Маркасы';

  @override
  String get model => 'Моделі';

  @override
  String get year => 'Жылы';

  @override
  String get color => 'Түсі';

  @override
  String importPreview(String bad, String ok) {
    return 'Жолдар: $ok, қателері барлар: $bad';
  }

  @override
  String importDone(String n) {
    return 'Импортталған көліктер: $n';
  }

  @override
  String get uploadDocs => 'Құжаттарды жүктеу';

  @override
  String get bulkDocsHint =>
      'Бірден көп файл таңдауға болады: файл аты VIN-нен басталса, ол көлікке автоматты түрде байланады';

  @override
  String unmatchedFiles(String files) {
    return 'Байланбаған файлдар: $files';
  }

  @override
  String get tabCars => 'Көліктер';

  @override
  String get tabQueue => 'Кезек';

  @override
  String get tabTrips => 'Рейстер';

  @override
  String get reserve => 'Резерв';

  @override
  String get receipt => 'Чек';

  @override
  String get confirmReceipt => 'Кепілді растау';

  @override
  String get rejectReceipt => 'Чекті қабылдамау';

  @override
  String get removeBooking => 'Тапсырыстан алып тастау';

  @override
  String get moveUp => 'Жоғары';

  @override
  String get moveDown => 'Төмен';

  @override
  String get moveCar => 'Рейске ауыстыру';

  @override
  String get manualMode => 'Қолмен бөлу';

  @override
  String get resetDistribution => 'Автоматты бөлуді қайтару';

  @override
  String unassignedCars(String n) {
    return 'Бөлінбеген көліктер: $n';
  }

  @override
  String get markNoShow => 'Келмеді';

  @override
  String get manualStatus => 'Мәртебені қолмен өзгерту';

  @override
  String get closeTrip => 'Рейсті жабу';

  @override
  String get resolution => 'Дау бойынша шешім';

  @override
  String get tripRate => 'Рейс ставкасы';

  @override
  String get markRefunded => 'Қайтаруды белгілеу';

  @override
  String get markPaid => 'Төлемді белгілеу';

  @override
  String get exportPdf => 'PDF-есеп';

  @override
  String get exportExcel => 'Excel-ге шығару';

  @override
  String get documentTypes => 'Құжат түрлері';

  @override
  String get locations => 'Пункттер';

  @override
  String get staffUsers => 'Қызметкерлер';

  @override
  String get inviteStaff => 'Қызметкерді шақыру';

  @override
  String get settingDeposit => 'Әдепкі кепіл, ₸';

  @override
  String get settingFreeCancel => 'Тегін бас тарту, тиеуге дейін сағат';

  @override
  String get settingHold => 'Орынды брондау, минут';

  @override
  String get settingReserve => 'Резервшінің жауабы, сағат';

  @override
  String get settingPayment => 'Кепілді төлеу деректемелері';

  @override
  String get settingRetention => 'Видеоны сақтау, ай';

  @override
  String get settingDispatcherPhone =>
      'Жүргізушілерге арналған диспетчер телефоны';

  @override
  String get nameRu => 'Атауы (RU)';

  @override
  String get nameKk => 'Атауы (KZ)';

  @override
  String get nameEn => 'Атауы (EN)';

  @override
  String get nameFa => 'Атауы (FA)';

  @override
  String get countryCode => 'Ел (ISO коды)';

  @override
  String get latitude => 'Ендік';

  @override
  String get longitude => 'Бойлық';

  @override
  String get hasExpiry => 'Жарамдылық мерзімі бар';

  @override
  String get requiredDoc => 'Міндетті';

  @override
  String get appliesTo => 'Қатысты';

  @override
  String get pages => 'Фото / бет';

  @override
  String get reportTrip => 'Рейс бойынша есеп';

  @override
  String get reportOrder => 'Тапсырыс бойынша есеп';

  @override
  String generatedAt(String date) {
    return '$date жасалды';
  }

  @override
  String get route => 'Бағыт';

  @override
  String get all => 'Барлығы';

  @override
  String get action => 'Әрекет';

  @override
  String get user => 'Пайдаланушы';

  @override
  String get when => 'Қашан';

  @override
  String get closedByDispatcher => 'Диспетчер жапты';

  @override
  String get track => 'Трек';

  @override
  String countPoints(String n) {
    return 'Нүктелер: $n';
  }

  @override
  String get queueEmpty => 'Әзірге ешкім жазылмады';

  @override
  String get driverDocs => 'Жүргізуші құжаттары';

  @override
  String get sum => 'Сома';

  @override
  String get noTrip => 'Рейс әлі құрылмаған';

  @override
  String get pickFile => 'Файлды таңдау';

  @override
  String get staleBadge => 'Дерек жоқ';

  @override
  String get battery => 'Батарея';

  @override
  String get selectRole => 'Рөл';

  @override
  String get errNotAllowed => 'Құқық жеткіліксіз';

  @override
  String get errNotEligible => 'Алдымен құжаттарды тексеруден өтіңіз';

  @override
  String get errNoCapacity => 'Орын қалмады — резервке тұруға болады';

  @override
  String get errAlreadyEngaged => 'Сізде белсенді жазылу немесе рейс бар';

  @override
  String get errOrderNotOpen => 'Бұл тапсырысқа жазылу жабық';

  @override
  String get errLoadingPassed => 'Тиеу уақыты өтіп кетті';

  @override
  String get errHasCapacity => 'Бос орындар бар — тікелей жазылыңыз';

  @override
  String get errBookingExpired => 'Бронь уақыты бітті';

  @override
  String get errInvalidPath => 'Файлды жүктеу қатесі';

  @override
  String get errInvalidState => 'Ағымдағы мәртебеде әрекет қолжетімсіз';

  @override
  String get errInvalidTransition => 'Қадамдарды өткізіп жіберуге болмайды';

  @override
  String get errVideoRequired => 'Алдымен видео түсіріңіз';

  @override
  String get errVideoTooLong => 'Видео 15 секундтан ұзақ';

  @override
  String get errFileNotUploaded => 'Файл әлі жүктелмеді, қайта көріңіз';

  @override
  String get errFileTooSmall => 'Файл бос немесе бүлінген, қайта түсіріңіз';

  @override
  String get errInvalidFileType =>
      'Файл түрі дұрыс емес: бейне немесе фото керек';

  @override
  String get errNoCars => 'Рейсте көлік жоқ';

  @override
  String get errTripInProgress => 'Рейс басталды — диспетчерге хабарласыңыз';

  @override
  String get errTripCancelled => 'Рейс тоқтатылды';

  @override
  String get errCommentRequired => 'Түсініктеме қажет';

  @override
  String get errReasonRequired => 'Себебін көрсетіңіз';

  @override
  String get errPhoneTaken => 'Бұл нөмір тіркелген';

  @override
  String get errPasswordNotChanged =>
      'Жаңа құпиясөз уақытшадан өзгеше болуы керек';

  @override
  String get errAccountNotSaved => 'Аккаунт сақталмады, қайталап көріңіз';

  @override
  String get errInvalidPhone => 'Телефон нөмірі қате';

  @override
  String get errCapacityExceeded => 'Автовозда бос орын жоқ';

  @override
  String get errCarLocked => 'Көлік тиелген — өзгертуге болмайды';

  @override
  String get errInvalidTrip => 'Рейс қате';

  @override
  String get errHasBookings => 'Тапсырыста белсенді жазылулар бар';

  @override
  String get errOrderClosed => 'Тапсырыс жабық';

  @override
  String get errOrderLockedFields =>
      'Бұл өрістер тек «Күнін ауыстыру» / бас тарту арқылы өзгереді';

  @override
  String get errTermsRequired => 'Офертаны қабылдау қажет';

  @override
  String get errDocExpired => 'Құжаттың мерзімі өтіп кеткен';

  @override
  String get errValidation => 'Өрістердің толтырылуын тексеріңіз';

  @override
  String get errNotFound => 'Табылмады';

  @override
  String get errNetwork =>
      'Байланыс жоқ. Кейінірек көріңіз — рейс деректері өздігінен жіберіледі';

  @override
  String get errTrackingInactive => 'Рейс үшін трекинг белсенді емес';

  @override
  String get errInvalidList => 'Тізім өзгерді, бетті жаңартыңыз';

  @override
  String get errUseRpc => 'Әрекет бөлек батырмамен орындалады';

  @override
  String get history => 'Тарих';

  @override
  String get bkCancelledByDriverStaff => 'Жүргізуші бас тартты';

  @override
  String holdUntil(String time) {
    return 'Бронь $time дейін';
  }

  @override
  String offerUntil(String time) {
    return 'Ұсыныс $time дейін жарамды';
  }

  @override
  String get tabStaffLogin => 'Клиент / қызметкер';

  @override
  String get emailLabel => 'Email';

  @override
  String get passwordLabel => 'Құпиясөз';

  @override
  String get passwordRepeat => 'Құпиясөзді қайталаңыз';

  @override
  String get firstLoginOrForgot =>
      'Алғашқы кіру немесе құпиясөзді ұмыттыңыз ба';

  @override
  String get sendCodeEmail => 'Кодты поштаға жіберу';

  @override
  String codeSentEmail(String email) {
    return 'Код $email поштасына жіберілді. Хат болмаса, «Спам» қалтасын тексеріңіз.';
  }

  @override
  String get codeFromEmail => 'Хаттағы код';

  @override
  String get newPassword => 'Жаңа құпиясөз (кемінде 8 таңба)';

  @override
  String get setPasswordAndLogin => 'Құпиясөзді сақтап, кіру';

  @override
  String get passwordsMismatch => 'Құпиясөздер сәйкес емес';

  @override
  String get passwordTooShort => 'Кемінде 8 таңба';

  @override
  String get invalidCredentials => 'Email немесе құпиясөз қате';

  @override
  String inviteSent(String email) {
    return 'Кіру коды $email поштасына жіберілді';
  }

  @override
  String get staffLoginHint =>
      'Аккаунтты диспетчер жасайды. Алғашқы кіру коды поштаңызға келеді.';

  @override
  String get sendLoginCode => 'Кіру кодын жіберу';

  @override
  String get contactPhoneOptional => 'Байланыс телефоны (міндетті емес)';

  @override
  String get errInvalidEmail => 'Email қате';

  @override
  String get errEmailTaken => 'Бұл email қолданылып жүр';

  @override
  String get dashEmptyTrips => 'Көліксіз автовоздар';

  @override
  String get noCarsWarning =>
      'Көлік жоқ — жүргізушіні кепілді қайтарып алып тастаңыз';

  @override
  String get freePlacesLabel => 'Бос орын';

  @override
  String get queueNoLabel => 'Кезектегі нөмір';

  @override
  String get unassignedLabel => 'Бөлінбеген';

  @override
  String get verificationStatus => 'Құжаттарды тексеру';

  @override
  String get cargo => 'Жүк';

  @override
  String get cargoKind => 'Жүк түрі';

  @override
  String get cargoKindCars => 'Автокөліктер';

  @override
  String get cargoKindGeneral => 'Басқа жүк';

  @override
  String get cargoName => 'Жүк атауы';

  @override
  String get quantity => 'Саны';

  @override
  String get unit => 'Есеп бірлігі';

  @override
  String get unitCar => 'көлік';

  @override
  String get unitT => 'т';

  @override
  String get unitM3 => 'м³';

  @override
  String get unitPallet => 'палл.';

  @override
  String get unitTruck => 'көл.';

  @override
  String get unitTLong => 'Тонна';

  @override
  String get unitM3Long => 'Текше метр';

  @override
  String get unitPalletLong => 'Паллеттер';

  @override
  String get unitTruckLong => 'Толық көліктер';

  @override
  String get cargoWeight => 'Жүк салмағы, т';

  @override
  String get cargoVolume => 'Жүк көлемі, м³';

  @override
  String get dangerous => 'Қауіпті жүк (ДОПОГ)';

  @override
  String get temperature => 'Температура';

  @override
  String get tempMin => 'Температура бастап, °C';

  @override
  String get tempMax => 'Температура дейін, °C';

  @override
  String tempRange(String from, String to) {
    return '$from…$to °C';
  }

  @override
  String get bodyType => 'Шанақ түрі';

  @override
  String get bodyTypes => 'Шанақ түрлері';

  @override
  String get allowedBodies => 'Рұқсат етілген шанақтар';

  @override
  String get anyBody => 'Кез келген лайық шанақ';

  @override
  String get ratePerUnit => 'Бірлікке ставка';

  @override
  String get planByTruck => 'Көліктер бойынша жоспар';

  @override
  String get plan => 'Жоспар';

  @override
  String get fact => 'Нақты';

  @override
  String get editPlan => 'Жоспарды өзгерту';

  @override
  String planLeft(String n) {
    return 'Көліксіз: $n';
  }

  @override
  String get sealNo => 'Пломба №';

  @override
  String get loadedQty => 'Нақты тиелді';

  @override
  String get loadedQtyHint => 'Міндетті емес: жоспардан өзгеше болса';

  @override
  String get waybillPhotos => 'Жүкқұжат / CMR фотосы';

  @override
  String waybillHint(String max) {
    return 'Жүкқұжатты немесе CMR-ді суретке түсіріңіз: 1-ден $max-ге дейін';
  }

  @override
  String get loadingWaybill => 'Тиеу кезіндегі жүкқұжат';

  @override
  String get unloadingWaybill => 'Түсіру кезіндегі жүкқұжат';

  @override
  String get photosDone => 'Дайын';

  @override
  String truckTakes(String qty) {
    return 'Сіздің көлігіңіз $qty дейін алады';
  }

  @override
  String progressTrucks(String n, String total) {
    return 'Жолда $total көліктің $n';
  }

  @override
  String progressQty(String n, String total) {
    return '$total ішінен $n';
  }

  @override
  String get pricesEnabled => 'Жүйедегі сомалар';

  @override
  String get pricesEnabledHint =>
      'Өшірсеңіз, ставкалар мен төлемдер енгізілмейді және ешкімге көрсетілмейді, төлем «Есеп айырысылды» деп белгіленеді. Кепіл бұрынғыдай жұмыс істейді.';

  @override
  String get settingWaybillMax => 'Жүкқұжат фотосы: ең көбі';

  @override
  String get markSettled => '«Есеп айырысылды» деп белгілеу';

  @override
  String get payoutSettled => 'Есеп айырысылды';

  @override
  String get payloadT => 'Жүк көтергіштігі, т';

  @override
  String get volumeM3 => 'Шанақ көлемі, м³';

  @override
  String get palletsCount => 'Паллет орны';

  @override
  String get containerFt => 'Контейнер, фут';

  @override
  String get bodyFirstHint =>
      'Алдымен шанақ түрін таңдаңыз: өрістер мен құжаттар тізімі соған байланысты';

  @override
  String get forDangerous => 'Қауіпті жүктер үшін (ДОПОГ)';

  @override
  String get forBodies => 'Шанақтар үшін (бос — барлығына)';

  @override
  String get temperatureBody => 'Температуралық режиммен';

  @override
  String get capacitiesToFill => 'Жүргізуші қандай сыйымдылықты толтырады';

  @override
  String get optionalDoc => 'Міндетті емес';

  @override
  String get code => 'Код';

  @override
  String get errBodyNotAllowed =>
      'Сіздің көлігіңіз бұл тапсырысқа сәйкес келмейді';

  @override
  String get errAdrRequired =>
      'ДОПОГ (ADR) куәлігі қажет — құжаттарға жүктеңіз';

  @override
  String get errWaybillRequired => 'Алдымен жүкқұжатты (CMR) суретке түсіріңіз';

  @override
  String get errPricesDisabled => 'Жүйедегі сомалар өшірілген';

  @override
  String get errTooManyPhotos => 'Фото тым көп';

  @override
  String get errNoCargo => 'Рейсте жүк жоқ';

  @override
  String get errNotCarsOrder => 'Бұл тапсырыста көліктер тізімі жоқ';

  @override
  String get errNotGeneralOrder => 'Жоспар тек «Басқа жүк» тапсырыстары үшін';

  @override
  String get capacityGeneric => 'Сыйымдылық';

  @override
  String freeQty(String n) {
    return 'Бос: $n';
  }

  @override
  String get freeQtyLabel => 'Бос';

  @override
  String ratePerUnitOf(String unit) {
    return '$unit үшін ставка';
  }

  @override
  String get cameraUnavailable => 'Бұл құрылғыда камера қолжетімсіз';

  @override
  String get cameraDenied =>
      'Камераға рұқсат жоқ. Телефон баптауларында рұқсат беріңіз';

  @override
  String get debugTestFile => 'Тест файлы (тек жөндеу)';

  @override
  String get loadedTitle => 'Тиелді';

  @override
  String get optionalField => 'Міндетті емес';

  @override
  String get pageNotFound => 'Мұндай бет жоқ';

  @override
  String get goHome => 'Басты бетке';

  @override
  String get deleteAccount => 'Аккаунтты жою';

  @override
  String get deleteAccountConfirm =>
      'Кіру бірден бұғатталады. Диспетчер рейстер мен есеп айырысуды жапқан соң, жеке деректеріңіз бен құжаттарыңыз жойылады, ал қаржылық жазбалар атаусыз қалады. Өтінімді болдырмау мүмкін емес.';

  @override
  String get deleteAccountDone => 'Өтінім қабылданды, кіру бұғатталды';

  @override
  String get deletionRequests => 'Аккаунттарды жою';

  @override
  String get anonymize => 'Иесіздендіру';

  @override
  String get anonymizeConfirm =>
      'Жеке деректер мен құжат файлдары қайтарылмастай жойылады. Жалғастыру керек пе?';

  @override
  String get anonymized => 'Иесіздендірілді';

  @override
  String get deletionReady => 'Иесіздендіруге болады';

  @override
  String get blockerActiveBooking => 'Белсенді жазылу';

  @override
  String get blockerActiveTrip => 'Аяқталмаған рейс';

  @override
  String get blockerDepositOpen => 'Кепіл жабылмаған';

  @override
  String get blockerPayoutOpen => 'Төлем жасалмаған';

  @override
  String get deletionRequestedText =>
      'Аккаунт сіздің өтініміңіз бойынша жойылуда.';

  @override
  String get deduction => 'Ұстап қалу';

  @override
  String get deductionReason => 'Ұстап қалу себебі';

  @override
  String deductionMax(String amount) {
    return '$amount аспауы керек';
  }

  @override
  String get errDeductionTooLarge => 'Ұстап қалу төлем сомасынан көп';

  @override
  String get errDeductionOnlyDispute => 'Ұстап қалу тек дауды жапқанда мүмкін';

  @override
  String get errDeletionBlocked => 'Алдымен рейстер мен есеп айырысуды жабыңыз';

  @override
  String get errNoDeletionRequest => 'Жою туралы өтінім жоқ';

  @override
  String get errOtherTripActive => 'Алдымен ағымдағы рейсті түсіріңіз';

  @override
  String get acceptOrder => 'Тапсырысты қабылдау';

  @override
  String get acceptOrderTitle => 'Тапсырысты қабылдайсыз ба?';

  @override
  String acceptOrderText(String amount, String minutes) {
    return 'Тапсырыс сізге бекітіледі. $minutes мин ішінде $amount кепілді аударып, чекті жүктеңіз, әйтпесе тапсырыс басқаларға кетеді. Чекті жүктегеннен кейін бас тартсаңыз, кепіл күйіп кетеді.';
  }

  @override
  String get orderTaken => 'Тапсырысты басқа жүргізуші алды';

  @override
  String get cancelForfeit =>
      'Кепіл күйеді: чек жүктелгеннен кейін бас тарту қайтарымсыз. Тапсырыс берушіге хабарлама барады, тапсырыс басқа жүргізушіге беріледі.';

  @override
  String get cancelBeforeDeposit =>
      'Кепіл әлі енгізілмеген, бас тарту тегін. Тапсырысты басқа жүргізушілер қайта көреді.';

  @override
  String get refuseOrder => 'Тапсырыстан бас тарту';

  @override
  String get managerTitle => 'Сіздің менеджеріңіз';

  @override
  String get managerHint =>
      'Менеджерге қоңырау шалыңыз: ол қайда және қашан келу керектігін айтады.';

  @override
  String get managerAfterDeposit =>
      'Менеджердің нөмірі кепіл расталғаннан кейін көрінеді.';

  @override
  String get callManager => 'Менеджерге қоңырау шалу';

  @override
  String get manager => 'Менеджер';

  @override
  String get managerNone => 'Тағайындалмаған';

  @override
  String get orderMode => 'Тапсырыс сценарийі';

  @override
  String get orderModeFirstCome => 'Кім бірінші қабылдаса, сол тасиды';

  @override
  String get orderModeQueue => 'Чектер бойынша кезек және резерв';

  @override
  String get loadingTimeLock => 'Тиеу уақытынан кейін тапсырыс алмау';

  @override
  String get staffPhone => 'Жүргізушілерге арналған телефон';

  @override
  String get errManagerNotStaff =>
      'Менеджер тек диспетчер немесе әкімші бола алады';

  @override
  String get errReserveDisabled =>
      'Резерв өшірулі: тапсырысты бірінші қабылдаған алады';

  @override
  String get cancelRefundGranted =>
      'Кепіл қайтарылады: диспетчер шығынсыз бас тартуға рұқсат берді.';

  @override
  String get stgSearching => 'Көліктер ізделуде';

  @override
  String get stgFound => 'Көліктер табылды';

  @override
  String get stgToLoading => 'Тиеуге бара жатыр';

  @override
  String get stgInTransit => 'Жолда';

  @override
  String get stgAtBorder => 'Шекарада';

  @override
  String get stgUnloading => 'Түсіруде';

  @override
  String get stgDelivered => 'Жеткізілді';

  @override
  String get stgCancelled => 'Бас тартылды';

  @override
  String get ctyKZ => 'Қазақстан';

  @override
  String get ctyUZ => 'Өзбекстан';

  @override
  String get ctyKG => 'Қырғызстан';

  @override
  String get ctyTM => 'Түрікменстан';

  @override
  String get ctyIR => 'Иран';

  @override
  String get ctyCN => 'Қытай';

  @override
  String get ctyRU => 'Ресей';

  @override
  String get ctyTJ => 'Тәжікстан';

  @override
  String get ctyAZ => 'Әзербайжан';

  @override
  String get ctyGE => 'Грузия';

  @override
  String get ctyTR => 'Түркия';

  @override
  String get ctyAF => 'Ауғанстан';

  @override
  String trkWhereNow(String ago, String city, String country) {
    return '$country, $city маңында, $ago';
  }

  @override
  String trkLastPointAgo(String ago) {
    return 'Соңғы нүкте: $ago';
  }

  @override
  String trkNoSignalSince(String city, String time) {
    return '$time бастап байланыс жоқ, соңғы нүкте: $city';
  }

  @override
  String trkNoSignalSinceShort(String time) {
    return '$time бастап байланыс жоқ';
  }

  @override
  String trkAtCheckpointSince(String name, String time) {
    return '$name өткізу пунктінде, $time бастап';
  }

  @override
  String trkCrossedInto(String country) {
    return '$country кірді';
  }

  @override
  String trkCheckpoint(String name) {
    return '$name өткізу пункті';
  }

  @override
  String trkHoursAtBorder(String hours) {
    return 'шекарада $hours';
  }

  @override
  String trkHoursShort(String n) {
    return '$n сағ';
  }

  @override
  String trkMinShort(String n) {
    return '$n мин';
  }

  @override
  String get trkLoadingPoint => 'Тиеу';

  @override
  String get trkUnloadingPoint => 'Түсіру';

  @override
  String trkPassedAt(String time) {
    return '$time өтті';
  }

  @override
  String trkWaitingSince(String time) {
    return '$time бастап тұр';
  }

  @override
  String get trkNext => 'Келесі';

  @override
  String trkUsually(String hours) {
    return 'әдетте $hours';
  }

  @override
  String trkEta(String dates) {
    return 'Шамамен $dates жетеді';
  }

  @override
  String trkNextBorder(String checkpoint, String dir) {
    return 'Әрі қарай: шекара $dir, $checkpoint';
  }

  @override
  String trkNextUnloading(String city) {
    return 'Әрі қарай: түсіру, $city';
  }

  @override
  String get trkRouteNotReady => 'Бағыт әлі құрылмаған';

  @override
  String get trkNoEvents => 'Әзірге белгілер жоқ';

  @override
  String get trkSearching => 'Көліктер ізделуде…';

  @override
  String get trkAtCheckpointNow => 'Өткізу пунктінде';

  @override
  String get navBack => 'Артқа';

  @override
  String get analytics => 'Аналитика';

  @override
  String tripCrumb(String plate) {
    return 'Рейс $plate';
  }

  @override
  String get checkpointsDirectory => 'ӨБП анықтамалығы';

  @override
  String get orderNeed => 'Керек';

  @override
  String get orderTakenCount => 'Алды';

  @override
  String get orderMoving => 'Жолда';

  @override
  String onTrucks(String n) {
    return '$n көлікте';
  }

  @override
  String get moreActions => 'Тағы';

  @override
  String get searchTripsHint => 'Нөмір, жүргізуші, тапсырыс, клиент';

  @override
  String get sortProblemsFirst => 'Алдымен мәселелер';

  @override
  String get byCheckpoint => 'ӨБП бойынша';

  @override
  String get onMap => 'Картада';

  @override
  String get longAtBorder => 'Шекарада ұзақ';

  @override
  String hoursAtCheckpoint(String h) {
    return 'ӨБП-да $h';
  }

  @override
  String usuallyHours(String h) {
    return 'әдетте $h';
  }

  @override
  String sinceTime(String time) {
    return '$time бастап';
  }

  @override
  String get nobodyAtBorder =>
      'Қазір шекарада ешкім жоқ. Көліктер ӨБП-ға жеткенде осында шығады.';

  @override
  String get noTripsMatch =>
      'Ештеңе табылмады. Сүзгілерді тастаңыз немесе іздеуді өзгертіңіз.';

  @override
  String get clearFilters => 'Сүзгілерді тастау';

  @override
  String get dashAtBorder => 'Қазір шекарада';

  @override
  String dashAtBorderLongest(String checkpoint, String h) {
    return 'ең ұзағы $h — $checkpoint';
  }

  @override
  String get routeAuto => 'Бағыт елдері бойынша автоматты';

  @override
  String get routeEdit => 'Бағытты өзгерту';

  @override
  String get routePickHint =>
      'ӨБП-ларды өту ретімен белгілеңіз. Ештеңе белгіленбесе — автоматты таңдаймыз.';

  @override
  String get routeResetAuto => 'Автоға қайтару';

  @override
  String get bordersTitle => 'Шекаралар';

  @override
  String get colCheckpoint => 'ӨБП';

  @override
  String get colDirection => 'Қайдан → қайда';

  @override
  String get borderArrived => 'Келді';

  @override
  String get borderLeft => 'Кетті';

  @override
  String get hoursOnBorder => 'Шекарада сағат';

  @override
  String get exportBorders => 'Шекаралар Excel-ге';

  @override
  String get noBordersYet => 'Әзірге шекара жоқ';

  @override
  String weeksN(String n) {
    return '$n апта';
  }

  @override
  String get weekCol => 'Апта';

  @override
  String get crossingsCol => 'Өтулер';

  @override
  String get avgHoursCol => 'Орташа, сағ';

  @override
  String get maxHoursCol => 'Ең көбі, сағ';

  @override
  String get tripsCol => 'Рейстер';

  @override
  String get avgTransitCol => 'Жолда, күн';

  @override
  String get avgBorderCol => 'Шекараларда, сағ';

  @override
  String get analyticsByRoute => 'Бағыттар бойынша';

  @override
  String get analyticsEmpty => 'Деректер әзірге аз: шамамен бір ай рейс керек.';

  @override
  String get addCheckpoint => 'ӨБП қосу';

  @override
  String get countryA => 'А елі';

  @override
  String get countryB => 'Б елі';

  @override
  String get radiusKm => 'Радиус, км';

  @override
  String get checkpointActive => 'Белсенді';

  @override
  String get checkpointInactive => 'Өшірулі';

  @override
  String get noCheckpoints =>
      'ӨБП әлі жоқ. Біріншісін қосыңыз — бағыт сызбасы мен шекараны автобелгілеу соған байланысты.';

  @override
  String get settingBorderAutodetect => 'GPS бойынша шекараны автобелгілеу';

  @override
  String get settingBorderAutodetectHint =>
      'Көлік ӨБП радиусында — келуін белгілейміз, кетсе — шекарадан өтті';

  @override
  String get settingEtaEnabled => 'Шамамен жету мерзімі';

  @override
  String get settingEtaEnabledHint =>
      'ТТ-дан тыс: тапсырыс беруші қосады. Клиент пен диспетчер көреді';

  @override
  String get settingEtaKmh => 'Мерзім үшін орташа жылдамдық, км/сағ';

  @override
  String get settingEtaBorderHours => 'Әдепкі шекарада сағат';

  @override
  String get settingStaleMinutes => '«Байланыс жоқ» — неше минуттан кейін';

  @override
  String get trackingSettings => 'Бақылау және шекаралар';

  @override
  String get mediaTitle => 'Фото және видео';

  @override
  String get trkShareLink => 'Сілтемемен бөлісу';

  @override
  String get trkRevokeLink => 'Сілтемені кері қайтарып алу';

  @override
  String get trkShareTitle => 'Бақылау сілтемесі';

  @override
  String get trkShareText =>
      'Сілтеме арқылы кірусіз тапсырыстың бағыты, көліктері мен шекаралары көрінеді. Бағалар, телефондар мен құжаттар көрсетілмейді.';

  @override
  String get trkLinkCopied => 'Сілтеме көшірілді';

  @override
  String get trkLinkRevoked => 'Сілтеме кері қайтарылды, ол енді ашылмайды';

  @override
  String get trkRevokeConfirm =>
      'Сілтемені кері қайтарасыз ба? Ол арқылы тапсырысты енді ашу мүмкін болмайды.';

  @override
  String trkDeliveredOf(String n, String total) {
    return '$total ішінен $n жеткізілді';
  }

  @override
  String trkMovingN(String n) {
    return 'Жолда: $n';
  }

  @override
  String trkPublicTitle(String number) {
    return '№$number тапсырысты бақылау';
  }

  @override
  String get trkPublicHint => 'Бет бірнеше минут сайын өздігінен жаңарады';

  @override
  String get errLinkInvalid =>
      'Сілтеме табылмады немесе кері қайтарылды. Жіберушіден жаңасын сұраңыз.';

  @override
  String get errLinkExpired => 'Сілтеме енді жарамсыз: тапсырыс аяқталды.';

  @override
  String get trkSelectOrder =>
      'Карта мен көліктерді көру үшін сол жақтан тапсырысты таңдаңыз';

  @override
  String get trkNoOrdersClient =>
      'Әзірге тапсырыс жоқ. Диспетчер тапсырысыңызды рәсімдегенде, ол осында пайда болады.';

  @override
  String get trkNoTrucksYet =>
      'Көліктер ізделуде — жүргізуші тапсырысты алған бойда, ол осында көрінеді';

  @override
  String get trkNoMediaYet =>
      'Видео мен жүкқұжат фотосы тиеуден кейін пайда болады';

  @override
  String get trkLastBorder => 'Соңғы шекара';

  @override
  String trkAtCheckpointQ(String name) {
    return '$name өткізу пунктіндесіз бе?';
  }

  @override
  String get trkMarkPassed => 'Өткенін белгілеу';

  @override
  String get trkOtherBorder => 'Басқа шекара';

  @override
  String get trkRouteCheckpoints => 'Бағыт бойынша өткізу пункттері';

  @override
  String trkBorderMarked(String name) {
    return 'Шекара белгіленді: $name';
  }

  @override
  String get trkBorderSheetTitle => 'Қай шекарадан өттіңіз?';

  @override
  String trkCondDeposit(String amount) {
    return 'Кепіл $amount — қабылдағаннан кейін деректемелер бойынша аударыңыз';
  }

  @override
  String trkCondTime(String minutes) {
    return 'Аударым мен чекті жүктеуге $minutes мин';
  }

  @override
  String get trkCondForfeit =>
      'Чек тексерілгеннен кейін бас тартсаңыз — кепіл қайтарылмайды';

  @override
  String get trkHoldToAccept => 'Ұстап тұрыңыз — тапсырысты қабылдау';

  @override
  String get trkHoldHint => 'Батырманы бір секунд ұстап тұрыңыз';

  @override
  String get trkDisplay => 'Экран';

  @override
  String get trkBigFont => 'Ірі қаріп';

  @override
  String get trkHighContrast => 'Жоғары контраст';

  @override
  String get trkBigFontHint => 'Мәтін мен батырмалар ірірек — кабинада ыңғайлы';

  @override
  String get trkHighContrastHint =>
      'Қосалқы мәтін жарығырақ — күн астында жақсы көрінеді';

  @override
  String get trkImportant => 'Маңызды';

  @override
  String get trkGeneral => 'Жалпы';

  @override
  String get trkNoNotifications =>
      'Әзірге хабарламалар жоқ. Мұнда тапсырыстар мен рейстер туралы жаңалықтар шығады.';

  @override
  String get trkNoTripsDriver =>
      'Әзірге рейстер жоқ. «Тапсырыстар» қойындысынан тапсырыс алыңыз.';

  @override
  String get trkNoCarsYet => 'Көліктер тізімі диспетчер бөлгенде пайда болады';

  @override
  String get trkWhereNowTitle => 'Қазір қайда';

  @override
  String get trkOpenOrder => 'Тапсырысты ашу';

  @override
  String trkShowMore(String n) {
    return 'Тағы $n';
  }

  @override
  String get settingNoGpsHours =>
      'Көлік туралы «Дерек жоқ» — неше сағаттан кейін';

  @override
  String get ctyIntoKZ => 'Қазақстанға';

  @override
  String get ctyIntoUZ => 'Өзбекстанға';

  @override
  String get ctyIntoKG => 'Қырғызстанға';

  @override
  String get ctyIntoTM => 'Түрікменстанға';

  @override
  String get ctyIntoIR => 'Иранға';

  @override
  String get ctyIntoCN => 'Қытайға';

  @override
  String get ctyIntoRU => 'Ресейге';

  @override
  String get ctyIntoTJ => 'Тәжікстанға';

  @override
  String get ctyIntoAZ => 'Әзербайжанға';

  @override
  String get ctyIntoGE => 'Грузияға';

  @override
  String get ctyIntoTR => 'Түркияға';

  @override
  String get ctyIntoAF => 'Ауғанстанға';

  @override
  String get trkNoOrdersDriver =>
      'Қазір көлігіңізге тапсырыс жоқ. Лайықтысы шыққанда хабарлама келеді; жаңарту үшін төмен тартыңыз.';

  @override
  String get errDeletionRequested =>
      'Пайдаланушы аккаунтты жоюды сұрады, бұғаттан шығаруға болмайды';

  @override
  String get invalidPhoneOrPassword => 'Телефон немесе құпиясөз қате';

  @override
  String get driverLoginHint =>
      'Логин мен құпиясөзді диспетчер береді. Құпиясөзді ұмыттыңыз ба? Диспетчерден оны қалпына келтіруді сұраңыз.';

  @override
  String get changePassword => 'Құпиясөзді ауыстыру';

  @override
  String get changeTempPasswordTitle => 'Өз құпиясөзіңізді ойлап табыңыз';

  @override
  String get changeTempPasswordText =>
      'Қазір сізде диспетчер берген уақытша құпиясөз. Тек өзіңіз кіре алуыңыз үшін өз құпиясөзіңізді ойлап табыңыз.';

  @override
  String get passwordChanged => 'Құпиясөз өзгертілді';

  @override
  String get addDriver => 'Жүргізуші қосу';

  @override
  String get driverAccountCreated => 'Жүргізуші аккаунты құрылды';

  @override
  String get driverPasswordReset => 'Жүргізуші құпиясөзі қалпына келтірілді';

  @override
  String get driverCredentialsText =>
      'Жүргізушіге логин мен уақытша құпиясөзді беріңіз. Алғаш кіргенде қолданба өз құпиясөзін ойлап табуды сұрайды. Уақытша құпиясөз қайта көрсетілмейді.';

  @override
  String get loginLabel => 'Логин';

  @override
  String get tempPassword => 'Уақытша құпиясөз';

  @override
  String get resetPassword => 'Құпиясөзді қалпына келтіру';

  @override
  String get resetPasswordConfirm =>
      'Ескі құпиясөз жұмыс істемейді, жүргізуші барлық телефондағы қолданбадан шығады.';

  @override
  String get tempPasswordNotChanged => 'Уақытша құпиясөз ауыстырылмаған';

  @override
  String get copyLoginPassword => 'Логин мен құпиясөзді көшіру';

  @override
  String credentialsCopyText(String login, String password) {
    return 'KVIN-ге кіру: логин $login, құпиясөз $password';
  }

  @override
  String get newPasswordSame => 'Жаңа құпиясөз ескісінен өзгеше болуы керек';

  @override
  String get gpsSuspect => 'Күдікті GPS';

  @override
  String get gpsMocked =>
      'Телефон геолокацияны алмастыру қолданбасы туралы хабарлады';

  @override
  String gpsSpeedJump(String kmh) {
    return 'Нүкте секірісі: $kmh км/сағ, жүк көлігі бұлай жүрмейді';
  }

  @override
  String get gpsChecked => 'Тексерілді';

  @override
  String get inbox => 'Кіріс';

  @override
  String get inboxEmpty => 'Бәрі қаралды, ештеңе күтпейді';

  @override
  String get inboxReceipt => 'Тексеруге кепілақы чегі';

  @override
  String get inboxDriverDocs => 'Жүргізуші құжаттары тексеруге';

  @override
  String get inboxRefused => 'Жүргізуші кепілақыдан кейін бас тартты';

  @override
  String get inboxRefund => 'Жүргізушіге кепілақыны қайтару';

  @override
  String get inboxDispute => 'Рейс бойынша дау';

  @override
  String get inboxNoGps => 'Көліктен GPS жоқ';

  @override
  String get tripNotes => 'Диспетчер жазбалары';

  @override
  String get addNote => 'Жазба қосу';

  @override
  String pickedCount(String n) {
    return 'Таңдалды: $n';
  }

  @override
  String get etaLabel => 'Келу';

  @override
  String etaApprox(String time) {
    return 'шамамен $time';
  }

  @override
  String kmLeft(String km) {
    return '$km км қалды';
  }

  @override
  String get batterySettings => 'Батарея баптаулары';

  @override
  String get copyOrder => 'Ұқсасын жасау';
}
