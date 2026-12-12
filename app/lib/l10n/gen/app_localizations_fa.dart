// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Persian (`fa`).
class LFa extends L {
  LFa([String locale = 'fa']) : super(locale);

  @override
  String get appTitle => 'KVIN';

  @override
  String get save => 'ذخیره';

  @override
  String get cancel => 'انصراف';

  @override
  String get close => 'بستن';

  @override
  String get confirm => 'تأیید';

  @override
  String get retry => 'تلاش دوباره';

  @override
  String get next => 'بعدی';

  @override
  String get done => 'انجام شد';

  @override
  String get edit => 'ویرایش';

  @override
  String get delete => 'حذف';

  @override
  String get add => 'افزودن';

  @override
  String get search => 'جستجو';

  @override
  String get refresh => 'به‌روزرسانی';

  @override
  String get yes => 'بله';

  @override
  String get no => 'خیر';

  @override
  String get loading => 'در حال بارگذاری…';

  @override
  String get errorGeneric => 'مشکلی پیش آمد';

  @override
  String get noData => 'هنوز موردی نیست';

  @override
  String get required => 'الزامی';

  @override
  String get language => 'زبان';

  @override
  String get logout => 'خروج';

  @override
  String get notifications => 'اعلان‌ها';

  @override
  String get markAllRead => 'خواندن همه';

  @override
  String get call => 'تماس';

  @override
  String get open => 'باز کردن';

  @override
  String get details => 'جزئیات';

  @override
  String get comment => 'توضیح';

  @override
  String get reason => 'دلیل';

  @override
  String get status => 'وضعیت';

  @override
  String get total => 'جمع';

  @override
  String get phone => 'تلفن';

  @override
  String get settings => 'تنظیمات';

  @override
  String get copy => 'کپی';

  @override
  String get copied => 'کپی شد';

  @override
  String get saved => 'ذخیره شد';

  @override
  String get filterAll => 'همه';

  @override
  String get profile => 'پروفایل';

  @override
  String get download => 'دانلود';

  @override
  String get loginTitle => 'ورود';

  @override
  String get loginSubtitle => 'حمل خودرو و بار';

  @override
  String get phoneLabel => 'شماره تلفن';

  @override
  String get sendCode => 'دریافت کد';

  @override
  String codeSentTo(String phone) {
    return 'کد به $phone ارسال شد';
  }

  @override
  String get codeLabel => 'کد پیامک';

  @override
  String get signIn => 'ورود';

  @override
  String get changePhone => 'تغییر شماره';

  @override
  String get resendCode => 'ارسال دوباره کد';

  @override
  String get invalidCode => 'کد نامعتبر یا منقضی است';

  @override
  String get blockedTitle => 'دسترسی مسدود شد';

  @override
  String get blockedText => 'حساب شما مسدود شده است. با اپراتور تماس بگیرید.';

  @override
  String get roleDriver => 'راننده';

  @override
  String get roleClient => 'مشتری';

  @override
  String get roleDispatcher => 'اپراتور';

  @override
  String get roleAdmin => 'مدیر';

  @override
  String get onboardingTitle => 'ثبت‌نام راننده';

  @override
  String get stepProfile => 'پروفایل';

  @override
  String get stepTruck => 'کامیون و بدنه';

  @override
  String get stepDocuments => 'مدارک';

  @override
  String get fullName => 'نام و نام خانوادگی';

  @override
  String get citizenship => 'تابعیت';

  @override
  String get extraContact => 'راه ارتباطی دیگر (واتس‌اپ / تلگرام)';

  @override
  String get acceptTerms =>
      'پیشنهاد عمومی (شامل قوانین ودیعه) را می‌پذیرم و با پردازش اطلاعات شخصی‌ام موافقم';

  @override
  String get tractorPlate => 'پلاک کشنده';

  @override
  String get trailerPlate => 'پلاک تریلر';

  @override
  String get truckModel => 'برند / مدل';

  @override
  String get capacity => 'ظرفیت، خودرو';

  @override
  String get documentsHint =>
      'از هر مدرک عکس بگیرید. اپراتور معمولاً ظرف یک روز آن‌ها را بررسی می‌کند.';

  @override
  String get takePhoto => 'دوربین';

  @override
  String get fromGallery => 'گالری / فایل';

  @override
  String get expiresAt => 'معتبر تا';

  @override
  String docPages(String n) {
    return 'عکس: $n';
  }

  @override
  String get submit => 'ارسال';

  @override
  String get verifIncomplete => 'پروفایل، خودروبر و همه مدارک را تکمیل کنید';

  @override
  String get verifPending => 'مدارک در حال بررسی';

  @override
  String get verifRejected => 'برخی مدارک رد شده‌اند';

  @override
  String get verifExpired => 'اعتبار یک مدرک تمام شده است';

  @override
  String get verifVerified => 'تأیید شده';

  @override
  String get docPending => 'در حال بررسی';

  @override
  String get docApproved => 'تأیید شد';

  @override
  String get docRejected => 'رد شد';

  @override
  String get docMissing => 'بارگذاری نشده';

  @override
  String rejectReasonText(String reason) {
    return 'دلیل: $reason';
  }

  @override
  String get tabOrders => 'سفارش‌ها';

  @override
  String get tabMyTrips => 'سفرهای من';

  @override
  String get noOrders => 'در حال حاضر سفارش بازی برای کامیون شما نیست';

  @override
  String get loadingAt => 'بارگیری';

  @override
  String carsCount(String n) {
    return 'خودرو: $n';
  }

  @override
  String freePlaces(String n) {
    return 'جای خالی: $n';
  }

  @override
  String get onlyReserve => 'پر است — فقط رزرو';

  @override
  String get ratePerCar => 'نرخ هر خودرو';

  @override
  String get deposit => 'ودیعه';

  @override
  String reserveCount(String n) {
    return 'در رزرو: $n';
  }

  @override
  String get transit => 'ترانزیت';

  @override
  String get bookAction => 'ثبت‌نام';

  @override
  String get joinReserve => 'پیوستن به رزرو';

  @override
  String get completeVerification =>
      'برای ثبت‌نام در سفارش‌ها، مدارک خود را تأیید کنید';

  @override
  String bookingTitle(String number) {
    return 'ثبت‌نام سفارش $number';
  }

  @override
  String holdTimer(String time) {
    return 'جا برای $time رزرو شده است';
  }

  @override
  String payDeposit(String amount) {
    return 'ودیعه $amount را واریز و رسید را بارگذاری کنید';
  }

  @override
  String get paymentDetails => 'اطلاعات پرداخت';

  @override
  String get uploadReceipt => 'بارگذاری رسید';

  @override
  String get replaceReceipt => 'جایگزینی رسید';

  @override
  String get receiptOnReview => 'رسید در حال بررسی توسط اپراتور است';

  @override
  String queueNo(String n) {
    return 'شما نفر $n در صف هستید';
  }

  @override
  String reserveNo(String n) {
    return 'شما نفر $n در رزرو هستید';
  }

  @override
  String get reserveOfferTitle => 'یک جا به شما پیشنهاد شد!';

  @override
  String offerTimer(String time) {
    return 'ودیعه را ظرف $time پرداخت کنید';
  }

  @override
  String get cancelBooking => 'لغو ثبت‌نام';

  @override
  String get leaveReserve => 'خروج از رزرو';

  @override
  String get cancelConfirmTitle => 'ثبت‌نام لغو شود؟';

  @override
  String cancelRefundYes(String deadline) {
    return 'ودیعه بازگردانده می‌شود: لغو رایگان تا $deadline.';
  }

  @override
  String cancelRefundNo(String deadline) {
    return 'ودیعه بازگردانده نمی‌شود: لغو رایگان فقط تا $deadline ممکن بود.';
  }

  @override
  String get cancelNoDeposit =>
      'هنوز ودیعه‌ای پرداخت نشده — لغو بدون پیامد است.';

  @override
  String freeCancelUntil(String deadline) {
    return 'لغو رایگان تا $deadline';
  }

  @override
  String get bkHold => 'رزرو موقت';

  @override
  String get bkOnReview => 'رسید در حال بررسی';

  @override
  String get bkConfirmed => 'در صف';

  @override
  String get bkCompleted => 'تکمیل شد';

  @override
  String get bkRejected => 'رسید رد شد';

  @override
  String get bkExpired => 'رزرو منقضی شد';

  @override
  String get bkCancelledByDriver => 'لغو توسط شما';

  @override
  String get bkCancelledByCompany => 'لغو توسط شرکت';

  @override
  String get bkNoShow => 'عدم حضور';

  @override
  String get bkReserve => 'رزرو';

  @override
  String get bkReserveOffered => 'جا پیشنهاد شد';

  @override
  String get bkOfferExpired => 'پیشنهاد منقضی شد';

  @override
  String get bkReserveLeft => 'خارج از رزرو';

  @override
  String get depPending => 'در حال بررسی';

  @override
  String get depConfirmed => 'پرداخت شد';

  @override
  String get depToRefund => 'در انتظار بازپرداخت';

  @override
  String get depRefunded => 'بازپرداخت شد';

  @override
  String get depForfeited => 'ضبط شد';

  @override
  String get depSettled => 'به پرداخت اضافه شد';

  @override
  String get depRejected => 'رد شد';

  @override
  String tripTitle(String number) {
    return 'سفر · سفارش $number';
  }

  @override
  String get cars => 'خودروها';

  @override
  String get carDocuments => 'مدارک خودرو';

  @override
  String get noCarsYet => 'خودروها هنوز تخصیص نیافته‌اند';

  @override
  String get actToLoading => 'در راه بارگیری';

  @override
  String get actAtLoading => 'در محل بارگیری هستم';

  @override
  String get actLoaded => 'بارگیری شد — ویدئو و بارنامه';

  @override
  String get actArrived => 'به محل تخلیه رسیدم';

  @override
  String get actUnloaded => 'تخلیه شد — ویدئو و بارنامه';

  @override
  String get actBorder => 'از مرز عبور کردم';

  @override
  String get chooseCountry => 'وارد کدام کشور شدید؟';

  @override
  String get trackingOn => 'ارسال موقعیت فعال است';

  @override
  String get trackingOff => 'ارسال موقعیت غیرفعال است';

  @override
  String pendingSync(String n) {
    return 'در انتظار ارسال: $n';
  }

  @override
  String get allSynced => 'همه ارسال شد';

  @override
  String get locationPermissionNeeded =>
      'دسترسی به موقعیت را «همیشه» مجاز کنید — وگرنه مشتری کامیون را روی نقشه نمی‌بیند';

  @override
  String get batteryHint =>
      'بهینه‌سازی باتری را برای برنامه غیرفعال کنید (شیائومی، هواوی، سامسونگ)، وگرنه ممکن است ردیابی متوقف شود';

  @override
  String get openSettings => 'باز کردن تنظیمات';

  @override
  String get recordVideo => 'ثبت ویدئویی';

  @override
  String recording(String s) {
    return 'در حال ضبط: $s ثانیه';
  }

  @override
  String get videoHint => 'کل کامیون را با بار فیلم بگیرید — حداکثر ۱۵ ثانیه';

  @override
  String get startRecording => 'شروع ضبط';

  @override
  String get stopRecording => 'توقف';

  @override
  String get retake => 'ضبط دوباره';

  @override
  String get useVideo => 'ارسال ویدئو';

  @override
  String get mobileOnly => 'این قابلیت در برنامه موبایل در دسترس است';

  @override
  String get callDispatcher => 'تماس با اپراتور';

  @override
  String get tsFormed => 'تشکیل شد';

  @override
  String get tsToLoading => 'در راه بارگیری';

  @override
  String get tsAtLoading => 'در محل بارگیری';

  @override
  String get tsInTransit => 'در مسیر';

  @override
  String get tsArrived => 'رسید';

  @override
  String get tsUnloaded => 'تخلیه شد';

  @override
  String get tsDisputed => 'اختلاف';

  @override
  String get tsClosed => 'بسته شد';

  @override
  String get tsCancelled => 'لغو شد';

  @override
  String get finance => 'مالی';

  @override
  String get rate => 'نرخ';

  @override
  String get toPay => 'قابل پرداخت';

  @override
  String get payoutToPay => 'در انتظار پرداخت';

  @override
  String get payoutPaid => 'پرداخت شد';

  @override
  String get myOrders => 'سفارش‌های من';

  @override
  String orderTitle(String number) {
    return 'سفارش $number';
  }

  @override
  String get delivered => 'تحویل شد';

  @override
  String get inTransitCount => 'در مسیر';

  @override
  String get trucks => 'کامیون‌ها';

  @override
  String updatedAgo(String ago) {
    return 'به‌روزرسانی $ago';
  }

  @override
  String get noPosition => 'اطلاعات موقعیت موجود نیست';

  @override
  String get timeline => 'گاه‌شمار';

  @override
  String get videos => 'ویدئوها';

  @override
  String get loadingVideo => 'ویدئوی بارگیری';

  @override
  String get unloadingVideo => 'ویدئوی تخلیه';

  @override
  String get disputePhoto => 'عکس اعتراض';

  @override
  String get acceptTrip => 'پذیرش سفر';

  @override
  String get rejectTrip => 'رد کردن';

  @override
  String get rejectHint => 'مشکل را شرح دهید';

  @override
  String get addPhotos => 'افزودن عکس';

  @override
  String get acceptConfirm =>
      'تأیید کنید که همه خودروها بدون اعتراض تحویل گرفته شد';

  @override
  String get waitingAcceptance => 'در انتظار تأیید شما';

  @override
  String get decisionAccepted => 'پذیرفته شد';

  @override
  String get decisionRejected => 'رد شد';

  @override
  String get driver => 'راننده';

  @override
  String get truck => 'کامیون';

  @override
  String minutesAgo(String n) {
    return '$n دقیقه پیش';
  }

  @override
  String hoursAgo(String n) {
    return '$n ساعت پیش';
  }

  @override
  String daysAgo(String n) {
    return '$n روز پیش';
  }

  @override
  String get justNow => 'همین الان';

  @override
  String borderEvent(String country) {
    return 'مرز: $country';
  }

  @override
  String get osDraft => 'پیش‌نویس';

  @override
  String get osPublished => 'ثبت‌نام باز است';

  @override
  String get osStaffed => 'تکمیل ظرفیت';

  @override
  String get osInProgress => 'در حال انجام';

  @override
  String get osCompleted => 'تکمیل شد';

  @override
  String get osCancelled => 'لغو شد';

  @override
  String get dashboard => 'داشبورد';

  @override
  String get drivers => 'رانندگان';

  @override
  String get clients => 'مشتریان';

  @override
  String get orders => 'سفارش‌ها';

  @override
  String get monitoring => 'پایش';

  @override
  String get disputes => 'اختلاف‌ها';

  @override
  String get deposits => 'ودیعه‌ها';

  @override
  String get payouts => 'پرداخت‌ها';

  @override
  String get admin => 'مدیریت';

  @override
  String get audit => 'گزارش فعالیت‌ها';

  @override
  String get dashAttention => 'نیازمند توجه';

  @override
  String get dashNothingPending => 'بدون مورد';

  @override
  String get dashDriversPending => 'رانندگان در انتظار بررسی';

  @override
  String get dashReceipts => 'رسیدهای در انتظار';

  @override
  String get dashDisputes => 'اختلاف‌های باز';

  @override
  String get dashAwaiting => 'در انتظار تأیید مشتری';

  @override
  String get dashRefunds => 'ودیعه‌های قابل بازپرداخت';

  @override
  String get dashPayouts => 'پرداخت‌های معوق';

  @override
  String get dashActiveTrips => 'سفرهای فعال';

  @override
  String get dashStale => 'بدون اتصال با کامیون';

  @override
  String get dashOpenOrders => 'سفارش‌های باز';

  @override
  String get approve => 'تأیید';

  @override
  String get reject => 'رد';

  @override
  String get block => 'مسدود کردن';

  @override
  String get unblock => 'رفع انسداد';

  @override
  String get blocked => 'مسدود';

  @override
  String get enterReason => 'دلیل را وارد کنید';

  @override
  String get newClient => 'مشتری جدید';

  @override
  String get companyName => 'شرکت';

  @override
  String get contactName => 'فرد رابط';

  @override
  String get addClientUser => 'افزودن کاربر مشتری';

  @override
  String get newOrder => 'سفارش جدید';

  @override
  String get client => 'مشتری';

  @override
  String get origin => 'مبدأ بارگیری';

  @override
  String get destination => 'مقصد تخلیه';

  @override
  String get transitCountries => 'کشورهای ترانزیت (کدها با ویرگول: UZ, TM)';

  @override
  String get loadingDate => 'تاریخ و ساعت بارگیری';

  @override
  String get notes => 'یادداشت';

  @override
  String get publish => 'انتشار';

  @override
  String get unpublish => 'لغو انتشار';

  @override
  String get cancelOrder => 'لغو سفارش';

  @override
  String get reschedule => 'تغییر تاریخ';

  @override
  String get importExcel => 'ورود از اکسل';

  @override
  String get downloadTemplate => 'قالب اکسل';

  @override
  String get addCar => 'افزودن خودرو';

  @override
  String get vin => 'VIN';

  @override
  String get make => 'برند';

  @override
  String get model => 'مدل';

  @override
  String get year => 'سال';

  @override
  String get color => 'رنگ';

  @override
  String importPreview(String bad, String ok) {
    return 'ردیف‌ها: $ok، دارای خطا: $bad';
  }

  @override
  String importDone(String n) {
    return 'خودروهای واردشده: $n';
  }

  @override
  String get uploadDocs => 'بارگذاری مدارک';

  @override
  String get bulkDocsHint =>
      'می‌توانید چند فایل را با هم انتخاب کنید: اگر نام فایل با VIN شروع شود، خودکار به آن خودرو متصل می‌شود';

  @override
  String unmatchedFiles(String files) {
    return 'تطبیق داده نشد: $files';
  }

  @override
  String get tabCars => 'خودروها';

  @override
  String get tabQueue => 'صف';

  @override
  String get tabTrips => 'سفرها';

  @override
  String get reserve => 'رزرو';

  @override
  String get receipt => 'رسید';

  @override
  String get confirmReceipt => 'تأیید ودیعه';

  @override
  String get rejectReceipt => 'رد رسید';

  @override
  String get removeBooking => 'حذف از سفارش';

  @override
  String get moveUp => 'بالا';

  @override
  String get moveDown => 'پایین';

  @override
  String get moveCar => 'انتقال به سفر';

  @override
  String get manualMode => 'توزیع دستی';

  @override
  String get resetDistribution => 'بازگشت به توزیع خودکار';

  @override
  String unassignedCars(String n) {
    return 'خودروهای تخصیص‌نیافته: $n';
  }

  @override
  String get markNoShow => 'عدم حضور';

  @override
  String get manualStatus => 'تغییر دستی وضعیت';

  @override
  String get closeTrip => 'بستن سفر';

  @override
  String get resolution => 'تصمیم درباره اختلاف';

  @override
  String get tripRate => 'نرخ سفر';

  @override
  String get markRefunded => 'ثبت بازپرداخت';

  @override
  String get markPaid => 'ثبت پرداخت';

  @override
  String get exportPdf => 'گزارش PDF';

  @override
  String get exportExcel => 'خروجی اکسل';

  @override
  String get documentTypes => 'انواع مدارک';

  @override
  String get locations => 'مکان‌ها';

  @override
  String get staffUsers => 'کارکنان';

  @override
  String get inviteStaff => 'دعوت از کارمند';

  @override
  String get settingDeposit => 'ودیعه پیش‌فرض، ₸';

  @override
  String get settingFreeCancel => 'لغو رایگان، ساعت پیش از بارگیری';

  @override
  String get settingHold => 'رزرو موقت جا، دقیقه';

  @override
  String get settingReserve => 'مهلت پاسخ رزرو، ساعت';

  @override
  String get settingPayment => 'اطلاعات پرداخت ودیعه';

  @override
  String get settingRetention => 'نگهداری ویدئو، ماه';

  @override
  String get settingDispatcherPhone => 'تلفن اپراتور برای رانندگان';

  @override
  String get nameRu => 'نام (RU)';

  @override
  String get nameKk => 'نام (KZ)';

  @override
  String get nameEn => 'نام (EN)';

  @override
  String get nameFa => 'نام (FA)';

  @override
  String get countryCode => 'کشور (کد ISO)';

  @override
  String get latitude => 'عرض جغرافیایی';

  @override
  String get longitude => 'طول جغرافیایی';

  @override
  String get hasExpiry => 'دارای تاریخ انقضا';

  @override
  String get requiredDoc => 'الزامی';

  @override
  String get appliesTo => 'مربوط به';

  @override
  String get pages => 'عکس / صفحه';

  @override
  String get reportTrip => 'گزارش سفر';

  @override
  String get reportOrder => 'گزارش سفارش';

  @override
  String generatedAt(String date) {
    return 'تهیه‌شده در $date';
  }

  @override
  String get route => 'مسیر';

  @override
  String get all => 'همه';

  @override
  String get action => 'اقدام';

  @override
  String get user => 'کاربر';

  @override
  String get when => 'زمان';

  @override
  String get closedByDispatcher => 'بسته‌شده توسط اپراتور';

  @override
  String get track => 'مسیر طی‌شده';

  @override
  String countPoints(String n) {
    return 'نقاط: $n';
  }

  @override
  String get queueEmpty => 'هنوز کسی ثبت‌نام نکرده است';

  @override
  String get driverDocs => 'مدارک راننده';

  @override
  String get sum => 'مبلغ';

  @override
  String get noTrip => 'سفر هنوز تشکیل نشده است';

  @override
  String get pickFile => 'انتخاب فایل';

  @override
  String get staleBadge => 'بدون داده';

  @override
  String get battery => 'باتری';

  @override
  String get selectRole => 'نقش';

  @override
  String get errNotAllowed => 'اجازه ندارید';

  @override
  String get errNotEligible => 'ابتدا مدارک خود را تأیید کنید';

  @override
  String get errNoCapacity => 'جای خالی نیست — می‌توانید به رزرو بپیوندید';

  @override
  String get errAlreadyEngaged => 'شما یک ثبت‌نام یا سفر فعال دارید';

  @override
  String get errOrderNotOpen => 'ثبت‌نام برای این سفارش بسته است';

  @override
  String get errLoadingPassed => 'زمان بارگیری گذشته است';

  @override
  String get errHasCapacity => 'جای خالی هست — مستقیم ثبت‌نام کنید';

  @override
  String get errBookingExpired => 'مهلت رزرو تمام شد';

  @override
  String get errInvalidPath => 'خطا در بارگذاری فایل';

  @override
  String get errInvalidState => 'این اقدام در وضعیت فعلی ممکن نیست';

  @override
  String get errInvalidTransition => 'نمی‌توان مراحل را رد کرد';

  @override
  String get errVideoRequired => 'ابتدا ویدئو ضبط کنید';

  @override
  String get errVideoTooLong => 'ویدئو بیش از ۱۵ ثانیه است';

  @override
  String get errFileNotUploaded =>
      'فایل هنوز بارگذاری نشده است، دوباره تلاش کنید';

  @override
  String get errFileTooSmall => 'فایل خالی یا خراب است، دوباره ضبط کنید';

  @override
  String get errInvalidFileType => 'نوع فایل نادرست است: ویدئو یا عکس لازم است';

  @override
  String get errNoCars => 'در این سفر خودرویی نیست';

  @override
  String get errTripInProgress => 'سفر آغاز شده است — با اپراتور تماس بگیرید';

  @override
  String get errTripCancelled => 'سفر لغو شده است';

  @override
  String get errCommentRequired => 'توضیح الزامی است';

  @override
  String get errReasonRequired => 'لطفاً دلیل را بنویسید';

  @override
  String get errPhoneTaken => 'این شماره قبلاً ثبت شده است';

  @override
  String get errPasswordNotChanged => 'رمز جدید باید با رمز موقت متفاوت باشد';

  @override
  String get errAccountNotSaved => 'حساب ذخیره نشد، دوباره تلاش کنید';

  @override
  String get errInvalidPhone => 'شماره تلفن نامعتبر است';

  @override
  String get errCapacityExceeded => 'در این خودروبر جای خالی نیست';

  @override
  String get errCarLocked => 'خودرو بارگیری شده — قابل تغییر نیست';

  @override
  String get errInvalidTrip => 'سفر نامعتبر';

  @override
  String get errHasBookings => 'این سفارش ثبت‌نام فعال دارد';

  @override
  String get errOrderClosed => 'سفارش بسته است';

  @override
  String get errOrderLockedFields =>
      'این فیلدها فقط با «تغییر تاریخ» / لغو تغییر می‌کنند';

  @override
  String get errTermsRequired => 'باید پیشنهاد را بپذیرید';

  @override
  String get errDocExpired => 'اعتبار مدرک تمام شده است';

  @override
  String get errValidation => 'لطفاً فیلدها را بررسی کنید';

  @override
  String get errNotFound => 'یافت نشد';

  @override
  String get errNetwork =>
      'اتصال برقرار نیست. بعداً امتحان کنید — اطلاعات سفر خودکار ارسال می‌شود';

  @override
  String get errTrackingInactive => 'ردیابی برای این سفر فعال نیست';

  @override
  String get errInvalidList => 'فهرست تغییر کرده است، صفحه را به‌روز کنید';

  @override
  String get errUseRpc => 'برای این کار از دکمه مخصوص استفاده کنید';

  @override
  String get history => 'تاریخچه';

  @override
  String get bkCancelledByDriverStaff => 'لغو توسط راننده';

  @override
  String holdUntil(String time) {
    return 'رزرو تا $time';
  }

  @override
  String offerUntil(String time) {
    return 'پیشنهاد تا $time معتبر است';
  }

  @override
  String get tabStaffLogin => 'مشتری / کارمند';

  @override
  String get emailLabel => 'ایمیل';

  @override
  String get passwordLabel => 'رمز عبور';

  @override
  String get passwordRepeat => 'تکرار رمز عبور';

  @override
  String get firstLoginOrForgot => 'ورود اول یا فراموشی رمز';

  @override
  String get sendCodeEmail => 'ارسال کد به ایمیل';

  @override
  String codeSentEmail(String email) {
    return 'کد به $email ارسال شد. اگر نامه را نمی‌بینید، پوشه هرزنامه را بررسی کنید.';
  }

  @override
  String get codeFromEmail => 'کد ایمیل';

  @override
  String get newPassword => 'رمز عبور جدید (حداقل ۸ نویسه)';

  @override
  String get setPasswordAndLogin => 'ذخیره رمز و ورود';

  @override
  String get passwordsMismatch => 'رمزها یکسان نیستند';

  @override
  String get passwordTooShort => 'حداقل ۸ نویسه';

  @override
  String get invalidCredentials => 'ایمیل یا رمز عبور اشتباه است';

  @override
  String inviteSent(String email) {
    return 'کد ورود به $email ارسال شد';
  }

  @override
  String get staffLoginHint =>
      'حساب شما را اپراتور می‌سازد. کد ورود اول به ایمیل شما می‌آید.';

  @override
  String get sendLoginCode => 'ارسال کد ورود';

  @override
  String get contactPhoneOptional => 'تلفن تماس (اختیاری)';

  @override
  String get errInvalidEmail => 'ایمیل نامعتبر است';

  @override
  String get errEmailTaken => 'این ایمیل قبلاً استفاده شده است';

  @override
  String get dashEmptyTrips => 'خودروبرهای بدون خودرو';

  @override
  String get noCarsWarning => 'بدون خودرو — راننده را با بازگشت ودیعه حذف کنید';

  @override
  String get freePlacesLabel => 'جای خالی';

  @override
  String get queueNoLabel => 'شماره در صف';

  @override
  String get unassignedLabel => 'تخصیص‌نیافته';

  @override
  String get verificationStatus => 'بررسی مدارک';

  @override
  String get cargo => 'بار';

  @override
  String get cargoKind => 'نوع بار';

  @override
  String get cargoKindCars => 'خودرو';

  @override
  String get cargoKindGeneral => 'بار دیگر';

  @override
  String get cargoName => 'شرح بار';

  @override
  String get quantity => 'مقدار';

  @override
  String get unit => 'واحد';

  @override
  String get unitCar => 'خودرو';

  @override
  String get unitT => 'تن';

  @override
  String get unitM3 => 'م³';

  @override
  String get unitPallet => 'پالت';

  @override
  String get unitTruck => 'کامیون';

  @override
  String get unitTLong => 'تن';

  @override
  String get unitM3Long => 'متر مکعب';

  @override
  String get unitPalletLong => 'پالت';

  @override
  String get unitTruckLong => 'کامیون کامل';

  @override
  String get cargoWeight => 'وزن بار، تن';

  @override
  String get cargoVolume => 'حجم بار، م³';

  @override
  String get dangerous => 'کالای خطرناک (ADR)';

  @override
  String get temperature => 'دما';

  @override
  String get tempMin => 'دما از، °C';

  @override
  String get tempMax => 'دما تا، °C';

  @override
  String tempRange(String from, String to) {
    return '$from…$to °C';
  }

  @override
  String get bodyType => 'نوع بدنه';

  @override
  String get bodyTypes => 'انواع بدنه';

  @override
  String get allowedBodies => 'بدنه‌های مجاز';

  @override
  String get anyBody => 'هر بدنه مناسب';

  @override
  String get ratePerUnit => 'نرخ هر واحد';

  @override
  String get planByTruck => 'برنامه بر اساس کامیون';

  @override
  String get plan => 'برنامه';

  @override
  String get fact => 'واقعی';

  @override
  String get editPlan => 'ویرایش برنامه';

  @override
  String planLeft(String n) {
    return 'بدون کامیون: $n';
  }

  @override
  String get sealNo => 'شماره پلمب';

  @override
  String get loadedQty => 'مقدار بارگیری‌شده';

  @override
  String get loadedQtyHint => 'اختیاری: اگر با برنامه فرق دارد';

  @override
  String get waybillPhotos => 'عکس بارنامه / CMR';

  @override
  String waybillHint(String max) {
    return 'از بارنامه یا CMR عکس بگیرید: ۱ تا $max عکس';
  }

  @override
  String get loadingWaybill => 'بارنامه هنگام بارگیری';

  @override
  String get unloadingWaybill => 'بارنامه هنگام تخلیه';

  @override
  String get photosDone => 'تأیید';

  @override
  String truckTakes(String qty) {
    return 'کامیون شما تا $qty می‌برد';
  }

  @override
  String progressTrucks(String n, String total) {
    return 'در راه: $n از $total کامیون';
  }

  @override
  String progressQty(String n, String total) {
    return '$n از $total';
  }

  @override
  String get pricesEnabled => 'مبالغ در سیستم';

  @override
  String get pricesEnabledHint =>
      'در حالت خاموش، نرخ و پرداخت وارد و نمایش داده نمی‌شود و پرداخت با «تسویه شد» علامت می‌خورد. ودیعه مثل قبل کار می‌کند.';

  @override
  String get settingWaybillMax => 'حداکثر عکس بارنامه';

  @override
  String get markSettled => 'علامت «تسویه شد»';

  @override
  String get payoutSettled => 'تسویه شد';

  @override
  String get payloadT => 'ظرفیت بار، تن';

  @override
  String get volumeM3 => 'حجم بدنه، م³';

  @override
  String get palletsCount => 'تعداد جای پالت';

  @override
  String get containerFt => 'کانتینر، فوت';

  @override
  String get bodyFirstHint =>
      'ابتدا نوع بدنه را انتخاب کنید: فیلدها و فهرست مدارک به آن بستگی دارد';

  @override
  String get forDangerous => 'برای کالای خطرناک (ADR)';

  @override
  String get forBodies => 'برای بدنه‌ها (خالی = همه)';

  @override
  String get temperatureBody => 'با کنترل دما';

  @override
  String get capacitiesToFill => 'ظرفیت‌هایی که راننده وارد می‌کند';

  @override
  String get optionalDoc => 'اختیاری';

  @override
  String get code => 'کد';

  @override
  String get errBodyNotAllowed => 'کامیون شما برای این سفارش مناسب نیست';

  @override
  String get errAdrRequired =>
      'گواهی ADR لازم است — آن را در مدارک بارگذاری کنید';

  @override
  String get errWaybillRequired => 'ابتدا از بارنامه (CMR) عکس بگیرید';

  @override
  String get errPricesDisabled => 'مبالغ در سیستم غیرفعال است';

  @override
  String get errTooManyPhotos => 'تعداد عکس‌ها زیاد است';

  @override
  String get errNoCargo => 'برای این سفر باری برنامه‌ریزی نشده';

  @override
  String get errNotCarsOrder => 'این سفارش فهرست خودرو ندارد';

  @override
  String get errNotGeneralOrder => 'برنامه فقط برای سفارش‌های «بار دیگر» است';

  @override
  String get capacityGeneric => 'ظرفیت';

  @override
  String freeQty(String n) {
    return 'آزاد: $n';
  }

  @override
  String get freeQtyLabel => 'آزاد';

  @override
  String ratePerUnitOf(String unit) {
    return 'نرخ هر $unit';
  }

  @override
  String get cameraUnavailable => 'دوربین در این دستگاه در دسترس نیست';

  @override
  String get cameraDenied =>
      'دسترسی به دوربین نیست. آن را در تنظیمات گوشی مجاز کنید';

  @override
  String get debugTestFile => 'فایل آزمایشی (فقط اشکال‌زدایی)';

  @override
  String get loadedTitle => 'بارگیری شد';

  @override
  String get optionalField => 'اختیاری';

  @override
  String get pageNotFound => 'این صفحه وجود ندارد';

  @override
  String get goHome => 'صفحه اصلی';

  @override
  String get deleteAccount => 'حذف حساب';

  @override
  String get deleteAccountConfirm =>
      'ورود بلافاصله مسدود می‌شود. پس از بستن سفرها و تسویه‌ها توسط اپراتور، اطلاعات شخصی و مدارک شما حذف می‌شوند و سوابق مالی بدون نام باقی می‌مانند. این درخواست قابل لغو نیست.';

  @override
  String get deleteAccountDone => 'درخواست ثبت شد، ورود مسدود شد';

  @override
  String get deletionRequests => 'حذف حساب‌ها';

  @override
  String get anonymize => 'ناشناس‌سازی';

  @override
  String get anonymizeConfirm =>
      'اطلاعات شخصی و فایل‌های مدارک برای همیشه حذف می‌شوند. ادامه می‌دهید؟';

  @override
  String get anonymized => 'ناشناس شد';

  @override
  String get deletionReady => 'آماده ناشناس‌سازی';

  @override
  String get blockerActiveBooking => 'ثبت‌نام فعال';

  @override
  String get blockerActiveTrip => 'سفر ناتمام';

  @override
  String get blockerDepositOpen => 'ودیعه تسویه نشده';

  @override
  String get blockerPayoutOpen => 'پرداخت انجام نشده';

  @override
  String get deletionRequestedText =>
      'حساب شما طبق درخواست‌تان در حال حذف است.';

  @override
  String get deduction => 'کسر';

  @override
  String get deductionReason => 'دلیل کسر';

  @override
  String deductionMax(String amount) {
    return 'حداکثر $amount';
  }

  @override
  String get errDeductionTooLarge => 'کسر بیشتر از مبلغ پرداخت است';

  @override
  String get errDeductionOnlyDispute => 'کسر فقط هنگام بستن اختلاف ممکن است';

  @override
  String get errDeletionBlocked => 'ابتدا سفرها و تسویه‌ها را ببندید';

  @override
  String get errNoDeletionRequest => 'درخواست حذفی وجود ندارد';

  @override
  String get errOtherTripActive => 'ابتدا سفر فعلی را تخلیه کنید';

  @override
  String get acceptOrder => 'پذیرفتن سفارش';

  @override
  String get acceptOrderTitle => 'این سفارش را می‌پذیرید؟';

  @override
  String acceptOrderText(String amount, String minutes) {
    return 'سفارش برای شما نگه داشته می‌شود. ظرف $minutes دقیقه ودیعه $amount را واریز کنید و رسید را بارگذاری کنید، وگرنه سفارش به دیگران می‌رسد. اگر پس از بارگذاری رسید انصراف دهید، ودیعه سوخت می‌شود.';
  }

  @override
  String get orderTaken => 'راننده دیگری این سفارش را گرفته است';

  @override
  String get cancelForfeit =>
      'ودیعه سوخت می‌شود: پس از بارگذاری رسید، انصراف بدون بازپرداخت است. به مالک اطلاع داده می‌شود و سفارش به راننده دیگری داده می‌شود.';

  @override
  String get cancelBeforeDeposit =>
      'هنوز ودیعه‌ای پرداخت نشده، انصراف رایگان است. رانندگان دیگر دوباره سفارش را می‌بینند.';

  @override
  String get refuseOrder => 'انصراف از سفارش';

  @override
  String get managerTitle => 'مدیر شما';

  @override
  String get managerHint =>
      'با مدیر خود تماس بگیرید: او می‌گوید کجا و چه زمانی بیایید.';

  @override
  String get managerAfterDeposit =>
      'شماره مدیر پس از تأیید ودیعه نمایش داده می‌شود.';

  @override
  String get callManager => 'تماس با مدیر';

  @override
  String get manager => 'مدیر';

  @override
  String get managerNone => 'تعیین نشده';

  @override
  String get orderMode => 'سناریوی سفارش';

  @override
  String get orderModeFirstCome => 'هر که اول بپذیرد، حمل می‌کند';

  @override
  String get orderModeQueue => 'صف بر اساس رسید و رزرو';

  @override
  String get loadingTimeLock => 'پذیرش سفارش پس از زمان بارگیری ممنوع';

  @override
  String get staffPhone => 'تلفن برای رانندگان';

  @override
  String get errManagerNotStaff =>
      'فقط اپراتور یا مدیر سیستم می‌تواند مدیر باشد';

  @override
  String get errReserveDisabled =>
      'رزرو غیرفعال است: سفارش به اولین پذیرنده می‌رسد';

  @override
  String get cancelRefundGranted =>
      'ودیعه بازگردانده می‌شود: اپراتور انصراف بدون ضرر را مجاز کرده است.';

  @override
  String get stgSearching => 'در جستجوی کامیون';

  @override
  String get stgFound => 'کامیون‌ها پیدا شدند';

  @override
  String get stgToLoading => 'در راه بارگیری';

  @override
  String get stgInTransit => 'در مسیر';

  @override
  String get stgAtBorder => 'در مرز';

  @override
  String get stgUnloading => 'در حال تخلیه';

  @override
  String get stgDelivered => 'تحویل شد';

  @override
  String get stgCancelled => 'لغو شد';

  @override
  String get ctyKZ => 'قزاقستان';

  @override
  String get ctyUZ => 'ازبکستان';

  @override
  String get ctyKG => 'قرقیزستان';

  @override
  String get ctyTM => 'ترکمنستان';

  @override
  String get ctyIR => 'ایران';

  @override
  String get ctyCN => 'چین';

  @override
  String get ctyRU => 'روسیه';

  @override
  String get ctyTJ => 'تاجیکستان';

  @override
  String get ctyAZ => 'آذربایجان';

  @override
  String get ctyGE => 'گرجستان';

  @override
  String get ctyTR => 'ترکیه';

  @override
  String get ctyAF => 'افغانستان';

  @override
  String trkWhereNow(String ago, String city, String country) {
    return '$country، نزدیک $city، $ago';
  }

  @override
  String trkLastPointAgo(String ago) {
    return 'آخرین نقطه: $ago';
  }

  @override
  String trkNoSignalSince(String city, String time) {
    return 'از $time ارتباطی نیست، آخرین نقطه: $city';
  }

  @override
  String trkNoSignalSinceShort(String time) {
    return 'از $time ارتباطی نیست';
  }

  @override
  String trkAtCheckpointSince(String name, String time) {
    return 'در گذرگاه $name از $time';
  }

  @override
  String trkCrossedInto(String country) {
    return 'ورود به $country';
  }

  @override
  String trkCheckpoint(String name) {
    return 'گذرگاه $name';
  }

  @override
  String trkHoursAtBorder(String hours) {
    return '$hours در مرز';
  }

  @override
  String trkHoursShort(String n) {
    return '$n ساعت';
  }

  @override
  String trkMinShort(String n) {
    return '$n دقیقه';
  }

  @override
  String get trkLoadingPoint => 'بارگیری';

  @override
  String get trkUnloadingPoint => 'تخلیه';

  @override
  String trkPassedAt(String time) {
    return 'عبور $time';
  }

  @override
  String trkWaitingSince(String time) {
    return 'در انتظار از $time';
  }

  @override
  String get trkNext => 'بعدی';

  @override
  String trkUsually(String hours) {
    return 'معمولاً $hours';
  }

  @override
  String trkEta(String dates) {
    return 'رسیدن حدوداً $dates';
  }

  @override
  String trkNextBorder(String checkpoint, String dir) {
    return 'بعدی: مرز $dir، $checkpoint';
  }

  @override
  String trkNextUnloading(String city) {
    return 'بعدی: تخلیه، $city';
  }

  @override
  String get trkRouteNotReady => 'مسیر هنوز آماده نیست';

  @override
  String get trkNoEvents => 'هنوز علامتی ثبت نشده';

  @override
  String get trkSearching => 'در جستجوی کامیون…';

  @override
  String get trkAtCheckpointNow => 'در گذرگاه';

  @override
  String get navBack => 'بازگشت';

  @override
  String get analytics => 'تحلیل';

  @override
  String tripCrumb(String plate) {
    return 'سفر $plate';
  }

  @override
  String get checkpointsDirectory => 'فهرست گذرگاه‌های مرزی';

  @override
  String get orderNeed => 'لازم';

  @override
  String get orderTakenCount => 'گرفته شده';

  @override
  String get orderMoving => 'در راه';

  @override
  String onTrucks(String n) {
    return 'روی $n کامیون';
  }

  @override
  String get moreActions => 'بیشتر';

  @override
  String get searchTripsHint => 'پلاک، راننده، سفارش، مشتری';

  @override
  String get sortProblemsFirst => 'اول مشکلات';

  @override
  String get byCheckpoint => 'بر اساس گذرگاه';

  @override
  String get onMap => 'روی نقشه';

  @override
  String get longAtBorder => 'مدت طولانی در مرز';

  @override
  String hoursAtCheckpoint(String h) {
    return '$h در گذرگاه';
  }

  @override
  String usuallyHours(String h) {
    return 'معمولاً $h';
  }

  @override
  String sinceTime(String time) {
    return 'از $time';
  }

  @override
  String get nobodyAtBorder =>
      'اکنون کسی در مرز نیست. کامیون‌ها هنگام رسیدن به گذرگاه اینجا نمایش داده می‌شوند.';

  @override
  String get noTripsMatch =>
      'چیزی پیدا نشد. فیلترها را پاک کنید یا جستجو را تغییر دهید.';

  @override
  String get clearFilters => 'پاک کردن فیلترها';

  @override
  String get dashAtBorder => 'اکنون در مرز';

  @override
  String dashAtBorderLongest(String checkpoint, String h) {
    return 'طولانی‌ترین $h در $checkpoint';
  }

  @override
  String get routeAuto => 'خودکار بر اساس کشورهای مسیر';

  @override
  String get routeEdit => 'ویرایش مسیر';

  @override
  String get routePickHint =>
      'گذرگاه‌ها را به ترتیب عبور علامت بزنید. اگر چیزی علامت نخورد، خودکار انتخاب می‌کنیم.';

  @override
  String get routeResetAuto => 'بازگشت به خودکار';

  @override
  String get bordersTitle => 'مرزها';

  @override
  String get colCheckpoint => 'گذرگاه';

  @override
  String get colDirection => 'از ← به';

  @override
  String get borderArrived => 'رسید';

  @override
  String get borderLeft => 'خارج شد';

  @override
  String get hoursOnBorder => 'ساعت در مرز';

  @override
  String get exportBorders => 'مرزها به اکسل';

  @override
  String get noBordersYet => 'هنوز مرزی نیست';

  @override
  String weeksN(String n) {
    return '$n هفته';
  }

  @override
  String get weekCol => 'هفته';

  @override
  String get crossingsCol => 'عبورها';

  @override
  String get avgHoursCol => 'میانگین، ساعت';

  @override
  String get maxHoursCol => 'بیشینه، ساعت';

  @override
  String get tripsCol => 'سفرها';

  @override
  String get avgTransitCol => 'در راه، روز';

  @override
  String get avgBorderCol => 'در مرزها، ساعت';

  @override
  String get analyticsByRoute => 'بر اساس مسیر';

  @override
  String get analyticsEmpty => 'هنوز داده کافی نیست: حدود یک ماه سفر لازم است.';

  @override
  String get addCheckpoint => 'افزودن گذرگاه';

  @override
  String get countryA => 'کشور الف';

  @override
  String get countryB => 'کشور ب';

  @override
  String get radiusKm => 'شعاع، کیلومتر';

  @override
  String get checkpointActive => 'فعال';

  @override
  String get checkpointInactive => 'غیرفعال';

  @override
  String get noCheckpoints =>
      'هنوز گذرگاهی نیست. اولین را اضافه کنید: طرح مسیر و ثبت خودکار مرز به آن وابسته است.';

  @override
  String get settingBorderAutodetect => 'ثبت خودکار مرز با GPS';

  @override
  String get settingBorderAutodetectHint =>
      'کامیون در شعاع گذرگاه: رسیدن ثبت می‌شود؛ هنگام خروج: عبور از مرز';

  @override
  String get settingEtaEnabled => 'زمان تقریبی رسیدن';

  @override
  String get settingEtaEnabledHint =>
      'خارج از مشخصات: تصمیم با کارفرماست. مشتری و توزیع‌کننده می‌بینند';

  @override
  String get settingEtaKmh => 'سرعت میانگین برای برآورد، کیلومتر بر ساعت';

  @override
  String get settingEtaBorderHours => 'ساعت پیش‌فرض در مرز';

  @override
  String get settingStaleMinutes => '«بدون اتصال» پس از، دقیقه';

  @override
  String get trackingSettings => 'ردیابی و مرزها';

  @override
  String get mediaTitle => 'عکس و ویدئو';

  @override
  String get trkShareLink => 'اشتراک‌گذاری پیوند';

  @override
  String get trkRevokeLink => 'لغو پیوند';

  @override
  String get trkShareTitle => 'پیوند پیگیری';

  @override
  String get trkShareText =>
      'هر کسی با این پیوند بدون ورود، مسیر، کامیون‌ها و مرزهای سفارش را می‌بیند. قیمت‌ها، تلفن‌ها و اسناد نمایش داده نمی‌شوند.';

  @override
  String get trkLinkCopied => 'پیوند کپی شد';

  @override
  String get trkLinkRevoked => 'پیوند لغو شد و دیگر باز نمی‌شود';

  @override
  String get trkRevokeConfirm =>
      'پیوند لغو شود؟ دیگر نمی‌توان با آن سفارش را باز کرد.';

  @override
  String trkDeliveredOf(String n, String total) {
    return '$n از $total تحویل شد';
  }

  @override
  String trkMovingN(String n) {
    return 'در راه: $n';
  }

  @override
  String trkPublicTitle(String number) {
    return 'پیگیری سفارش $number';
  }

  @override
  String get trkPublicHint => 'صفحه هر چند دقیقه خودکار به‌روز می‌شود';

  @override
  String get errLinkInvalid =>
      'پیوند پیدا نشد یا لغو شده است. از فرستنده پیوند جدید بخواهید.';

  @override
  String get errLinkExpired =>
      'این پیوند دیگر معتبر نیست: سفارش به پایان رسیده است.';

  @override
  String get trkSelectOrder =>
      'برای دیدن نقشه و کامیون‌ها یک سفارش را انتخاب کنید';

  @override
  String get trkNoOrdersClient =>
      'هنوز سفارشی نیست. وقتی توزیع‌کننده سفارش شما را ثبت کند، اینجا نمایش داده می‌شود.';

  @override
  String get trkNoTrucksYet =>
      'در جستجوی کامیون — به محض اینکه راننده سفارش را بپذیرد اینجا نمایش داده می‌شود';

  @override
  String get trkNoMediaYet =>
      'ویدئو و عکس بارنامه پس از بارگیری نمایش داده می‌شوند';

  @override
  String get trkLastBorder => 'آخرین مرز';

  @override
  String trkAtCheckpointQ(String name) {
    return 'آیا در گذرگاه $name هستید؟';
  }

  @override
  String get trkMarkPassed => 'ثبت عبور';

  @override
  String get trkOtherBorder => 'مرز دیگر';

  @override
  String get trkRouteCheckpoints => 'گذرگاه‌های مسیر';

  @override
  String trkBorderMarked(String name) {
    return 'مرز ثبت شد: $name';
  }

  @override
  String get trkBorderSheetTitle => 'از کدام مرز عبور کردید؟';

  @override
  String trkCondDeposit(String amount) {
    return 'ودیعه $amount — پس از پذیرش واریز کنید';
  }

  @override
  String trkCondTime(String minutes) {
    return '$minutes دقیقه برای واریز و بارگذاری رسید';
  }

  @override
  String get trkCondForfeit =>
      'اگر پس از بررسی رسید انصراف دهید، ودیعه بازگردانده نمی‌شود';

  @override
  String get trkHoldToAccept => 'برای پذیرش نگه دارید';

  @override
  String get trkHoldHint => 'دکمه را یک ثانیه نگه دارید';

  @override
  String get trkDisplay => 'نمایش';

  @override
  String get trkBigFont => 'متن بزرگ';

  @override
  String get trkHighContrast => 'کنتراست بالا';

  @override
  String get trkBigFontHint => 'متن و دکمه‌های بزرگ‌تر — راحت‌تر در کابین';

  @override
  String get trkHighContrastHint => 'متن‌های فرعی روشن‌تر — خواناتر زیر آفتاب';

  @override
  String get trkImportant => 'مهم';

  @override
  String get trkGeneral => 'عمومی';

  @override
  String get trkNoNotifications =>
      'هنوز اعلانی نیست. اخبار سفارش‌ها و سفرهای شما اینجا نمایش داده می‌شود.';

  @override
  String get trkNoTripsDriver =>
      'هنوز سفری نیست. از زبانه «سفارش‌ها» سفارش بگیرید.';

  @override
  String get trkNoCarsYet =>
      'فهرست خودروها پس از تخصیص توسط توزیع‌کننده نمایش داده می‌شود';

  @override
  String get trkWhereNowTitle => 'اکنون کجاست';

  @override
  String get trkOpenOrder => 'باز کردن سفارش';

  @override
  String trkShowMore(String n) {
    return '$n مورد دیگر';
  }

  @override
  String get settingNoGpsHours => '«بدون داده» درباره کامیون پس از، ساعت';

  @override
  String get ctyIntoKZ => 'قزاقستان';

  @override
  String get ctyIntoUZ => 'ازبکستان';

  @override
  String get ctyIntoKG => 'قرقیزستان';

  @override
  String get ctyIntoTM => 'ترکمنستان';

  @override
  String get ctyIntoIR => 'ایران';

  @override
  String get ctyIntoCN => 'چین';

  @override
  String get ctyIntoRU => 'روسیه';

  @override
  String get ctyIntoTJ => 'تاجیکستان';

  @override
  String get ctyIntoAZ => 'آذربایجان';

  @override
  String get ctyIntoGE => 'گرجستان';

  @override
  String get ctyIntoTR => 'ترکیه';

  @override
  String get ctyIntoAF => 'افغانستان';

  @override
  String get trkNoOrdersDriver =>
      'فعلاً سفارشی برای کامیون شما نیست. وقتی سفارش مناسبی بیاید اعلان دریافت می‌کنید؛ برای به‌روزرسانی به پایین بکشید.';

  @override
  String get errDeletionRequested =>
      'کاربر درخواست حذف حساب داده است، رفع انسداد ممکن نیست';

  @override
  String get invalidPhoneOrPassword => 'شماره تلفن یا رمز عبور اشتباه است';

  @override
  String get driverLoginHint =>
      'نام کاربری و رمز عبور را دیسپچر می‌دهد. رمز را فراموش کرده‌اید؟ از دیسپچر بخواهید آن را بازنشانی کند.';

  @override
  String get changePassword => 'تغییر رمز عبور';

  @override
  String get changeTempPasswordTitle => 'رمز عبور خود را انتخاب کنید';

  @override
  String get changeTempPasswordText =>
      'اکنون رمز موقت دیسپچر را دارید. رمز خودتان را انتخاب کنید تا فقط شما بتوانید وارد شوید.';

  @override
  String get passwordChanged => 'رمز عبور تغییر کرد';

  @override
  String get addDriver => 'افزودن راننده';

  @override
  String get driverAccountCreated => 'حساب راننده ایجاد شد';

  @override
  String get driverPasswordReset => 'رمز عبور راننده بازنشانی شد';

  @override
  String get driverCredentialsText =>
      'نام کاربری و رمز موقت را به راننده بدهید. در اولین ورود، برنامه رمز جدیدی می‌خواهد. رمز موقت دوباره نمایش داده نمی‌شود.';

  @override
  String get loginLabel => 'نام کاربری';

  @override
  String get tempPassword => 'رمز موقت';

  @override
  String get resetPassword => 'بازنشانی رمز عبور';

  @override
  String get resetPasswordConfirm =>
      'رمز قبلی دیگر کار نمی‌کند و راننده از برنامه در همه گوشی‌ها خارج می‌شود.';

  @override
  String get tempPasswordNotChanged => 'رمز موقت تغییر نکرده است';

  @override
  String get copyLoginPassword => 'کپی نام کاربری و رمز';

  @override
  String credentialsCopyText(String login, String password) {
    return 'ورود به KVIN: نام کاربری $login، رمز $password';
  }

  @override
  String get newPasswordSame => 'رمز جدید باید با رمز قبلی متفاوت باشد';

  @override
  String get gpsSuspect => 'GPS مشکوک';

  @override
  String get gpsMocked => 'گوشی از برنامه جعل موقعیت خبر داد';

  @override
  String gpsSpeedJump(String kmh) {
    return 'پرش نقطه: $kmh کیلومتر بر ساعت، کامیون این‌طور حرکت نمی‌کند';
  }

  @override
  String get gpsChecked => 'بررسی شد';

  @override
  String get inbox => 'صندوق ورودی';

  @override
  String get inboxEmpty => 'همه بررسی شده، چیزی در انتظار نیست';

  @override
  String get inboxReceipt => 'رسید سپرده برای بررسی';

  @override
  String get inboxDriverDocs => 'مدارک راننده برای بررسی';

  @override
  String get inboxRefused => 'راننده پس از سپرده انصراف داد';

  @override
  String get inboxRefund => 'بازگرداندن سپرده به راننده';

  @override
  String get inboxDispute => 'اختلاف درباره سفر';

  @override
  String get inboxNoGps => 'موقعیت GPS از کامیون نمی‌رسد';

  @override
  String get tripNotes => 'یادداشت‌های اپراتور';

  @override
  String get addNote => 'افزودن یادداشت';

  @override
  String pickedCount(String n) {
    return 'انتخاب‌شده: $n';
  }

  @override
  String get etaLabel => 'رسیدن';

  @override
  String etaApprox(String time) {
    return 'حدود $time';
  }

  @override
  String kmLeft(String km) {
    return '$km کیلومتر مانده';
  }

  @override
  String get batterySettings => 'تنظیمات باتری';

  @override
  String get copyOrder => 'ایجاد سفارش مشابه';
}
