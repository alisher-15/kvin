import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_fa.dart';
import 'app_localizations_kk.dart';
import 'app_localizations_ru.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of L
/// returned by `L.of(context)`.
///
/// Applications need to include `L.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: L.localizationsDelegates,
///   supportedLocales: L.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the L.supportedLocales
/// property.
abstract class L {
  L(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static L of(BuildContext context) {
    return Localizations.of<L>(context, L)!;
  }

  static const LocalizationsDelegate<L> delegate = _LDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('fa'),
    Locale('kk'),
    Locale('ru'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In ru, this message translates to:
  /// **'KVIN'**
  String get appTitle;

  /// No description provided for @save.
  ///
  /// In ru, this message translates to:
  /// **'Сохранить'**
  String get save;

  /// No description provided for @cancel.
  ///
  /// In ru, this message translates to:
  /// **'Отмена'**
  String get cancel;

  /// No description provided for @close.
  ///
  /// In ru, this message translates to:
  /// **'Закрыть'**
  String get close;

  /// No description provided for @confirm.
  ///
  /// In ru, this message translates to:
  /// **'Подтвердить'**
  String get confirm;

  /// No description provided for @retry.
  ///
  /// In ru, this message translates to:
  /// **'Повторить'**
  String get retry;

  /// No description provided for @next.
  ///
  /// In ru, this message translates to:
  /// **'Далее'**
  String get next;

  /// No description provided for @done.
  ///
  /// In ru, this message translates to:
  /// **'Готово'**
  String get done;

  /// No description provided for @edit.
  ///
  /// In ru, this message translates to:
  /// **'Изменить'**
  String get edit;

  /// No description provided for @delete.
  ///
  /// In ru, this message translates to:
  /// **'Удалить'**
  String get delete;

  /// No description provided for @add.
  ///
  /// In ru, this message translates to:
  /// **'Добавить'**
  String get add;

  /// No description provided for @search.
  ///
  /// In ru, this message translates to:
  /// **'Поиск'**
  String get search;

  /// No description provided for @refresh.
  ///
  /// In ru, this message translates to:
  /// **'Обновить'**
  String get refresh;

  /// No description provided for @yes.
  ///
  /// In ru, this message translates to:
  /// **'Да'**
  String get yes;

  /// No description provided for @no.
  ///
  /// In ru, this message translates to:
  /// **'Нет'**
  String get no;

  /// No description provided for @loading.
  ///
  /// In ru, this message translates to:
  /// **'Загрузка…'**
  String get loading;

  /// No description provided for @errorGeneric.
  ///
  /// In ru, this message translates to:
  /// **'Что-то пошло не так'**
  String get errorGeneric;

  /// No description provided for @noData.
  ///
  /// In ru, this message translates to:
  /// **'Пока пусто'**
  String get noData;

  /// No description provided for @required.
  ///
  /// In ru, this message translates to:
  /// **'Обязательное поле'**
  String get required;

  /// No description provided for @language.
  ///
  /// In ru, this message translates to:
  /// **'Язык'**
  String get language;

  /// No description provided for @logout.
  ///
  /// In ru, this message translates to:
  /// **'Выйти'**
  String get logout;

  /// No description provided for @notifications.
  ///
  /// In ru, this message translates to:
  /// **'Уведомления'**
  String get notifications;

  /// No description provided for @markAllRead.
  ///
  /// In ru, this message translates to:
  /// **'Прочитать все'**
  String get markAllRead;

  /// No description provided for @call.
  ///
  /// In ru, this message translates to:
  /// **'Позвонить'**
  String get call;

  /// No description provided for @open.
  ///
  /// In ru, this message translates to:
  /// **'Открыть'**
  String get open;

  /// No description provided for @details.
  ///
  /// In ru, this message translates to:
  /// **'Подробнее'**
  String get details;

  /// No description provided for @comment.
  ///
  /// In ru, this message translates to:
  /// **'Комментарий'**
  String get comment;

  /// No description provided for @reason.
  ///
  /// In ru, this message translates to:
  /// **'Причина'**
  String get reason;

  /// No description provided for @status.
  ///
  /// In ru, this message translates to:
  /// **'Статус'**
  String get status;

  /// No description provided for @total.
  ///
  /// In ru, this message translates to:
  /// **'Итого'**
  String get total;

  /// No description provided for @phone.
  ///
  /// In ru, this message translates to:
  /// **'Телефон'**
  String get phone;

  /// No description provided for @settings.
  ///
  /// In ru, this message translates to:
  /// **'Настройки'**
  String get settings;

  /// No description provided for @copy.
  ///
  /// In ru, this message translates to:
  /// **'Скопировать'**
  String get copy;

  /// No description provided for @copied.
  ///
  /// In ru, this message translates to:
  /// **'Скопировано'**
  String get copied;

  /// No description provided for @saved.
  ///
  /// In ru, this message translates to:
  /// **'Сохранено'**
  String get saved;

  /// No description provided for @filterAll.
  ///
  /// In ru, this message translates to:
  /// **'Все'**
  String get filterAll;

  /// No description provided for @profile.
  ///
  /// In ru, this message translates to:
  /// **'Профиль'**
  String get profile;

  /// No description provided for @download.
  ///
  /// In ru, this message translates to:
  /// **'Скачать'**
  String get download;

  /// No description provided for @loginTitle.
  ///
  /// In ru, this message translates to:
  /// **'Вход'**
  String get loginTitle;

  /// No description provided for @loginSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Перевозка автомобилей и грузов'**
  String get loginSubtitle;

  /// No description provided for @phoneLabel.
  ///
  /// In ru, this message translates to:
  /// **'Номер телефона'**
  String get phoneLabel;

  /// No description provided for @sendCode.
  ///
  /// In ru, this message translates to:
  /// **'Получить код'**
  String get sendCode;

  /// No description provided for @codeSentTo.
  ///
  /// In ru, this message translates to:
  /// **'Код отправлен на {phone}'**
  String codeSentTo(String phone);

  /// No description provided for @codeLabel.
  ///
  /// In ru, this message translates to:
  /// **'Код из SMS'**
  String get codeLabel;

  /// No description provided for @signIn.
  ///
  /// In ru, this message translates to:
  /// **'Войти'**
  String get signIn;

  /// No description provided for @changePhone.
  ///
  /// In ru, this message translates to:
  /// **'Изменить номер'**
  String get changePhone;

  /// No description provided for @resendCode.
  ///
  /// In ru, this message translates to:
  /// **'Отправить код ещё раз'**
  String get resendCode;

  /// No description provided for @invalidCode.
  ///
  /// In ru, this message translates to:
  /// **'Неверный или устаревший код'**
  String get invalidCode;

  /// No description provided for @blockedTitle.
  ///
  /// In ru, this message translates to:
  /// **'Доступ заблокирован'**
  String get blockedTitle;

  /// No description provided for @blockedText.
  ///
  /// In ru, this message translates to:
  /// **'Ваш аккаунт заблокирован. Свяжитесь с диспетчером.'**
  String get blockedText;

  /// No description provided for @roleDriver.
  ///
  /// In ru, this message translates to:
  /// **'Водитель'**
  String get roleDriver;

  /// No description provided for @roleClient.
  ///
  /// In ru, this message translates to:
  /// **'Клиент'**
  String get roleClient;

  /// No description provided for @roleDispatcher.
  ///
  /// In ru, this message translates to:
  /// **'Диспетчер'**
  String get roleDispatcher;

  /// No description provided for @roleAdmin.
  ///
  /// In ru, this message translates to:
  /// **'Администратор'**
  String get roleAdmin;

  /// No description provided for @onboardingTitle.
  ///
  /// In ru, this message translates to:
  /// **'Регистрация водителя'**
  String get onboardingTitle;

  /// No description provided for @stepProfile.
  ///
  /// In ru, this message translates to:
  /// **'Профиль'**
  String get stepProfile;

  /// No description provided for @stepTruck.
  ///
  /// In ru, this message translates to:
  /// **'Машина и кузов'**
  String get stepTruck;

  /// No description provided for @stepDocuments.
  ///
  /// In ru, this message translates to:
  /// **'Документы'**
  String get stepDocuments;

  /// No description provided for @fullName.
  ///
  /// In ru, this message translates to:
  /// **'ФИО'**
  String get fullName;

  /// No description provided for @citizenship.
  ///
  /// In ru, this message translates to:
  /// **'Гражданство'**
  String get citizenship;

  /// No description provided for @extraContact.
  ///
  /// In ru, this message translates to:
  /// **'Доп. контакт (WhatsApp / Telegram)'**
  String get extraContact;

  /// No description provided for @acceptTerms.
  ///
  /// In ru, this message translates to:
  /// **'Я принимаю публичную оферту (включая правила залога) и даю согласие на обработку персональных данных'**
  String get acceptTerms;

  /// No description provided for @tractorPlate.
  ///
  /// In ru, this message translates to:
  /// **'Госномер тягача'**
  String get tractorPlate;

  /// No description provided for @trailerPlate.
  ///
  /// In ru, this message translates to:
  /// **'Госномер прицепа'**
  String get trailerPlate;

  /// No description provided for @truckModel.
  ///
  /// In ru, this message translates to:
  /// **'Марка / модель'**
  String get truckModel;

  /// No description provided for @capacity.
  ///
  /// In ru, this message translates to:
  /// **'Вместимость, авто'**
  String get capacity;

  /// No description provided for @documentsHint.
  ///
  /// In ru, this message translates to:
  /// **'Сфотографируйте каждый документ. Диспетчер проверит их, обычно в течение дня.'**
  String get documentsHint;

  /// No description provided for @takePhoto.
  ///
  /// In ru, this message translates to:
  /// **'Камера'**
  String get takePhoto;

  /// No description provided for @fromGallery.
  ///
  /// In ru, this message translates to:
  /// **'Галерея / файл'**
  String get fromGallery;

  /// No description provided for @expiresAt.
  ///
  /// In ru, this message translates to:
  /// **'Действует до'**
  String get expiresAt;

  /// No description provided for @docPages.
  ///
  /// In ru, this message translates to:
  /// **'Фото: {n}'**
  String docPages(String n);

  /// No description provided for @submit.
  ///
  /// In ru, this message translates to:
  /// **'Отправить'**
  String get submit;

  /// No description provided for @verifIncomplete.
  ///
  /// In ru, this message translates to:
  /// **'Заполните профиль, автовоз и все документы'**
  String get verifIncomplete;

  /// No description provided for @verifPending.
  ///
  /// In ru, this message translates to:
  /// **'Документы на проверке'**
  String get verifPending;

  /// No description provided for @verifRejected.
  ///
  /// In ru, this message translates to:
  /// **'Есть отклонённые документы'**
  String get verifRejected;

  /// No description provided for @verifExpired.
  ///
  /// In ru, this message translates to:
  /// **'Истёк срок документа'**
  String get verifExpired;

  /// No description provided for @verifVerified.
  ///
  /// In ru, this message translates to:
  /// **'Проверен'**
  String get verifVerified;

  /// No description provided for @docPending.
  ///
  /// In ru, this message translates to:
  /// **'На проверке'**
  String get docPending;

  /// No description provided for @docApproved.
  ///
  /// In ru, this message translates to:
  /// **'Принят'**
  String get docApproved;

  /// No description provided for @docRejected.
  ///
  /// In ru, this message translates to:
  /// **'Отклонён'**
  String get docRejected;

  /// No description provided for @docMissing.
  ///
  /// In ru, this message translates to:
  /// **'Не загружен'**
  String get docMissing;

  /// No description provided for @rejectReasonText.
  ///
  /// In ru, this message translates to:
  /// **'Причина: {reason}'**
  String rejectReasonText(String reason);

  /// No description provided for @tabOrders.
  ///
  /// In ru, this message translates to:
  /// **'Заказы'**
  String get tabOrders;

  /// No description provided for @tabMyTrips.
  ///
  /// In ru, this message translates to:
  /// **'Мои рейсы'**
  String get tabMyTrips;

  /// No description provided for @noOrders.
  ///
  /// In ru, this message translates to:
  /// **'Сейчас нет открытых заказов для вашей машины'**
  String get noOrders;

  /// No description provided for @loadingAt.
  ///
  /// In ru, this message translates to:
  /// **'Погрузка'**
  String get loadingAt;

  /// No description provided for @carsCount.
  ///
  /// In ru, this message translates to:
  /// **'Авто: {n}'**
  String carsCount(String n);

  /// No description provided for @freePlaces.
  ///
  /// In ru, this message translates to:
  /// **'Свободно мест: {n}'**
  String freePlaces(String n);

  /// No description provided for @onlyReserve.
  ///
  /// In ru, this message translates to:
  /// **'Мест нет — только резерв'**
  String get onlyReserve;

  /// No description provided for @ratePerCar.
  ///
  /// In ru, this message translates to:
  /// **'Ставка за авто'**
  String get ratePerCar;

  /// No description provided for @deposit.
  ///
  /// In ru, this message translates to:
  /// **'Залог'**
  String get deposit;

  /// No description provided for @reserveCount.
  ///
  /// In ru, this message translates to:
  /// **'В резерве: {n}'**
  String reserveCount(String n);

  /// No description provided for @transit.
  ///
  /// In ru, this message translates to:
  /// **'Транзит'**
  String get transit;

  /// No description provided for @bookAction.
  ///
  /// In ru, this message translates to:
  /// **'Записаться'**
  String get bookAction;

  /// No description provided for @joinReserve.
  ///
  /// In ru, this message translates to:
  /// **'Встать в резерв'**
  String get joinReserve;

  /// No description provided for @completeVerification.
  ///
  /// In ru, this message translates to:
  /// **'Пройдите проверку документов, чтобы записываться на заказы'**
  String get completeVerification;

  /// No description provided for @bookingTitle.
  ///
  /// In ru, this message translates to:
  /// **'Запись на заказ №{number}'**
  String bookingTitle(String number);

  /// No description provided for @holdTimer.
  ///
  /// In ru, this message translates to:
  /// **'Место забронировано ещё на {time}'**
  String holdTimer(String time);

  /// No description provided for @payDeposit.
  ///
  /// In ru, this message translates to:
  /// **'Переведите залог {amount} и загрузите чек'**
  String payDeposit(String amount);

  /// No description provided for @paymentDetails.
  ///
  /// In ru, this message translates to:
  /// **'Реквизиты для перевода'**
  String get paymentDetails;

  /// No description provided for @uploadReceipt.
  ///
  /// In ru, this message translates to:
  /// **'Загрузить чек'**
  String get uploadReceipt;

  /// No description provided for @replaceReceipt.
  ///
  /// In ru, this message translates to:
  /// **'Заменить чек'**
  String get replaceReceipt;

  /// No description provided for @receiptOnReview.
  ///
  /// In ru, this message translates to:
  /// **'Чек на проверке у диспетчера'**
  String get receiptOnReview;

  /// No description provided for @queueNo.
  ///
  /// In ru, this message translates to:
  /// **'Вы №{n} в очереди'**
  String queueNo(String n);

  /// No description provided for @reserveNo.
  ///
  /// In ru, this message translates to:
  /// **'Вы №{n} в резерве'**
  String reserveNo(String n);

  /// No description provided for @reserveOfferTitle.
  ///
  /// In ru, this message translates to:
  /// **'Вам предложено место!'**
  String get reserveOfferTitle;

  /// No description provided for @offerTimer.
  ///
  /// In ru, this message translates to:
  /// **'Оплатите залог в течение {time}'**
  String offerTimer(String time);

  /// No description provided for @cancelBooking.
  ///
  /// In ru, this message translates to:
  /// **'Отменить запись'**
  String get cancelBooking;

  /// No description provided for @leaveReserve.
  ///
  /// In ru, this message translates to:
  /// **'Выйти из резерва'**
  String get leaveReserve;

  /// No description provided for @cancelConfirmTitle.
  ///
  /// In ru, this message translates to:
  /// **'Отменить запись?'**
  String get cancelConfirmTitle;

  /// No description provided for @cancelRefundYes.
  ///
  /// In ru, this message translates to:
  /// **'Залог вернётся: бесплатная отмена до {deadline}.'**
  String cancelRefundYes(String deadline);

  /// No description provided for @cancelRefundNo.
  ///
  /// In ru, this message translates to:
  /// **'Залог не вернётся: бесплатная отмена была возможна до {deadline}.'**
  String cancelRefundNo(String deadline);

  /// No description provided for @cancelNoDeposit.
  ///
  /// In ru, this message translates to:
  /// **'Залог ещё не внесён — отмена без последствий.'**
  String get cancelNoDeposit;

  /// No description provided for @freeCancelUntil.
  ///
  /// In ru, this message translates to:
  /// **'Бесплатная отмена до {deadline}'**
  String freeCancelUntil(String deadline);

  /// No description provided for @bkHold.
  ///
  /// In ru, this message translates to:
  /// **'Бронь'**
  String get bkHold;

  /// No description provided for @bkOnReview.
  ///
  /// In ru, this message translates to:
  /// **'Чек на проверке'**
  String get bkOnReview;

  /// No description provided for @bkConfirmed.
  ///
  /// In ru, this message translates to:
  /// **'В очереди'**
  String get bkConfirmed;

  /// No description provided for @bkCompleted.
  ///
  /// In ru, this message translates to:
  /// **'Завершено'**
  String get bkCompleted;

  /// No description provided for @bkRejected.
  ///
  /// In ru, this message translates to:
  /// **'Чек отклонён'**
  String get bkRejected;

  /// No description provided for @bkExpired.
  ///
  /// In ru, this message translates to:
  /// **'Бронь истекла'**
  String get bkExpired;

  /// No description provided for @bkCancelledByDriver.
  ///
  /// In ru, this message translates to:
  /// **'Отменено вами'**
  String get bkCancelledByDriver;

  /// No description provided for @bkCancelledByCompany.
  ///
  /// In ru, this message translates to:
  /// **'Отменено компанией'**
  String get bkCancelledByCompany;

  /// No description provided for @bkNoShow.
  ///
  /// In ru, this message translates to:
  /// **'Неявка'**
  String get bkNoShow;

  /// No description provided for @bkReserve.
  ///
  /// In ru, this message translates to:
  /// **'Резерв'**
  String get bkReserve;

  /// No description provided for @bkReserveOffered.
  ///
  /// In ru, this message translates to:
  /// **'Предложено место'**
  String get bkReserveOffered;

  /// No description provided for @bkOfferExpired.
  ///
  /// In ru, this message translates to:
  /// **'Предложение истекло'**
  String get bkOfferExpired;

  /// No description provided for @bkReserveLeft.
  ///
  /// In ru, this message translates to:
  /// **'Вне резерва'**
  String get bkReserveLeft;

  /// No description provided for @depPending.
  ///
  /// In ru, this message translates to:
  /// **'На проверке'**
  String get depPending;

  /// No description provided for @depConfirmed.
  ///
  /// In ru, this message translates to:
  /// **'Внесён'**
  String get depConfirmed;

  /// No description provided for @depToRefund.
  ///
  /// In ru, this message translates to:
  /// **'К возврату'**
  String get depToRefund;

  /// No description provided for @depRefunded.
  ///
  /// In ru, this message translates to:
  /// **'Возвращён'**
  String get depRefunded;

  /// No description provided for @depForfeited.
  ///
  /// In ru, this message translates to:
  /// **'Удержан'**
  String get depForfeited;

  /// No description provided for @depSettled.
  ///
  /// In ru, this message translates to:
  /// **'Зачтён в выплату'**
  String get depSettled;

  /// No description provided for @depRejected.
  ///
  /// In ru, this message translates to:
  /// **'Отклонён'**
  String get depRejected;

  /// No description provided for @tripTitle.
  ///
  /// In ru, this message translates to:
  /// **'Рейс · заказ №{number}'**
  String tripTitle(String number);

  /// No description provided for @cars.
  ///
  /// In ru, this message translates to:
  /// **'Авто'**
  String get cars;

  /// No description provided for @carDocuments.
  ///
  /// In ru, this message translates to:
  /// **'Документы на авто'**
  String get carDocuments;

  /// No description provided for @noCarsYet.
  ///
  /// In ru, this message translates to:
  /// **'Авто ещё не распределены'**
  String get noCarsYet;

  /// No description provided for @actToLoading.
  ///
  /// In ru, this message translates to:
  /// **'Еду на погрузку'**
  String get actToLoading;

  /// No description provided for @actAtLoading.
  ///
  /// In ru, this message translates to:
  /// **'Я на погрузке'**
  String get actAtLoading;

  /// No description provided for @actLoaded.
  ///
  /// In ru, this message translates to:
  /// **'Погружен — видео и накладная'**
  String get actLoaded;

  /// No description provided for @actArrived.
  ///
  /// In ru, this message translates to:
  /// **'Прибыл на выгрузку'**
  String get actArrived;

  /// No description provided for @actUnloaded.
  ///
  /// In ru, this message translates to:
  /// **'Выгружен — видео и накладная'**
  String get actUnloaded;

  /// No description provided for @actBorder.
  ///
  /// In ru, this message translates to:
  /// **'Граница пройдена'**
  String get actBorder;

  /// No description provided for @chooseCountry.
  ///
  /// In ru, this message translates to:
  /// **'В какую страну въехали?'**
  String get chooseCountry;

  /// No description provided for @trackingOn.
  ///
  /// In ru, this message translates to:
  /// **'Геолокация передаётся'**
  String get trackingOn;

  /// No description provided for @trackingOff.
  ///
  /// In ru, this message translates to:
  /// **'Геолокация не передаётся'**
  String get trackingOff;

  /// No description provided for @pendingSync.
  ///
  /// In ru, this message translates to:
  /// **'Ждут отправки: {n}'**
  String pendingSync(String n);

  /// No description provided for @allSynced.
  ///
  /// In ru, this message translates to:
  /// **'Всё отправлено'**
  String get allSynced;

  /// No description provided for @locationPermissionNeeded.
  ///
  /// In ru, this message translates to:
  /// **'Разрешите доступ к геолокации «Всегда» — иначе клиент не увидит машину на карте'**
  String get locationPermissionNeeded;

  /// No description provided for @batteryHint.
  ///
  /// In ru, this message translates to:
  /// **'Отключите экономию батареи для приложения (Xiaomi, Huawei, Samsung), иначе телефон может остановить трекинг'**
  String get batteryHint;

  /// No description provided for @openSettings.
  ///
  /// In ru, this message translates to:
  /// **'Открыть настройки'**
  String get openSettings;

  /// No description provided for @recordVideo.
  ///
  /// In ru, this message translates to:
  /// **'Видеофиксация'**
  String get recordVideo;

  /// No description provided for @recording.
  ///
  /// In ru, this message translates to:
  /// **'Запись: {s} с'**
  String recording(String s);

  /// No description provided for @videoHint.
  ///
  /// In ru, this message translates to:
  /// **'Снимите машину с грузом целиком — до 15 секунд'**
  String get videoHint;

  /// No description provided for @startRecording.
  ///
  /// In ru, this message translates to:
  /// **'Начать запись'**
  String get startRecording;

  /// No description provided for @stopRecording.
  ///
  /// In ru, this message translates to:
  /// **'Остановить'**
  String get stopRecording;

  /// No description provided for @retake.
  ///
  /// In ru, this message translates to:
  /// **'Переснять'**
  String get retake;

  /// No description provided for @useVideo.
  ///
  /// In ru, this message translates to:
  /// **'Отправить видео'**
  String get useVideo;

  /// No description provided for @mobileOnly.
  ///
  /// In ru, this message translates to:
  /// **'Эта функция доступна в мобильном приложении'**
  String get mobileOnly;

  /// No description provided for @callDispatcher.
  ///
  /// In ru, this message translates to:
  /// **'Позвонить диспетчеру'**
  String get callDispatcher;

  /// No description provided for @tsFormed.
  ///
  /// In ru, this message translates to:
  /// **'Сформирован'**
  String get tsFormed;

  /// No description provided for @tsToLoading.
  ///
  /// In ru, this message translates to:
  /// **'Едет на погрузку'**
  String get tsToLoading;

  /// No description provided for @tsAtLoading.
  ///
  /// In ru, this message translates to:
  /// **'На погрузке'**
  String get tsAtLoading;

  /// No description provided for @tsInTransit.
  ///
  /// In ru, this message translates to:
  /// **'В пути'**
  String get tsInTransit;

  /// No description provided for @tsArrived.
  ///
  /// In ru, this message translates to:
  /// **'Прибыл'**
  String get tsArrived;

  /// No description provided for @tsUnloaded.
  ///
  /// In ru, this message translates to:
  /// **'Выгружен'**
  String get tsUnloaded;

  /// No description provided for @tsDisputed.
  ///
  /// In ru, this message translates to:
  /// **'Спор'**
  String get tsDisputed;

  /// No description provided for @tsClosed.
  ///
  /// In ru, this message translates to:
  /// **'Закрыт'**
  String get tsClosed;

  /// No description provided for @tsCancelled.
  ///
  /// In ru, this message translates to:
  /// **'Отменён'**
  String get tsCancelled;

  /// No description provided for @finance.
  ///
  /// In ru, this message translates to:
  /// **'Финансы'**
  String get finance;

  /// No description provided for @rate.
  ///
  /// In ru, this message translates to:
  /// **'Ставка'**
  String get rate;

  /// No description provided for @toPay.
  ///
  /// In ru, this message translates to:
  /// **'К выплате'**
  String get toPay;

  /// No description provided for @payoutToPay.
  ///
  /// In ru, this message translates to:
  /// **'Ожидает выплаты'**
  String get payoutToPay;

  /// No description provided for @payoutPaid.
  ///
  /// In ru, this message translates to:
  /// **'Выплачено'**
  String get payoutPaid;

  /// No description provided for @myOrders.
  ///
  /// In ru, this message translates to:
  /// **'Мои заказы'**
  String get myOrders;

  /// No description provided for @orderTitle.
  ///
  /// In ru, this message translates to:
  /// **'Заказ №{number}'**
  String orderTitle(String number);

  /// No description provided for @delivered.
  ///
  /// In ru, this message translates to:
  /// **'Доставлено'**
  String get delivered;

  /// No description provided for @inTransitCount.
  ///
  /// In ru, this message translates to:
  /// **'В пути'**
  String get inTransitCount;

  /// No description provided for @trucks.
  ///
  /// In ru, this message translates to:
  /// **'Машины'**
  String get trucks;

  /// No description provided for @updatedAgo.
  ///
  /// In ru, this message translates to:
  /// **'Обновлено {ago}'**
  String updatedAgo(String ago);

  /// No description provided for @noPosition.
  ///
  /// In ru, this message translates to:
  /// **'Нет данных о местоположении'**
  String get noPosition;

  /// No description provided for @timeline.
  ///
  /// In ru, this message translates to:
  /// **'Хронология'**
  String get timeline;

  /// No description provided for @videos.
  ///
  /// In ru, this message translates to:
  /// **'Видео'**
  String get videos;

  /// No description provided for @loadingVideo.
  ///
  /// In ru, this message translates to:
  /// **'Видео погрузки'**
  String get loadingVideo;

  /// No description provided for @unloadingVideo.
  ///
  /// In ru, this message translates to:
  /// **'Видео выгрузки'**
  String get unloadingVideo;

  /// No description provided for @disputePhoto.
  ///
  /// In ru, this message translates to:
  /// **'Фото претензии'**
  String get disputePhoto;

  /// No description provided for @acceptTrip.
  ///
  /// In ru, this message translates to:
  /// **'Принять рейс'**
  String get acceptTrip;

  /// No description provided for @rejectTrip.
  ///
  /// In ru, this message translates to:
  /// **'Отклонить'**
  String get rejectTrip;

  /// No description provided for @rejectHint.
  ///
  /// In ru, this message translates to:
  /// **'Опишите проблему'**
  String get rejectHint;

  /// No description provided for @addPhotos.
  ///
  /// In ru, this message translates to:
  /// **'Добавить фото'**
  String get addPhotos;

  /// No description provided for @acceptConfirm.
  ///
  /// In ru, this message translates to:
  /// **'Подтвердите, что все авто получены без претензий'**
  String get acceptConfirm;

  /// No description provided for @waitingAcceptance.
  ///
  /// In ru, this message translates to:
  /// **'Ждёт вашей приёмки'**
  String get waitingAcceptance;

  /// No description provided for @decisionAccepted.
  ///
  /// In ru, this message translates to:
  /// **'Принято'**
  String get decisionAccepted;

  /// No description provided for @decisionRejected.
  ///
  /// In ru, this message translates to:
  /// **'Отклонено'**
  String get decisionRejected;

  /// No description provided for @driver.
  ///
  /// In ru, this message translates to:
  /// **'Водитель'**
  String get driver;

  /// No description provided for @truck.
  ///
  /// In ru, this message translates to:
  /// **'Машина'**
  String get truck;

  /// No description provided for @minutesAgo.
  ///
  /// In ru, this message translates to:
  /// **'{n} мин назад'**
  String minutesAgo(String n);

  /// No description provided for @hoursAgo.
  ///
  /// In ru, this message translates to:
  /// **'{n} ч назад'**
  String hoursAgo(String n);

  /// No description provided for @daysAgo.
  ///
  /// In ru, this message translates to:
  /// **'{n} дн назад'**
  String daysAgo(String n);

  /// No description provided for @justNow.
  ///
  /// In ru, this message translates to:
  /// **'только что'**
  String get justNow;

  /// No description provided for @borderEvent.
  ///
  /// In ru, this message translates to:
  /// **'Граница: {country}'**
  String borderEvent(String country);

  /// No description provided for @osDraft.
  ///
  /// In ru, this message translates to:
  /// **'Черновик'**
  String get osDraft;

  /// No description provided for @osPublished.
  ///
  /// In ru, this message translates to:
  /// **'Идёт запись'**
  String get osPublished;

  /// No description provided for @osStaffed.
  ///
  /// In ru, this message translates to:
  /// **'Укомплектован'**
  String get osStaffed;

  /// No description provided for @osInProgress.
  ///
  /// In ru, this message translates to:
  /// **'В работе'**
  String get osInProgress;

  /// No description provided for @osCompleted.
  ///
  /// In ru, this message translates to:
  /// **'Завершён'**
  String get osCompleted;

  /// No description provided for @osCancelled.
  ///
  /// In ru, this message translates to:
  /// **'Отменён'**
  String get osCancelled;

  /// No description provided for @dashboard.
  ///
  /// In ru, this message translates to:
  /// **'Сводка'**
  String get dashboard;

  /// No description provided for @drivers.
  ///
  /// In ru, this message translates to:
  /// **'Водители'**
  String get drivers;

  /// No description provided for @clients.
  ///
  /// In ru, this message translates to:
  /// **'Клиенты'**
  String get clients;

  /// No description provided for @orders.
  ///
  /// In ru, this message translates to:
  /// **'Заказы'**
  String get orders;

  /// No description provided for @monitoring.
  ///
  /// In ru, this message translates to:
  /// **'Мониторинг'**
  String get monitoring;

  /// No description provided for @disputes.
  ///
  /// In ru, this message translates to:
  /// **'Споры'**
  String get disputes;

  /// No description provided for @deposits.
  ///
  /// In ru, this message translates to:
  /// **'Залоги'**
  String get deposits;

  /// No description provided for @payouts.
  ///
  /// In ru, this message translates to:
  /// **'Выплаты'**
  String get payouts;

  /// No description provided for @admin.
  ///
  /// In ru, this message translates to:
  /// **'Администрирование'**
  String get admin;

  /// No description provided for @audit.
  ///
  /// In ru, this message translates to:
  /// **'Журнал действий'**
  String get audit;

  /// No description provided for @dashAttention.
  ///
  /// In ru, this message translates to:
  /// **'Требует внимания'**
  String get dashAttention;

  /// No description provided for @dashNothingPending.
  ///
  /// In ru, this message translates to:
  /// **'Без задач'**
  String get dashNothingPending;

  /// No description provided for @dashDriversPending.
  ///
  /// In ru, this message translates to:
  /// **'Водители на проверке'**
  String get dashDriversPending;

  /// No description provided for @dashReceipts.
  ///
  /// In ru, this message translates to:
  /// **'Чеки на проверке'**
  String get dashReceipts;

  /// No description provided for @dashDisputes.
  ///
  /// In ru, this message translates to:
  /// **'Открытые споры'**
  String get dashDisputes;

  /// No description provided for @dashAwaiting.
  ///
  /// In ru, this message translates to:
  /// **'Ждут приёмки клиентом'**
  String get dashAwaiting;

  /// No description provided for @dashRefunds.
  ///
  /// In ru, this message translates to:
  /// **'Залоги к возврату'**
  String get dashRefunds;

  /// No description provided for @dashPayouts.
  ///
  /// In ru, this message translates to:
  /// **'Выплаты к выполнению'**
  String get dashPayouts;

  /// No description provided for @dashActiveTrips.
  ///
  /// In ru, this message translates to:
  /// **'Активные рейсы'**
  String get dashActiveTrips;

  /// No description provided for @dashStale.
  ///
  /// In ru, this message translates to:
  /// **'Нет связи с машиной'**
  String get dashStale;

  /// No description provided for @dashOpenOrders.
  ///
  /// In ru, this message translates to:
  /// **'Открытые заказы'**
  String get dashOpenOrders;

  /// No description provided for @approve.
  ///
  /// In ru, this message translates to:
  /// **'Принять'**
  String get approve;

  /// No description provided for @reject.
  ///
  /// In ru, this message translates to:
  /// **'Отклонить'**
  String get reject;

  /// No description provided for @block.
  ///
  /// In ru, this message translates to:
  /// **'Заблокировать'**
  String get block;

  /// No description provided for @unblock.
  ///
  /// In ru, this message translates to:
  /// **'Разблокировать'**
  String get unblock;

  /// No description provided for @blocked.
  ///
  /// In ru, this message translates to:
  /// **'Заблокирован'**
  String get blocked;

  /// No description provided for @enterReason.
  ///
  /// In ru, this message translates to:
  /// **'Укажите причину'**
  String get enterReason;

  /// No description provided for @newClient.
  ///
  /// In ru, this message translates to:
  /// **'Новый клиент'**
  String get newClient;

  /// No description provided for @companyName.
  ///
  /// In ru, this message translates to:
  /// **'Компания'**
  String get companyName;

  /// No description provided for @contactName.
  ///
  /// In ru, this message translates to:
  /// **'Контактное лицо'**
  String get contactName;

  /// No description provided for @addClientUser.
  ///
  /// In ru, this message translates to:
  /// **'Добавить пользователя клиента'**
  String get addClientUser;

  /// No description provided for @newOrder.
  ///
  /// In ru, this message translates to:
  /// **'Новый заказ'**
  String get newOrder;

  /// No description provided for @client.
  ///
  /// In ru, this message translates to:
  /// **'Клиент'**
  String get client;

  /// No description provided for @origin.
  ///
  /// In ru, this message translates to:
  /// **'Пункт погрузки'**
  String get origin;

  /// No description provided for @destination.
  ///
  /// In ru, this message translates to:
  /// **'Пункт выгрузки'**
  String get destination;

  /// No description provided for @transitCountries.
  ///
  /// In ru, this message translates to:
  /// **'Страны транзита (коды через запятую: UZ, TM)'**
  String get transitCountries;

  /// No description provided for @loadingDate.
  ///
  /// In ru, this message translates to:
  /// **'Дата и время погрузки'**
  String get loadingDate;

  /// No description provided for @notes.
  ///
  /// In ru, this message translates to:
  /// **'Примечание'**
  String get notes;

  /// No description provided for @publish.
  ///
  /// In ru, this message translates to:
  /// **'Опубликовать'**
  String get publish;

  /// No description provided for @unpublish.
  ///
  /// In ru, this message translates to:
  /// **'Снять с публикации'**
  String get unpublish;

  /// No description provided for @cancelOrder.
  ///
  /// In ru, this message translates to:
  /// **'Отменить заказ'**
  String get cancelOrder;

  /// No description provided for @reschedule.
  ///
  /// In ru, this message translates to:
  /// **'Перенести дату'**
  String get reschedule;

  /// No description provided for @importExcel.
  ///
  /// In ru, this message translates to:
  /// **'Импорт из Excel'**
  String get importExcel;

  /// No description provided for @downloadTemplate.
  ///
  /// In ru, this message translates to:
  /// **'Шаблон Excel'**
  String get downloadTemplate;

  /// No description provided for @addCar.
  ///
  /// In ru, this message translates to:
  /// **'Добавить авто'**
  String get addCar;

  /// No description provided for @vin.
  ///
  /// In ru, this message translates to:
  /// **'VIN'**
  String get vin;

  /// No description provided for @make.
  ///
  /// In ru, this message translates to:
  /// **'Марка'**
  String get make;

  /// No description provided for @model.
  ///
  /// In ru, this message translates to:
  /// **'Модель'**
  String get model;

  /// No description provided for @year.
  ///
  /// In ru, this message translates to:
  /// **'Год'**
  String get year;

  /// No description provided for @color.
  ///
  /// In ru, this message translates to:
  /// **'Цвет'**
  String get color;

  /// No description provided for @importPreview.
  ///
  /// In ru, this message translates to:
  /// **'Строк: {ok}, с ошибками: {bad}'**
  String importPreview(String bad, String ok);

  /// No description provided for @importDone.
  ///
  /// In ru, this message translates to:
  /// **'Импортировано авто: {n}'**
  String importDone(String n);

  /// No description provided for @uploadDocs.
  ///
  /// In ru, this message translates to:
  /// **'Загрузить документы'**
  String get uploadDocs;

  /// No description provided for @bulkDocsHint.
  ///
  /// In ru, this message translates to:
  /// **'Можно выбрать много файлов сразу: если имя файла начинается с VIN, он привяжется к авто автоматически'**
  String get bulkDocsHint;

  /// No description provided for @unmatchedFiles.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось привязать: {files}'**
  String unmatchedFiles(String files);

  /// No description provided for @tabCars.
  ///
  /// In ru, this message translates to:
  /// **'Авто'**
  String get tabCars;

  /// No description provided for @tabQueue.
  ///
  /// In ru, this message translates to:
  /// **'Очередь'**
  String get tabQueue;

  /// No description provided for @tabTrips.
  ///
  /// In ru, this message translates to:
  /// **'Рейсы'**
  String get tabTrips;

  /// No description provided for @reserve.
  ///
  /// In ru, this message translates to:
  /// **'Резерв'**
  String get reserve;

  /// No description provided for @receipt.
  ///
  /// In ru, this message translates to:
  /// **'Чек'**
  String get receipt;

  /// No description provided for @confirmReceipt.
  ///
  /// In ru, this message translates to:
  /// **'Подтвердить залог'**
  String get confirmReceipt;

  /// No description provided for @rejectReceipt.
  ///
  /// In ru, this message translates to:
  /// **'Отклонить чек'**
  String get rejectReceipt;

  /// No description provided for @removeBooking.
  ///
  /// In ru, this message translates to:
  /// **'Снять с заказа'**
  String get removeBooking;

  /// No description provided for @moveUp.
  ///
  /// In ru, this message translates to:
  /// **'Выше'**
  String get moveUp;

  /// No description provided for @moveDown.
  ///
  /// In ru, this message translates to:
  /// **'Ниже'**
  String get moveDown;

  /// No description provided for @moveCar.
  ///
  /// In ru, this message translates to:
  /// **'Переместить в рейс'**
  String get moveCar;

  /// No description provided for @manualMode.
  ///
  /// In ru, this message translates to:
  /// **'Ручное распределение'**
  String get manualMode;

  /// No description provided for @resetDistribution.
  ///
  /// In ru, this message translates to:
  /// **'Вернуть авто-распределение'**
  String get resetDistribution;

  /// No description provided for @unassignedCars.
  ///
  /// In ru, this message translates to:
  /// **'Не распределено авто: {n}'**
  String unassignedCars(String n);

  /// No description provided for @markNoShow.
  ///
  /// In ru, this message translates to:
  /// **'Неявка'**
  String get markNoShow;

  /// No description provided for @manualStatus.
  ///
  /// In ru, this message translates to:
  /// **'Сменить статус вручную'**
  String get manualStatus;

  /// No description provided for @closeTrip.
  ///
  /// In ru, this message translates to:
  /// **'Закрыть рейс'**
  String get closeTrip;

  /// No description provided for @resolution.
  ///
  /// In ru, this message translates to:
  /// **'Решение по спору'**
  String get resolution;

  /// No description provided for @tripRate.
  ///
  /// In ru, this message translates to:
  /// **'Ставка рейса'**
  String get tripRate;

  /// No description provided for @markRefunded.
  ///
  /// In ru, this message translates to:
  /// **'Отметить возврат'**
  String get markRefunded;

  /// No description provided for @markPaid.
  ///
  /// In ru, this message translates to:
  /// **'Отметить выплату'**
  String get markPaid;

  /// No description provided for @exportPdf.
  ///
  /// In ru, this message translates to:
  /// **'PDF-отчёт'**
  String get exportPdf;

  /// No description provided for @exportExcel.
  ///
  /// In ru, this message translates to:
  /// **'Выгрузить в Excel'**
  String get exportExcel;

  /// No description provided for @documentTypes.
  ///
  /// In ru, this message translates to:
  /// **'Типы документов'**
  String get documentTypes;

  /// No description provided for @locations.
  ///
  /// In ru, this message translates to:
  /// **'Пункты'**
  String get locations;

  /// No description provided for @staffUsers.
  ///
  /// In ru, this message translates to:
  /// **'Сотрудники'**
  String get staffUsers;

  /// No description provided for @inviteStaff.
  ///
  /// In ru, this message translates to:
  /// **'Пригласить сотрудника'**
  String get inviteStaff;

  /// No description provided for @settingDeposit.
  ///
  /// In ru, this message translates to:
  /// **'Залог по умолчанию, ₸'**
  String get settingDeposit;

  /// No description provided for @settingFreeCancel.
  ///
  /// In ru, this message translates to:
  /// **'Бесплатная отмена, часов до погрузки'**
  String get settingFreeCancel;

  /// No description provided for @settingHold.
  ///
  /// In ru, this message translates to:
  /// **'Бронь места, минут'**
  String get settingHold;

  /// No description provided for @settingReserve.
  ///
  /// In ru, this message translates to:
  /// **'Ответ резервиста, часов'**
  String get settingReserve;

  /// No description provided for @settingPayment.
  ///
  /// In ru, this message translates to:
  /// **'Реквизиты для оплаты залога'**
  String get settingPayment;

  /// No description provided for @settingRetention.
  ///
  /// In ru, this message translates to:
  /// **'Хранение видео, месяцев'**
  String get settingRetention;

  /// No description provided for @settingDispatcherPhone.
  ///
  /// In ru, this message translates to:
  /// **'Телефон диспетчера для водителей'**
  String get settingDispatcherPhone;

  /// No description provided for @nameRu.
  ///
  /// In ru, this message translates to:
  /// **'Название (RU)'**
  String get nameRu;

  /// No description provided for @nameKk.
  ///
  /// In ru, this message translates to:
  /// **'Название (KZ)'**
  String get nameKk;

  /// No description provided for @nameEn.
  ///
  /// In ru, this message translates to:
  /// **'Название (EN)'**
  String get nameEn;

  /// No description provided for @nameFa.
  ///
  /// In ru, this message translates to:
  /// **'Название (FA)'**
  String get nameFa;

  /// No description provided for @countryCode.
  ///
  /// In ru, this message translates to:
  /// **'Страна (код ISO)'**
  String get countryCode;

  /// No description provided for @latitude.
  ///
  /// In ru, this message translates to:
  /// **'Широта'**
  String get latitude;

  /// No description provided for @longitude.
  ///
  /// In ru, this message translates to:
  /// **'Долгота'**
  String get longitude;

  /// No description provided for @hasExpiry.
  ///
  /// In ru, this message translates to:
  /// **'Есть срок действия'**
  String get hasExpiry;

  /// No description provided for @requiredDoc.
  ///
  /// In ru, this message translates to:
  /// **'Обязательный'**
  String get requiredDoc;

  /// No description provided for @appliesTo.
  ///
  /// In ru, this message translates to:
  /// **'Относится к'**
  String get appliesTo;

  /// No description provided for @pages.
  ///
  /// In ru, this message translates to:
  /// **'Фото / страниц'**
  String get pages;

  /// No description provided for @reportTrip.
  ///
  /// In ru, this message translates to:
  /// **'Отчёт по рейсу'**
  String get reportTrip;

  /// No description provided for @reportOrder.
  ///
  /// In ru, this message translates to:
  /// **'Отчёт по заказу'**
  String get reportOrder;

  /// No description provided for @generatedAt.
  ///
  /// In ru, this message translates to:
  /// **'Сформирован {date}'**
  String generatedAt(String date);

  /// No description provided for @route.
  ///
  /// In ru, this message translates to:
  /// **'Маршрут'**
  String get route;

  /// No description provided for @all.
  ///
  /// In ru, this message translates to:
  /// **'Все'**
  String get all;

  /// No description provided for @action.
  ///
  /// In ru, this message translates to:
  /// **'Действие'**
  String get action;

  /// No description provided for @user.
  ///
  /// In ru, this message translates to:
  /// **'Пользователь'**
  String get user;

  /// No description provided for @when.
  ///
  /// In ru, this message translates to:
  /// **'Когда'**
  String get when;

  /// No description provided for @closedByDispatcher.
  ///
  /// In ru, this message translates to:
  /// **'Закрыт диспетчером'**
  String get closedByDispatcher;

  /// No description provided for @track.
  ///
  /// In ru, this message translates to:
  /// **'Трек'**
  String get track;

  /// No description provided for @countPoints.
  ///
  /// In ru, this message translates to:
  /// **'Точек: {n}'**
  String countPoints(String n);

  /// No description provided for @queueEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Пока никто не записался'**
  String get queueEmpty;

  /// No description provided for @driverDocs.
  ///
  /// In ru, this message translates to:
  /// **'Документы водителя'**
  String get driverDocs;

  /// No description provided for @sum.
  ///
  /// In ru, this message translates to:
  /// **'Сумма'**
  String get sum;

  /// No description provided for @noTrip.
  ///
  /// In ru, this message translates to:
  /// **'Рейс ещё не сформирован'**
  String get noTrip;

  /// No description provided for @pickFile.
  ///
  /// In ru, this message translates to:
  /// **'Выбрать файл'**
  String get pickFile;

  /// No description provided for @staleBadge.
  ///
  /// In ru, this message translates to:
  /// **'Нет данных'**
  String get staleBadge;

  /// No description provided for @battery.
  ///
  /// In ru, this message translates to:
  /// **'Батарея'**
  String get battery;

  /// No description provided for @selectRole.
  ///
  /// In ru, this message translates to:
  /// **'Роль'**
  String get selectRole;

  /// No description provided for @errNotAllowed.
  ///
  /// In ru, this message translates to:
  /// **'Недостаточно прав'**
  String get errNotAllowed;

  /// No description provided for @errNotEligible.
  ///
  /// In ru, this message translates to:
  /// **'Сначала пройдите проверку документов'**
  String get errNotEligible;

  /// No description provided for @errNoCapacity.
  ///
  /// In ru, this message translates to:
  /// **'Мест больше нет — можно встать в резерв'**
  String get errNoCapacity;

  /// No description provided for @errAlreadyEngaged.
  ///
  /// In ru, this message translates to:
  /// **'У вас уже есть активная запись или рейс'**
  String get errAlreadyEngaged;

  /// No description provided for @errOrderNotOpen.
  ///
  /// In ru, this message translates to:
  /// **'Запись на этот заказ закрыта'**
  String get errOrderNotOpen;

  /// No description provided for @errLoadingPassed.
  ///
  /// In ru, this message translates to:
  /// **'Время погрузки уже прошло'**
  String get errLoadingPassed;

  /// No description provided for @errHasCapacity.
  ///
  /// In ru, this message translates to:
  /// **'Есть свободные места — запишитесь напрямую'**
  String get errHasCapacity;

  /// No description provided for @errBookingExpired.
  ///
  /// In ru, this message translates to:
  /// **'Время брони истекло'**
  String get errBookingExpired;

  /// No description provided for @errInvalidPath.
  ///
  /// In ru, this message translates to:
  /// **'Ошибка загрузки файла'**
  String get errInvalidPath;

  /// No description provided for @errInvalidState.
  ///
  /// In ru, this message translates to:
  /// **'Действие недоступно в текущем статусе'**
  String get errInvalidState;

  /// No description provided for @errInvalidTransition.
  ///
  /// In ru, this message translates to:
  /// **'Нельзя пропускать шаги'**
  String get errInvalidTransition;

  /// No description provided for @errVideoRequired.
  ///
  /// In ru, this message translates to:
  /// **'Сначала снимите видео'**
  String get errVideoRequired;

  /// No description provided for @errVideoTooLong.
  ///
  /// In ru, this message translates to:
  /// **'Видео длиннее 15 секунд'**
  String get errVideoTooLong;

  /// No description provided for @errFileNotUploaded.
  ///
  /// In ru, this message translates to:
  /// **'Файл ещё не загрузился, попробуйте снова'**
  String get errFileNotUploaded;

  /// No description provided for @errFileTooSmall.
  ///
  /// In ru, this message translates to:
  /// **'Файл пустой или повреждён, снимите заново'**
  String get errFileTooSmall;

  /// No description provided for @errInvalidFileType.
  ///
  /// In ru, this message translates to:
  /// **'Неверный тип файла: нужно видео или фото'**
  String get errInvalidFileType;

  /// No description provided for @errNoCars.
  ///
  /// In ru, this message translates to:
  /// **'В рейсе нет авто'**
  String get errNoCars;

  /// No description provided for @errTripInProgress.
  ///
  /// In ru, this message translates to:
  /// **'Рейс уже начат — обратитесь к диспетчеру'**
  String get errTripInProgress;

  /// No description provided for @errTripCancelled.
  ///
  /// In ru, this message translates to:
  /// **'Рейс отменён'**
  String get errTripCancelled;

  /// No description provided for @errCommentRequired.
  ///
  /// In ru, this message translates to:
  /// **'Нужен комментарий'**
  String get errCommentRequired;

  /// No description provided for @errReasonRequired.
  ///
  /// In ru, this message translates to:
  /// **'Укажите причину'**
  String get errReasonRequired;

  /// No description provided for @errPhoneTaken.
  ///
  /// In ru, this message translates to:
  /// **'Этот номер уже зарегистрирован'**
  String get errPhoneTaken;

  /// No description provided for @errPasswordNotChanged.
  ///
  /// In ru, this message translates to:
  /// **'Новый пароль должен отличаться от временного'**
  String get errPasswordNotChanged;

  /// No description provided for @errAccountNotSaved.
  ///
  /// In ru, this message translates to:
  /// **'Аккаунт не сохранён, попробуйте ещё раз'**
  String get errAccountNotSaved;

  /// No description provided for @errInvalidPhone.
  ///
  /// In ru, this message translates to:
  /// **'Неверный номер телефона'**
  String get errInvalidPhone;

  /// No description provided for @errCapacityExceeded.
  ///
  /// In ru, this message translates to:
  /// **'В автовозе нет свободного места'**
  String get errCapacityExceeded;

  /// No description provided for @errCarLocked.
  ///
  /// In ru, this message translates to:
  /// **'Авто уже погружено — менять нельзя'**
  String get errCarLocked;

  /// No description provided for @errInvalidTrip.
  ///
  /// In ru, this message translates to:
  /// **'Неверный рейс'**
  String get errInvalidTrip;

  /// No description provided for @errHasBookings.
  ///
  /// In ru, this message translates to:
  /// **'В заказе есть активные записи'**
  String get errHasBookings;

  /// No description provided for @errOrderClosed.
  ///
  /// In ru, this message translates to:
  /// **'Заказ закрыт'**
  String get errOrderClosed;

  /// No description provided for @errOrderLockedFields.
  ///
  /// In ru, this message translates to:
  /// **'Эти поля меняются только через «Перенести дату» / отмену'**
  String get errOrderLockedFields;

  /// No description provided for @errTermsRequired.
  ///
  /// In ru, this message translates to:
  /// **'Нужно принять оферту'**
  String get errTermsRequired;

  /// No description provided for @errDocExpired.
  ///
  /// In ru, this message translates to:
  /// **'Срок документа уже истёк'**
  String get errDocExpired;

  /// No description provided for @errValidation.
  ///
  /// In ru, this message translates to:
  /// **'Проверьте заполнение полей'**
  String get errValidation;

  /// No description provided for @errNotFound.
  ///
  /// In ru, this message translates to:
  /// **'Не найдено'**
  String get errNotFound;

  /// No description provided for @errNetwork.
  ///
  /// In ru, this message translates to:
  /// **'Нет связи. Попробуйте позже — данные рейса отправятся сами'**
  String get errNetwork;

  /// No description provided for @errTrackingInactive.
  ///
  /// In ru, this message translates to:
  /// **'Трекинг для рейса не активен'**
  String get errTrackingInactive;

  /// No description provided for @errInvalidList.
  ///
  /// In ru, this message translates to:
  /// **'Список изменился, обновите страницу'**
  String get errInvalidList;

  /// No description provided for @errUseRpc.
  ///
  /// In ru, this message translates to:
  /// **'Действие выполняется отдельной кнопкой'**
  String get errUseRpc;

  /// No description provided for @history.
  ///
  /// In ru, this message translates to:
  /// **'История'**
  String get history;

  /// No description provided for @bkCancelledByDriverStaff.
  ///
  /// In ru, this message translates to:
  /// **'Отменено водителем'**
  String get bkCancelledByDriverStaff;

  /// No description provided for @holdUntil.
  ///
  /// In ru, this message translates to:
  /// **'Бронь до {time}'**
  String holdUntil(String time);

  /// No description provided for @offerUntil.
  ///
  /// In ru, this message translates to:
  /// **'Предложение действует до {time}'**
  String offerUntil(String time);

  /// No description provided for @tabStaffLogin.
  ///
  /// In ru, this message translates to:
  /// **'Клиент / сотрудник'**
  String get tabStaffLogin;

  /// No description provided for @emailLabel.
  ///
  /// In ru, this message translates to:
  /// **'Email'**
  String get emailLabel;

  /// No description provided for @passwordLabel.
  ///
  /// In ru, this message translates to:
  /// **'Пароль'**
  String get passwordLabel;

  /// No description provided for @passwordRepeat.
  ///
  /// In ru, this message translates to:
  /// **'Повторите пароль'**
  String get passwordRepeat;

  /// No description provided for @firstLoginOrForgot.
  ///
  /// In ru, this message translates to:
  /// **'Первый вход или забыли пароль'**
  String get firstLoginOrForgot;

  /// No description provided for @sendCodeEmail.
  ///
  /// In ru, this message translates to:
  /// **'Отправить код на почту'**
  String get sendCodeEmail;

  /// No description provided for @codeSentEmail.
  ///
  /// In ru, this message translates to:
  /// **'Код отправлен на {email}. Если письма нет, проверьте папку «Спам».'**
  String codeSentEmail(String email);

  /// No description provided for @codeFromEmail.
  ///
  /// In ru, this message translates to:
  /// **'Код из письма'**
  String get codeFromEmail;

  /// No description provided for @newPassword.
  ///
  /// In ru, this message translates to:
  /// **'Новый пароль (минимум 8 символов)'**
  String get newPassword;

  /// No description provided for @setPasswordAndLogin.
  ///
  /// In ru, this message translates to:
  /// **'Сохранить пароль и войти'**
  String get setPasswordAndLogin;

  /// No description provided for @passwordsMismatch.
  ///
  /// In ru, this message translates to:
  /// **'Пароли не совпадают'**
  String get passwordsMismatch;

  /// No description provided for @passwordTooShort.
  ///
  /// In ru, this message translates to:
  /// **'Минимум 8 символов'**
  String get passwordTooShort;

  /// No description provided for @invalidCredentials.
  ///
  /// In ru, this message translates to:
  /// **'Неверный email или пароль'**
  String get invalidCredentials;

  /// No description provided for @inviteSent.
  ///
  /// In ru, this message translates to:
  /// **'Код для входа отправлен на {email}'**
  String inviteSent(String email);

  /// No description provided for @staffLoginHint.
  ///
  /// In ru, this message translates to:
  /// **'Аккаунт создаёт диспетчер. Код для первого входа придёт на вашу почту.'**
  String get staffLoginHint;

  /// No description provided for @sendLoginCode.
  ///
  /// In ru, this message translates to:
  /// **'Отправить код входа'**
  String get sendLoginCode;

  /// No description provided for @contactPhoneOptional.
  ///
  /// In ru, this message translates to:
  /// **'Телефон для связи (необязательно)'**
  String get contactPhoneOptional;

  /// No description provided for @errInvalidEmail.
  ///
  /// In ru, this message translates to:
  /// **'Неверный email'**
  String get errInvalidEmail;

  /// No description provided for @errEmailTaken.
  ///
  /// In ru, this message translates to:
  /// **'Этот email уже используется'**
  String get errEmailTaken;

  /// No description provided for @dashEmptyTrips.
  ///
  /// In ru, this message translates to:
  /// **'Автовозы без авто'**
  String get dashEmptyTrips;

  /// No description provided for @noCarsWarning.
  ///
  /// In ru, this message translates to:
  /// **'Нет авто — снимите водителя с возвратом залога'**
  String get noCarsWarning;

  /// No description provided for @freePlacesLabel.
  ///
  /// In ru, this message translates to:
  /// **'Свободно мест'**
  String get freePlacesLabel;

  /// No description provided for @queueNoLabel.
  ///
  /// In ru, this message translates to:
  /// **'Номер в очереди'**
  String get queueNoLabel;

  /// No description provided for @unassignedLabel.
  ///
  /// In ru, this message translates to:
  /// **'Не распределено'**
  String get unassignedLabel;

  /// No description provided for @verificationStatus.
  ///
  /// In ru, this message translates to:
  /// **'Проверка документов'**
  String get verificationStatus;

  /// No description provided for @cargo.
  ///
  /// In ru, this message translates to:
  /// **'Груз'**
  String get cargo;

  /// No description provided for @cargoKind.
  ///
  /// In ru, this message translates to:
  /// **'Вид груза'**
  String get cargoKind;

  /// No description provided for @cargoKindCars.
  ///
  /// In ru, this message translates to:
  /// **'Авто'**
  String get cargoKindCars;

  /// No description provided for @cargoKindGeneral.
  ///
  /// In ru, this message translates to:
  /// **'Другой груз'**
  String get cargoKindGeneral;

  /// No description provided for @cargoName.
  ///
  /// In ru, this message translates to:
  /// **'Наименование груза'**
  String get cargoName;

  /// No description provided for @quantity.
  ///
  /// In ru, this message translates to:
  /// **'Количество'**
  String get quantity;

  /// No description provided for @unit.
  ///
  /// In ru, this message translates to:
  /// **'Единица учёта'**
  String get unit;

  /// No description provided for @unitCar.
  ///
  /// In ru, this message translates to:
  /// **'авто'**
  String get unitCar;

  /// No description provided for @unitT.
  ///
  /// In ru, this message translates to:
  /// **'т'**
  String get unitT;

  /// No description provided for @unitM3.
  ///
  /// In ru, this message translates to:
  /// **'м³'**
  String get unitM3;

  /// No description provided for @unitPallet.
  ///
  /// In ru, this message translates to:
  /// **'палл.'**
  String get unitPallet;

  /// No description provided for @unitTruck.
  ///
  /// In ru, this message translates to:
  /// **'маш.'**
  String get unitTruck;

  /// No description provided for @unitTLong.
  ///
  /// In ru, this message translates to:
  /// **'Тонны'**
  String get unitTLong;

  /// No description provided for @unitM3Long.
  ///
  /// In ru, this message translates to:
  /// **'Кубометры'**
  String get unitM3Long;

  /// No description provided for @unitPalletLong.
  ///
  /// In ru, this message translates to:
  /// **'Паллеты'**
  String get unitPalletLong;

  /// No description provided for @unitTruckLong.
  ///
  /// In ru, this message translates to:
  /// **'Машины целиком'**
  String get unitTruckLong;

  /// No description provided for @cargoWeight.
  ///
  /// In ru, this message translates to:
  /// **'Вес груза, т'**
  String get cargoWeight;

  /// No description provided for @cargoVolume.
  ///
  /// In ru, this message translates to:
  /// **'Объём груза, м³'**
  String get cargoVolume;

  /// No description provided for @dangerous.
  ///
  /// In ru, this message translates to:
  /// **'Опасный груз (ДОПОГ)'**
  String get dangerous;

  /// No description provided for @temperature.
  ///
  /// In ru, this message translates to:
  /// **'Температура'**
  String get temperature;

  /// No description provided for @tempMin.
  ///
  /// In ru, this message translates to:
  /// **'Температура от, °C'**
  String get tempMin;

  /// No description provided for @tempMax.
  ///
  /// In ru, this message translates to:
  /// **'Температура до, °C'**
  String get tempMax;

  /// No description provided for @tempRange.
  ///
  /// In ru, this message translates to:
  /// **'{from}…{to} °C'**
  String tempRange(String from, String to);

  /// No description provided for @bodyType.
  ///
  /// In ru, this message translates to:
  /// **'Тип кузова'**
  String get bodyType;

  /// No description provided for @bodyTypes.
  ///
  /// In ru, this message translates to:
  /// **'Типы кузова'**
  String get bodyTypes;

  /// No description provided for @allowedBodies.
  ///
  /// In ru, this message translates to:
  /// **'Допустимые кузова'**
  String get allowedBodies;

  /// No description provided for @anyBody.
  ///
  /// In ru, this message translates to:
  /// **'Любой подходящий кузов'**
  String get anyBody;

  /// No description provided for @ratePerUnit.
  ///
  /// In ru, this message translates to:
  /// **'Ставка за единицу'**
  String get ratePerUnit;

  /// No description provided for @planByTruck.
  ///
  /// In ru, this message translates to:
  /// **'План по машинам'**
  String get planByTruck;

  /// No description provided for @plan.
  ///
  /// In ru, this message translates to:
  /// **'План'**
  String get plan;

  /// No description provided for @fact.
  ///
  /// In ru, this message translates to:
  /// **'Факт'**
  String get fact;

  /// No description provided for @editPlan.
  ///
  /// In ru, this message translates to:
  /// **'Изменить план'**
  String get editPlan;

  /// No description provided for @planLeft.
  ///
  /// In ru, this message translates to:
  /// **'Без машины: {n}'**
  String planLeft(String n);

  /// No description provided for @sealNo.
  ///
  /// In ru, this message translates to:
  /// **'Пломба №'**
  String get sealNo;

  /// No description provided for @loadedQty.
  ///
  /// In ru, this message translates to:
  /// **'Фактически погружено'**
  String get loadedQty;

  /// No description provided for @loadedQtyHint.
  ///
  /// In ru, this message translates to:
  /// **'Необязательно: если отличается от плана'**
  String get loadedQtyHint;

  /// No description provided for @waybillPhotos.
  ///
  /// In ru, this message translates to:
  /// **'Фото накладной / CMR'**
  String get waybillPhotos;

  /// No description provided for @waybillHint.
  ///
  /// In ru, this message translates to:
  /// **'Сфотографируйте накладную или CMR: от 1 до {max} фото'**
  String waybillHint(String max);

  /// No description provided for @loadingWaybill.
  ///
  /// In ru, this message translates to:
  /// **'Накладная при погрузке'**
  String get loadingWaybill;

  /// No description provided for @unloadingWaybill.
  ///
  /// In ru, this message translates to:
  /// **'Накладная при выгрузке'**
  String get unloadingWaybill;

  /// No description provided for @photosDone.
  ///
  /// In ru, this message translates to:
  /// **'Готово'**
  String get photosDone;

  /// No description provided for @truckTakes.
  ///
  /// In ru, this message translates to:
  /// **'Ваша машина возьмёт до {qty}'**
  String truckTakes(String qty);

  /// No description provided for @progressTrucks.
  ///
  /// In ru, this message translates to:
  /// **'В пути {n} из {total} машин'**
  String progressTrucks(String n, String total);

  /// No description provided for @progressQty.
  ///
  /// In ru, this message translates to:
  /// **'{n} из {total}'**
  String progressQty(String n, String total);

  /// No description provided for @pricesEnabled.
  ///
  /// In ru, this message translates to:
  /// **'Суммы в системе'**
  String get pricesEnabled;

  /// No description provided for @pricesEnabledHint.
  ///
  /// In ru, this message translates to:
  /// **'Если выключить, ставки и выплаты не вводятся и никому не показываются, выплата отмечается как «Рассчитан». Залог работает как прежде.'**
  String get pricesEnabledHint;

  /// No description provided for @settingWaybillMax.
  ///
  /// In ru, this message translates to:
  /// **'Фото накладной: максимум'**
  String get settingWaybillMax;

  /// No description provided for @markSettled.
  ///
  /// In ru, this message translates to:
  /// **'Отметить «Рассчитан»'**
  String get markSettled;

  /// No description provided for @payoutSettled.
  ///
  /// In ru, this message translates to:
  /// **'Рассчитан'**
  String get payoutSettled;

  /// No description provided for @payloadT.
  ///
  /// In ru, this message translates to:
  /// **'Грузоподъёмность, т'**
  String get payloadT;

  /// No description provided for @volumeM3.
  ///
  /// In ru, this message translates to:
  /// **'Объём кузова, м³'**
  String get volumeM3;

  /// No description provided for @palletsCount.
  ///
  /// In ru, this message translates to:
  /// **'Паллетомест'**
  String get palletsCount;

  /// No description provided for @containerFt.
  ///
  /// In ru, this message translates to:
  /// **'Контейнер, футов'**
  String get containerFt;

  /// No description provided for @bodyFirstHint.
  ///
  /// In ru, this message translates to:
  /// **'Сначала выберите тип кузова: от него зависят поля и список документов'**
  String get bodyFirstHint;

  /// No description provided for @forDangerous.
  ///
  /// In ru, this message translates to:
  /// **'Для опасных грузов (ДОПОГ)'**
  String get forDangerous;

  /// No description provided for @forBodies.
  ///
  /// In ru, this message translates to:
  /// **'Для кузовов (пусто — для всех)'**
  String get forBodies;

  /// No description provided for @temperatureBody.
  ///
  /// In ru, this message translates to:
  /// **'С температурным режимом'**
  String get temperatureBody;

  /// No description provided for @capacitiesToFill.
  ///
  /// In ru, this message translates to:
  /// **'Какие вместимости заполняет водитель'**
  String get capacitiesToFill;

  /// No description provided for @optionalDoc.
  ///
  /// In ru, this message translates to:
  /// **'Необязательный'**
  String get optionalDoc;

  /// No description provided for @code.
  ///
  /// In ru, this message translates to:
  /// **'Код'**
  String get code;

  /// No description provided for @errBodyNotAllowed.
  ///
  /// In ru, this message translates to:
  /// **'Ваша машина не подходит для этого заказа'**
  String get errBodyNotAllowed;

  /// No description provided for @errAdrRequired.
  ///
  /// In ru, this message translates to:
  /// **'Нужно свидетельство ДОПОГ (ADR) — загрузите его в документах'**
  String get errAdrRequired;

  /// No description provided for @errWaybillRequired.
  ///
  /// In ru, this message translates to:
  /// **'Сначала сфотографируйте накладную (CMR)'**
  String get errWaybillRequired;

  /// No description provided for @errPricesDisabled.
  ///
  /// In ru, this message translates to:
  /// **'Суммы в системе выключены'**
  String get errPricesDisabled;

  /// No description provided for @errTooManyPhotos.
  ///
  /// In ru, this message translates to:
  /// **'Слишком много фото'**
  String get errTooManyPhotos;

  /// No description provided for @errNoCargo.
  ///
  /// In ru, this message translates to:
  /// **'В рейсе нет груза'**
  String get errNoCargo;

  /// No description provided for @errNotCarsOrder.
  ///
  /// In ru, this message translates to:
  /// **'В этом заказе нет списка авто'**
  String get errNotCarsOrder;

  /// No description provided for @errNotGeneralOrder.
  ///
  /// In ru, this message translates to:
  /// **'План задаётся только для заказов «Другой груз»'**
  String get errNotGeneralOrder;

  /// No description provided for @capacityGeneric.
  ///
  /// In ru, this message translates to:
  /// **'Вместимость'**
  String get capacityGeneric;

  /// No description provided for @freeQty.
  ///
  /// In ru, this message translates to:
  /// **'Свободно: {n}'**
  String freeQty(String n);

  /// No description provided for @freeQtyLabel.
  ///
  /// In ru, this message translates to:
  /// **'Свободно'**
  String get freeQtyLabel;

  /// No description provided for @ratePerUnitOf.
  ///
  /// In ru, this message translates to:
  /// **'Ставка за {unit}'**
  String ratePerUnitOf(String unit);

  /// No description provided for @cameraUnavailable.
  ///
  /// In ru, this message translates to:
  /// **'Камера недоступна на этом устройстве'**
  String get cameraUnavailable;

  /// No description provided for @cameraDenied.
  ///
  /// In ru, this message translates to:
  /// **'Нет доступа к камере. Разрешите его в настройках телефона'**
  String get cameraDenied;

  /// No description provided for @debugTestFile.
  ///
  /// In ru, this message translates to:
  /// **'Тестовый файл (только отладка)'**
  String get debugTestFile;

  /// No description provided for @loadedTitle.
  ///
  /// In ru, this message translates to:
  /// **'Погружен'**
  String get loadedTitle;

  /// No description provided for @optionalField.
  ///
  /// In ru, this message translates to:
  /// **'Необязательно'**
  String get optionalField;

  /// No description provided for @pageNotFound.
  ///
  /// In ru, this message translates to:
  /// **'Такой страницы нет'**
  String get pageNotFound;

  /// No description provided for @goHome.
  ///
  /// In ru, this message translates to:
  /// **'На главную'**
  String get goHome;

  /// No description provided for @deleteAccount.
  ///
  /// In ru, this message translates to:
  /// **'Удалить аккаунт'**
  String get deleteAccount;

  /// No description provided for @deleteAccountConfirm.
  ///
  /// In ru, this message translates to:
  /// **'Вход будет заблокирован сразу. Когда диспетчер закроет рейсы и расчёты, ваши личные данные и документы будут удалены, а финансовые записи останутся без имени. Отменить заявку нельзя.'**
  String get deleteAccountConfirm;

  /// No description provided for @deleteAccountDone.
  ///
  /// In ru, this message translates to:
  /// **'Заявка принята, вход заблокирован'**
  String get deleteAccountDone;

  /// No description provided for @deletionRequests.
  ///
  /// In ru, this message translates to:
  /// **'Удаление аккаунтов'**
  String get deletionRequests;

  /// No description provided for @anonymize.
  ///
  /// In ru, this message translates to:
  /// **'Обезличить'**
  String get anonymize;

  /// No description provided for @anonymizeConfirm.
  ///
  /// In ru, this message translates to:
  /// **'Личные данные и файлы документов будут удалены без возможности восстановления. Продолжить?'**
  String get anonymizeConfirm;

  /// No description provided for @anonymized.
  ///
  /// In ru, this message translates to:
  /// **'Обезличен'**
  String get anonymized;

  /// No description provided for @deletionReady.
  ///
  /// In ru, this message translates to:
  /// **'Можно обезличить'**
  String get deletionReady;

  /// No description provided for @blockerActiveBooking.
  ///
  /// In ru, this message translates to:
  /// **'Активная запись'**
  String get blockerActiveBooking;

  /// No description provided for @blockerActiveTrip.
  ///
  /// In ru, this message translates to:
  /// **'Незавершённый рейс'**
  String get blockerActiveTrip;

  /// No description provided for @blockerDepositOpen.
  ///
  /// In ru, this message translates to:
  /// **'Залог не закрыт'**
  String get blockerDepositOpen;

  /// No description provided for @blockerPayoutOpen.
  ///
  /// In ru, this message translates to:
  /// **'Выплата не проведена'**
  String get blockerPayoutOpen;

  /// No description provided for @deletionRequestedText.
  ///
  /// In ru, this message translates to:
  /// **'Аккаунт удаляется по вашей заявке.'**
  String get deletionRequestedText;

  /// No description provided for @deduction.
  ///
  /// In ru, this message translates to:
  /// **'Удержание'**
  String get deduction;

  /// No description provided for @deductionReason.
  ///
  /// In ru, this message translates to:
  /// **'Причина удержания'**
  String get deductionReason;

  /// No description provided for @deductionMax.
  ///
  /// In ru, this message translates to:
  /// **'Не больше {amount}'**
  String deductionMax(String amount);

  /// No description provided for @errDeductionTooLarge.
  ///
  /// In ru, this message translates to:
  /// **'Удержание больше суммы выплаты'**
  String get errDeductionTooLarge;

  /// No description provided for @errDeductionOnlyDispute.
  ///
  /// In ru, this message translates to:
  /// **'Удержание возможно только при закрытии спора'**
  String get errDeductionOnlyDispute;

  /// No description provided for @errDeletionBlocked.
  ///
  /// In ru, this message translates to:
  /// **'Сначала закройте рейсы и расчёты'**
  String get errDeletionBlocked;

  /// No description provided for @errNoDeletionRequest.
  ///
  /// In ru, this message translates to:
  /// **'Нет заявки на удаление'**
  String get errNoDeletionRequest;

  /// No description provided for @errOtherTripActive.
  ///
  /// In ru, this message translates to:
  /// **'Сначала выгрузите текущий рейс'**
  String get errOtherTripActive;

  /// No description provided for @acceptOrder.
  ///
  /// In ru, this message translates to:
  /// **'Принять заказ'**
  String get acceptOrder;

  /// No description provided for @acceptOrderTitle.
  ///
  /// In ru, this message translates to:
  /// **'Принять заказ?'**
  String get acceptOrderTitle;

  /// No description provided for @acceptOrderText.
  ///
  /// In ru, this message translates to:
  /// **'Заказ закрепится за вами. В течение {minutes} мин переведите залог {amount} и загрузите чек, иначе заказ уйдёт другим. Если откажетесь после загрузки чека, залог сгорит.'**
  String acceptOrderText(String amount, String minutes);

  /// No description provided for @orderTaken.
  ///
  /// In ru, this message translates to:
  /// **'Заказ уже взял другой водитель'**
  String get orderTaken;

  /// No description provided for @cancelForfeit.
  ///
  /// In ru, this message translates to:
  /// **'Залог сгорит: после загрузки чека отказ без возврата. Заказчику придёт уведомление, заказ отдадут другому водителю.'**
  String get cancelForfeit;

  /// No description provided for @cancelBeforeDeposit.
  ///
  /// In ru, this message translates to:
  /// **'Залог ещё не внесён, отказ бесплатный. Заказ снова увидят другие водители.'**
  String get cancelBeforeDeposit;

  /// No description provided for @refuseOrder.
  ///
  /// In ru, this message translates to:
  /// **'Отказаться от заказа'**
  String get refuseOrder;

  /// No description provided for @managerTitle.
  ///
  /// In ru, this message translates to:
  /// **'Ваш менеджер'**
  String get managerTitle;

  /// No description provided for @managerHint.
  ///
  /// In ru, this message translates to:
  /// **'Позвоните менеджеру: он скажет, куда и когда подъехать.'**
  String get managerHint;

  /// No description provided for @managerAfterDeposit.
  ///
  /// In ru, this message translates to:
  /// **'Номер менеджера появится после подтверждения залога.'**
  String get managerAfterDeposit;

  /// No description provided for @callManager.
  ///
  /// In ru, this message translates to:
  /// **'Позвонить менеджеру'**
  String get callManager;

  /// No description provided for @manager.
  ///
  /// In ru, this message translates to:
  /// **'Менеджер'**
  String get manager;

  /// No description provided for @managerNone.
  ///
  /// In ru, this message translates to:
  /// **'Не назначен'**
  String get managerNone;

  /// No description provided for @orderMode.
  ///
  /// In ru, this message translates to:
  /// **'Сценарий заказа'**
  String get orderMode;

  /// No description provided for @orderModeFirstCome.
  ///
  /// In ru, this message translates to:
  /// **'Кто первый принял, тот и везёт'**
  String get orderModeFirstCome;

  /// No description provided for @orderModeQueue.
  ///
  /// In ru, this message translates to:
  /// **'Очередь по чекам и резерв'**
  String get orderModeQueue;

  /// No description provided for @loadingTimeLock.
  ///
  /// In ru, this message translates to:
  /// **'Не брать заказ после времени погрузки'**
  String get loadingTimeLock;

  /// No description provided for @staffPhone.
  ///
  /// In ru, this message translates to:
  /// **'Телефон для водителей'**
  String get staffPhone;

  /// No description provided for @errManagerNotStaff.
  ///
  /// In ru, this message translates to:
  /// **'Менеджером может быть только диспетчер или админ'**
  String get errManagerNotStaff;

  /// No description provided for @errReserveDisabled.
  ///
  /// In ru, this message translates to:
  /// **'Резерв выключен: заказ берёт тот, кто первым примет'**
  String get errReserveDisabled;

  /// No description provided for @cancelRefundGranted.
  ///
  /// In ru, this message translates to:
  /// **'Залог вернётся: диспетчер разрешил отказ без потерь.'**
  String get cancelRefundGranted;

  /// No description provided for @stgSearching.
  ///
  /// In ru, this message translates to:
  /// **'Ищем машины'**
  String get stgSearching;

  /// No description provided for @stgFound.
  ///
  /// In ru, this message translates to:
  /// **'Машины найдены'**
  String get stgFound;

  /// No description provided for @stgToLoading.
  ///
  /// In ru, this message translates to:
  /// **'Едет на погрузку'**
  String get stgToLoading;

  /// No description provided for @stgInTransit.
  ///
  /// In ru, this message translates to:
  /// **'В пути'**
  String get stgInTransit;

  /// No description provided for @stgAtBorder.
  ///
  /// In ru, this message translates to:
  /// **'На границе'**
  String get stgAtBorder;

  /// No description provided for @stgUnloading.
  ///
  /// In ru, this message translates to:
  /// **'На выгрузке'**
  String get stgUnloading;

  /// No description provided for @stgDelivered.
  ///
  /// In ru, this message translates to:
  /// **'Доставлено'**
  String get stgDelivered;

  /// No description provided for @stgCancelled.
  ///
  /// In ru, this message translates to:
  /// **'Отменён'**
  String get stgCancelled;

  /// No description provided for @ctyKZ.
  ///
  /// In ru, this message translates to:
  /// **'Казахстан'**
  String get ctyKZ;

  /// No description provided for @ctyUZ.
  ///
  /// In ru, this message translates to:
  /// **'Узбекистан'**
  String get ctyUZ;

  /// No description provided for @ctyKG.
  ///
  /// In ru, this message translates to:
  /// **'Кыргызстан'**
  String get ctyKG;

  /// No description provided for @ctyTM.
  ///
  /// In ru, this message translates to:
  /// **'Туркменистан'**
  String get ctyTM;

  /// No description provided for @ctyIR.
  ///
  /// In ru, this message translates to:
  /// **'Иран'**
  String get ctyIR;

  /// No description provided for @ctyCN.
  ///
  /// In ru, this message translates to:
  /// **'Китай'**
  String get ctyCN;

  /// No description provided for @ctyRU.
  ///
  /// In ru, this message translates to:
  /// **'Россия'**
  String get ctyRU;

  /// No description provided for @ctyTJ.
  ///
  /// In ru, this message translates to:
  /// **'Таджикистан'**
  String get ctyTJ;

  /// No description provided for @ctyAZ.
  ///
  /// In ru, this message translates to:
  /// **'Азербайджан'**
  String get ctyAZ;

  /// No description provided for @ctyGE.
  ///
  /// In ru, this message translates to:
  /// **'Грузия'**
  String get ctyGE;

  /// No description provided for @ctyTR.
  ///
  /// In ru, this message translates to:
  /// **'Турция'**
  String get ctyTR;

  /// No description provided for @ctyAF.
  ///
  /// In ru, this message translates to:
  /// **'Афганистан'**
  String get ctyAF;

  /// No description provided for @trkWhereNow.
  ///
  /// In ru, this message translates to:
  /// **'{country}, около {city}, {ago}'**
  String trkWhereNow(String ago, String city, String country);

  /// No description provided for @trkLastPointAgo.
  ///
  /// In ru, this message translates to:
  /// **'Последняя точка: {ago}'**
  String trkLastPointAgo(String ago);

  /// No description provided for @trkNoSignalSince.
  ///
  /// In ru, this message translates to:
  /// **'Нет связи с {time}, последняя точка: {city}'**
  String trkNoSignalSince(String city, String time);

  /// No description provided for @trkNoSignalSinceShort.
  ///
  /// In ru, this message translates to:
  /// **'Нет связи с {time}'**
  String trkNoSignalSinceShort(String time);

  /// No description provided for @trkAtCheckpointSince.
  ///
  /// In ru, this message translates to:
  /// **'На КПП {name} с {time}'**
  String trkAtCheckpointSince(String name, String time);

  /// No description provided for @trkCrossedInto.
  ///
  /// In ru, this message translates to:
  /// **'Въехал в {country}'**
  String trkCrossedInto(String country);

  /// No description provided for @trkCheckpoint.
  ///
  /// In ru, this message translates to:
  /// **'КПП {name}'**
  String trkCheckpoint(String name);

  /// No description provided for @trkHoursAtBorder.
  ///
  /// In ru, this message translates to:
  /// **'на границе {hours}'**
  String trkHoursAtBorder(String hours);

  /// No description provided for @trkHoursShort.
  ///
  /// In ru, this message translates to:
  /// **'{n} ч'**
  String trkHoursShort(String n);

  /// No description provided for @trkMinShort.
  ///
  /// In ru, this message translates to:
  /// **'{n} мин'**
  String trkMinShort(String n);

  /// No description provided for @trkLoadingPoint.
  ///
  /// In ru, this message translates to:
  /// **'Погрузка'**
  String get trkLoadingPoint;

  /// No description provided for @trkUnloadingPoint.
  ///
  /// In ru, this message translates to:
  /// **'Выгрузка'**
  String get trkUnloadingPoint;

  /// No description provided for @trkPassedAt.
  ///
  /// In ru, this message translates to:
  /// **'Пройден {time}'**
  String trkPassedAt(String time);

  /// No description provided for @trkWaitingSince.
  ///
  /// In ru, this message translates to:
  /// **'Стоит с {time}'**
  String trkWaitingSince(String time);

  /// No description provided for @trkNext.
  ///
  /// In ru, this message translates to:
  /// **'Следующий'**
  String get trkNext;

  /// No description provided for @trkUsually.
  ///
  /// In ru, this message translates to:
  /// **'обычно {hours}'**
  String trkUsually(String hours);

  /// No description provided for @trkEta.
  ///
  /// In ru, this message translates to:
  /// **'Прибудет примерно {dates}'**
  String trkEta(String dates);

  /// No description provided for @trkNextBorder.
  ///
  /// In ru, this message translates to:
  /// **'Дальше: граница {dir}, {checkpoint}'**
  String trkNextBorder(String checkpoint, String dir);

  /// No description provided for @trkNextUnloading.
  ///
  /// In ru, this message translates to:
  /// **'Дальше: выгрузка, {city}'**
  String trkNextUnloading(String city);

  /// No description provided for @trkRouteNotReady.
  ///
  /// In ru, this message translates to:
  /// **'Маршрут ещё не построен'**
  String get trkRouteNotReady;

  /// No description provided for @trkNoEvents.
  ///
  /// In ru, this message translates to:
  /// **'Отметок пока нет'**
  String get trkNoEvents;

  /// No description provided for @trkSearching.
  ///
  /// In ru, this message translates to:
  /// **'Ищем машины…'**
  String get trkSearching;

  /// No description provided for @trkAtCheckpointNow.
  ///
  /// In ru, this message translates to:
  /// **'На КПП'**
  String get trkAtCheckpointNow;

  /// No description provided for @navBack.
  ///
  /// In ru, this message translates to:
  /// **'Назад'**
  String get navBack;

  /// No description provided for @analytics.
  ///
  /// In ru, this message translates to:
  /// **'Аналитика'**
  String get analytics;

  /// No description provided for @tripCrumb.
  ///
  /// In ru, this message translates to:
  /// **'Рейс {plate}'**
  String tripCrumb(String plate);

  /// No description provided for @checkpointsDirectory.
  ///
  /// In ru, this message translates to:
  /// **'Справочник КПП'**
  String get checkpointsDirectory;

  /// No description provided for @orderNeed.
  ///
  /// In ru, this message translates to:
  /// **'Нужно'**
  String get orderNeed;

  /// No description provided for @orderTakenCount.
  ///
  /// In ru, this message translates to:
  /// **'Взяли'**
  String get orderTakenCount;

  /// No description provided for @orderMoving.
  ///
  /// In ru, this message translates to:
  /// **'В пути'**
  String get orderMoving;

  /// No description provided for @onTrucks.
  ///
  /// In ru, this message translates to:
  /// **'на {n} машинах'**
  String onTrucks(String n);

  /// No description provided for @moreActions.
  ///
  /// In ru, this message translates to:
  /// **'Ещё'**
  String get moreActions;

  /// No description provided for @searchTripsHint.
  ///
  /// In ru, this message translates to:
  /// **'Номер, водитель, заказ, клиент'**
  String get searchTripsHint;

  /// No description provided for @sortProblemsFirst.
  ///
  /// In ru, this message translates to:
  /// **'Сначала проблемы'**
  String get sortProblemsFirst;

  /// No description provided for @byCheckpoint.
  ///
  /// In ru, this message translates to:
  /// **'По КПП'**
  String get byCheckpoint;

  /// No description provided for @onMap.
  ///
  /// In ru, this message translates to:
  /// **'На карте'**
  String get onMap;

  /// No description provided for @longAtBorder.
  ///
  /// In ru, this message translates to:
  /// **'Долго на границе'**
  String get longAtBorder;

  /// No description provided for @hoursAtCheckpoint.
  ///
  /// In ru, this message translates to:
  /// **'{h} на КПП'**
  String hoursAtCheckpoint(String h);

  /// No description provided for @usuallyHours.
  ///
  /// In ru, this message translates to:
  /// **'обычно {h}'**
  String usuallyHours(String h);

  /// No description provided for @sinceTime.
  ///
  /// In ru, this message translates to:
  /// **'с {time}'**
  String sinceTime(String time);

  /// No description provided for @nobodyAtBorder.
  ///
  /// In ru, this message translates to:
  /// **'Сейчас на границе никого нет. Машины появятся здесь, когда подъедут к КПП.'**
  String get nobodyAtBorder;

  /// No description provided for @noTripsMatch.
  ///
  /// In ru, this message translates to:
  /// **'Ничего не нашлось. Сбросьте фильтры или измените поиск.'**
  String get noTripsMatch;

  /// No description provided for @clearFilters.
  ///
  /// In ru, this message translates to:
  /// **'Сбросить фильтры'**
  String get clearFilters;

  /// No description provided for @dashAtBorder.
  ///
  /// In ru, this message translates to:
  /// **'На границе сейчас'**
  String get dashAtBorder;

  /// No description provided for @dashAtBorderLongest.
  ///
  /// In ru, this message translates to:
  /// **'дольше всех {h} на {checkpoint}'**
  String dashAtBorderLongest(String checkpoint, String h);

  /// No description provided for @routeAuto.
  ///
  /// In ru, this message translates to:
  /// **'Автоматически по странам маршрута'**
  String get routeAuto;

  /// No description provided for @routeEdit.
  ///
  /// In ru, this message translates to:
  /// **'Изменить маршрут'**
  String get routeEdit;

  /// No description provided for @routePickHint.
  ///
  /// In ru, this message translates to:
  /// **'Отметьте КПП в порядке проезда. Ничего не отмечено — подберём автоматически.'**
  String get routePickHint;

  /// No description provided for @routeResetAuto.
  ///
  /// In ru, this message translates to:
  /// **'Сбросить на авто'**
  String get routeResetAuto;

  /// No description provided for @bordersTitle.
  ///
  /// In ru, this message translates to:
  /// **'Границы'**
  String get bordersTitle;

  /// No description provided for @colCheckpoint.
  ///
  /// In ru, this message translates to:
  /// **'КПП'**
  String get colCheckpoint;

  /// No description provided for @colDirection.
  ///
  /// In ru, this message translates to:
  /// **'Откуда → куда'**
  String get colDirection;

  /// No description provided for @borderArrived.
  ///
  /// In ru, this message translates to:
  /// **'Прибыл'**
  String get borderArrived;

  /// No description provided for @borderLeft.
  ///
  /// In ru, this message translates to:
  /// **'Убыл'**
  String get borderLeft;

  /// No description provided for @hoursOnBorder.
  ///
  /// In ru, this message translates to:
  /// **'Часов на границе'**
  String get hoursOnBorder;

  /// No description provided for @exportBorders.
  ///
  /// In ru, this message translates to:
  /// **'Границы в Excel'**
  String get exportBorders;

  /// No description provided for @noBordersYet.
  ///
  /// In ru, this message translates to:
  /// **'Границ пока нет'**
  String get noBordersYet;

  /// No description provided for @weeksN.
  ///
  /// In ru, this message translates to:
  /// **'{n} нед.'**
  String weeksN(String n);

  /// No description provided for @weekCol.
  ///
  /// In ru, this message translates to:
  /// **'Неделя'**
  String get weekCol;

  /// No description provided for @crossingsCol.
  ///
  /// In ru, this message translates to:
  /// **'Переходов'**
  String get crossingsCol;

  /// No description provided for @avgHoursCol.
  ///
  /// In ru, this message translates to:
  /// **'Среднее, ч'**
  String get avgHoursCol;

  /// No description provided for @maxHoursCol.
  ///
  /// In ru, this message translates to:
  /// **'Максимум, ч'**
  String get maxHoursCol;

  /// No description provided for @tripsCol.
  ///
  /// In ru, this message translates to:
  /// **'Рейсов'**
  String get tripsCol;

  /// No description provided for @avgTransitCol.
  ///
  /// In ru, this message translates to:
  /// **'В пути, дн.'**
  String get avgTransitCol;

  /// No description provided for @avgBorderCol.
  ///
  /// In ru, this message translates to:
  /// **'На границах, ч'**
  String get avgBorderCol;

  /// No description provided for @analyticsByRoute.
  ///
  /// In ru, this message translates to:
  /// **'По маршрутам'**
  String get analyticsByRoute;

  /// No description provided for @analyticsEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Данных пока мало: нужно около месяца рейсов.'**
  String get analyticsEmpty;

  /// No description provided for @addCheckpoint.
  ///
  /// In ru, this message translates to:
  /// **'Добавить КПП'**
  String get addCheckpoint;

  /// No description provided for @countryA.
  ///
  /// In ru, this message translates to:
  /// **'Страна A'**
  String get countryA;

  /// No description provided for @countryB.
  ///
  /// In ru, this message translates to:
  /// **'Страна B'**
  String get countryB;

  /// No description provided for @radiusKm.
  ///
  /// In ru, this message translates to:
  /// **'Радиус, км'**
  String get radiusKm;

  /// No description provided for @checkpointActive.
  ///
  /// In ru, this message translates to:
  /// **'Активен'**
  String get checkpointActive;

  /// No description provided for @checkpointInactive.
  ///
  /// In ru, this message translates to:
  /// **'Выключен'**
  String get checkpointInactive;

  /// No description provided for @noCheckpoints.
  ///
  /// In ru, this message translates to:
  /// **'КПП ещё нет. Добавьте первый — от него зависят схема маршрута и автоотметка границ.'**
  String get noCheckpoints;

  /// No description provided for @settingBorderAutodetect.
  ///
  /// In ru, this message translates to:
  /// **'Автоотметка границ по GPS'**
  String get settingBorderAutodetect;

  /// No description provided for @settingBorderAutodetectHint.
  ///
  /// In ru, this message translates to:
  /// **'Машина в радиусе КПП — отмечаем прибытие, отъехала — переход границы'**
  String get settingBorderAutodetectHint;

  /// No description provided for @settingEtaEnabled.
  ///
  /// In ru, this message translates to:
  /// **'Примерный срок прибытия'**
  String get settingEtaEnabled;

  /// No description provided for @settingEtaEnabledHint.
  ///
  /// In ru, this message translates to:
  /// **'Вне ТЗ: включает заказчик. Видят клиент и диспетчер'**
  String get settingEtaEnabledHint;

  /// No description provided for @settingEtaKmh.
  ///
  /// In ru, this message translates to:
  /// **'Средняя скорость для срока, км/ч'**
  String get settingEtaKmh;

  /// No description provided for @settingEtaBorderHours.
  ///
  /// In ru, this message translates to:
  /// **'Часов на границе по умолчанию'**
  String get settingEtaBorderHours;

  /// No description provided for @settingStaleMinutes.
  ///
  /// In ru, this message translates to:
  /// **'«Нет связи» через, мин'**
  String get settingStaleMinutes;

  /// No description provided for @trackingSettings.
  ///
  /// In ru, this message translates to:
  /// **'Отслеживание и границы'**
  String get trackingSettings;

  /// No description provided for @mediaTitle.
  ///
  /// In ru, this message translates to:
  /// **'Фото и видео'**
  String get mediaTitle;

  /// No description provided for @trkShareLink.
  ///
  /// In ru, this message translates to:
  /// **'Поделиться ссылкой'**
  String get trkShareLink;

  /// No description provided for @trkRevokeLink.
  ///
  /// In ru, this message translates to:
  /// **'Отозвать ссылку'**
  String get trkRevokeLink;

  /// No description provided for @trkShareTitle.
  ///
  /// In ru, this message translates to:
  /// **'Ссылка для отслеживания'**
  String get trkShareTitle;

  /// No description provided for @trkShareText.
  ///
  /// In ru, this message translates to:
  /// **'По ссылке без входа видно маршрут, машины и границы заказа. Цены, телефоны и документы не показываются.'**
  String get trkShareText;

  /// No description provided for @trkLinkCopied.
  ///
  /// In ru, this message translates to:
  /// **'Ссылка скопирована'**
  String get trkLinkCopied;

  /// No description provided for @trkLinkRevoked.
  ///
  /// In ru, this message translates to:
  /// **'Ссылка отозвана, она больше не откроется'**
  String get trkLinkRevoked;

  /// No description provided for @trkRevokeConfirm.
  ///
  /// In ru, this message translates to:
  /// **'Отозвать ссылку? По ней больше нельзя будет открыть заказ.'**
  String get trkRevokeConfirm;

  /// No description provided for @trkDeliveredOf.
  ///
  /// In ru, this message translates to:
  /// **'Доставлено {n} из {total}'**
  String trkDeliveredOf(String n, String total);

  /// No description provided for @trkMovingN.
  ///
  /// In ru, this message translates to:
  /// **'В пути: {n}'**
  String trkMovingN(String n);

  /// No description provided for @trkPublicTitle.
  ///
  /// In ru, this message translates to:
  /// **'Отслеживание заказа №{number}'**
  String trkPublicTitle(String number);

  /// No description provided for @trkPublicHint.
  ///
  /// In ru, this message translates to:
  /// **'Страница обновляется сама каждые несколько минут'**
  String get trkPublicHint;

  /// No description provided for @errLinkInvalid.
  ///
  /// In ru, this message translates to:
  /// **'Ссылка не найдена или отозвана. Попросите отправителя прислать новую.'**
  String get errLinkInvalid;

  /// No description provided for @errLinkExpired.
  ///
  /// In ru, this message translates to:
  /// **'Ссылка больше не действует: заказ завершён.'**
  String get errLinkExpired;

  /// No description provided for @trkSelectOrder.
  ///
  /// In ru, this message translates to:
  /// **'Выберите заказ слева, чтобы увидеть карту и машины'**
  String get trkSelectOrder;

  /// No description provided for @trkNoOrdersClient.
  ///
  /// In ru, this message translates to:
  /// **'Заказов пока нет. Когда диспетчер оформит ваш заказ, он появится здесь.'**
  String get trkNoOrdersClient;

  /// No description provided for @trkNoTrucksYet.
  ///
  /// In ru, this message translates to:
  /// **'Ищем машины — как только водитель возьмёт заказ, он появится здесь'**
  String get trkNoTrucksYet;

  /// No description provided for @trkNoMediaYet.
  ///
  /// In ru, this message translates to:
  /// **'Видео и фото накладной появятся после погрузки'**
  String get trkNoMediaYet;

  /// No description provided for @trkLastBorder.
  ///
  /// In ru, this message translates to:
  /// **'Последняя граница'**
  String get trkLastBorder;

  /// No description provided for @trkAtCheckpointQ.
  ///
  /// In ru, this message translates to:
  /// **'Вы на КПП {name}?'**
  String trkAtCheckpointQ(String name);

  /// No description provided for @trkMarkPassed.
  ///
  /// In ru, this message translates to:
  /// **'Отметить прохождение'**
  String get trkMarkPassed;

  /// No description provided for @trkOtherBorder.
  ///
  /// In ru, this message translates to:
  /// **'Другая граница'**
  String get trkOtherBorder;

  /// No description provided for @trkRouteCheckpoints.
  ///
  /// In ru, this message translates to:
  /// **'КПП по маршруту'**
  String get trkRouteCheckpoints;

  /// No description provided for @trkBorderMarked.
  ///
  /// In ru, this message translates to:
  /// **'Граница отмечена: {name}'**
  String trkBorderMarked(String name);

  /// No description provided for @trkBorderSheetTitle.
  ///
  /// In ru, this message translates to:
  /// **'Какую границу прошли?'**
  String get trkBorderSheetTitle;

  /// No description provided for @trkCondDeposit.
  ///
  /// In ru, this message translates to:
  /// **'Залог {amount} — переведите по реквизитам после принятия'**
  String trkCondDeposit(String amount);

  /// No description provided for @trkCondTime.
  ///
  /// In ru, this message translates to:
  /// **'{minutes} мин на перевод и загрузку чека'**
  String trkCondTime(String minutes);

  /// No description provided for @trkCondForfeit.
  ///
  /// In ru, this message translates to:
  /// **'Откажетесь после проверки чека — залог не вернётся'**
  String get trkCondForfeit;

  /// No description provided for @trkHoldToAccept.
  ///
  /// In ru, this message translates to:
  /// **'Удерживайте — принять заказ'**
  String get trkHoldToAccept;

  /// No description provided for @trkHoldHint.
  ///
  /// In ru, this message translates to:
  /// **'Удерживайте кнопку секунду'**
  String get trkHoldHint;

  /// No description provided for @trkDisplay.
  ///
  /// In ru, this message translates to:
  /// **'Экран'**
  String get trkDisplay;

  /// No description provided for @trkBigFont.
  ///
  /// In ru, this message translates to:
  /// **'Крупный шрифт'**
  String get trkBigFont;

  /// No description provided for @trkHighContrast.
  ///
  /// In ru, this message translates to:
  /// **'Высокий контраст'**
  String get trkHighContrast;

  /// No description provided for @trkBigFontHint.
  ///
  /// In ru, this message translates to:
  /// **'Текст и кнопки крупнее — удобно в кабине'**
  String get trkBigFontHint;

  /// No description provided for @trkHighContrastHint.
  ///
  /// In ru, this message translates to:
  /// **'Ярче второстепенный текст — лучше видно на солнце'**
  String get trkHighContrastHint;

  /// No description provided for @trkImportant.
  ///
  /// In ru, this message translates to:
  /// **'Важное'**
  String get trkImportant;

  /// No description provided for @trkGeneral.
  ///
  /// In ru, this message translates to:
  /// **'Общие'**
  String get trkGeneral;

  /// No description provided for @trkNoNotifications.
  ///
  /// In ru, this message translates to:
  /// **'Уведомлений пока нет. Здесь появятся новости о ваших заказах и рейсах.'**
  String get trkNoNotifications;

  /// No description provided for @trkNoTripsDriver.
  ///
  /// In ru, this message translates to:
  /// **'Рейсов пока нет. Возьмите заказ во вкладке «Заказы».'**
  String get trkNoTripsDriver;

  /// No description provided for @trkNoCarsYet.
  ///
  /// In ru, this message translates to:
  /// **'Список авто появится, когда диспетчер распределит машины'**
  String get trkNoCarsYet;

  /// No description provided for @trkWhereNowTitle.
  ///
  /// In ru, this message translates to:
  /// **'Где сейчас'**
  String get trkWhereNowTitle;

  /// No description provided for @trkOpenOrder.
  ///
  /// In ru, this message translates to:
  /// **'Открыть заказ'**
  String get trkOpenOrder;

  /// No description provided for @trkShowMore.
  ///
  /// In ru, this message translates to:
  /// **'Ещё {n}'**
  String trkShowMore(String n);

  /// No description provided for @settingNoGpsHours.
  ///
  /// In ru, this message translates to:
  /// **'«Нет данных» о машине через, ч'**
  String get settingNoGpsHours;

  /// No description provided for @ctyIntoKZ.
  ///
  /// In ru, this message translates to:
  /// **'Казахстан'**
  String get ctyIntoKZ;

  /// No description provided for @ctyIntoUZ.
  ///
  /// In ru, this message translates to:
  /// **'Узбекистан'**
  String get ctyIntoUZ;

  /// No description provided for @ctyIntoKG.
  ///
  /// In ru, this message translates to:
  /// **'Кыргызстан'**
  String get ctyIntoKG;

  /// No description provided for @ctyIntoTM.
  ///
  /// In ru, this message translates to:
  /// **'Туркменистан'**
  String get ctyIntoTM;

  /// No description provided for @ctyIntoIR.
  ///
  /// In ru, this message translates to:
  /// **'Иран'**
  String get ctyIntoIR;

  /// No description provided for @ctyIntoCN.
  ///
  /// In ru, this message translates to:
  /// **'Китай'**
  String get ctyIntoCN;

  /// No description provided for @ctyIntoRU.
  ///
  /// In ru, this message translates to:
  /// **'Россию'**
  String get ctyIntoRU;

  /// No description provided for @ctyIntoTJ.
  ///
  /// In ru, this message translates to:
  /// **'Таджикистан'**
  String get ctyIntoTJ;

  /// No description provided for @ctyIntoAZ.
  ///
  /// In ru, this message translates to:
  /// **'Азербайджан'**
  String get ctyIntoAZ;

  /// No description provided for @ctyIntoGE.
  ///
  /// In ru, this message translates to:
  /// **'Грузию'**
  String get ctyIntoGE;

  /// No description provided for @ctyIntoTR.
  ///
  /// In ru, this message translates to:
  /// **'Турцию'**
  String get ctyIntoTR;

  /// No description provided for @ctyIntoAF.
  ///
  /// In ru, this message translates to:
  /// **'Афганистан'**
  String get ctyIntoAF;

  /// No description provided for @trkNoOrdersDriver.
  ///
  /// In ru, this message translates to:
  /// **'Сейчас нет заказов для вашей машины. Когда появится подходящий, придёт уведомление; потяните вниз, чтобы обновить.'**
  String get trkNoOrdersDriver;

  /// No description provided for @errDeletionRequested.
  ///
  /// In ru, this message translates to:
  /// **'Пользователь попросил удалить аккаунт, разблокировать нельзя'**
  String get errDeletionRequested;

  /// No description provided for @invalidPhoneOrPassword.
  ///
  /// In ru, this message translates to:
  /// **'Неверный телефон или пароль'**
  String get invalidPhoneOrPassword;

  /// No description provided for @driverLoginHint.
  ///
  /// In ru, this message translates to:
  /// **'Логин и пароль выдаёт диспетчер. Забыли пароль? Попросите диспетчера сбросить его.'**
  String get driverLoginHint;

  /// No description provided for @changePassword.
  ///
  /// In ru, this message translates to:
  /// **'Сменить пароль'**
  String get changePassword;

  /// No description provided for @changeTempPasswordTitle.
  ///
  /// In ru, this message translates to:
  /// **'Придумайте свой пароль'**
  String get changeTempPasswordTitle;

  /// No description provided for @changeTempPasswordText.
  ///
  /// In ru, this message translates to:
  /// **'Сейчас у вас временный пароль от диспетчера. Придумайте свой, чтобы входить могли только вы.'**
  String get changeTempPasswordText;

  /// No description provided for @passwordChanged.
  ///
  /// In ru, this message translates to:
  /// **'Пароль изменён'**
  String get passwordChanged;

  /// No description provided for @addDriver.
  ///
  /// In ru, this message translates to:
  /// **'Добавить водителя'**
  String get addDriver;

  /// No description provided for @driverAccountCreated.
  ///
  /// In ru, this message translates to:
  /// **'Аккаунт водителя создан'**
  String get driverAccountCreated;

  /// No description provided for @driverPasswordReset.
  ///
  /// In ru, this message translates to:
  /// **'Пароль водителя сброшен'**
  String get driverPasswordReset;

  /// No description provided for @driverCredentialsText.
  ///
  /// In ru, this message translates to:
  /// **'Передайте водителю логин и временный пароль. При первом входе приложение попросит придумать свой пароль. Временный пароль больше не будет показан.'**
  String get driverCredentialsText;

  /// No description provided for @loginLabel.
  ///
  /// In ru, this message translates to:
  /// **'Логин'**
  String get loginLabel;

  /// No description provided for @tempPassword.
  ///
  /// In ru, this message translates to:
  /// **'Временный пароль'**
  String get tempPassword;

  /// No description provided for @resetPassword.
  ///
  /// In ru, this message translates to:
  /// **'Сбросить пароль'**
  String get resetPassword;

  /// No description provided for @resetPasswordConfirm.
  ///
  /// In ru, this message translates to:
  /// **'Старый пароль перестанет работать, водитель выйдет из приложения на всех телефонах.'**
  String get resetPasswordConfirm;

  /// No description provided for @tempPasswordNotChanged.
  ///
  /// In ru, this message translates to:
  /// **'Временный пароль не сменён'**
  String get tempPasswordNotChanged;

  /// No description provided for @copyLoginPassword.
  ///
  /// In ru, this message translates to:
  /// **'Скопировать логин и пароль'**
  String get copyLoginPassword;

  /// No description provided for @credentialsCopyText.
  ///
  /// In ru, this message translates to:
  /// **'Вход в KVIN: логин {login}, пароль {password}'**
  String credentialsCopyText(String login, String password);

  /// No description provided for @newPasswordSame.
  ///
  /// In ru, this message translates to:
  /// **'Новый пароль должен отличаться от старого'**
  String get newPasswordSame;

  /// No description provided for @gpsSuspect.
  ///
  /// In ru, this message translates to:
  /// **'Подозрительный GPS'**
  String get gpsSuspect;

  /// No description provided for @gpsMocked.
  ///
  /// In ru, this message translates to:
  /// **'Телефон сообщил о приложении подмены геолокации'**
  String get gpsMocked;

  /// No description provided for @gpsSpeedJump.
  ///
  /// In ru, this message translates to:
  /// **'Скачок точки: {kmh} км/ч, так грузовик не едет'**
  String gpsSpeedJump(String kmh);

  /// No description provided for @gpsChecked.
  ///
  /// In ru, this message translates to:
  /// **'Проверено'**
  String get gpsChecked;

  /// No description provided for @inbox.
  ///
  /// In ru, this message translates to:
  /// **'Входящие'**
  String get inbox;

  /// No description provided for @inboxEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Всё разобрано, ничего не ждёт'**
  String get inboxEmpty;

  /// No description provided for @inboxReceipt.
  ///
  /// In ru, this message translates to:
  /// **'Чек залога на проверку'**
  String get inboxReceipt;

  /// No description provided for @inboxDriverDocs.
  ///
  /// In ru, this message translates to:
  /// **'Документы водителя на проверку'**
  String get inboxDriverDocs;

  /// No description provided for @inboxRefused.
  ///
  /// In ru, this message translates to:
  /// **'Водитель отказался после залога'**
  String get inboxRefused;

  /// No description provided for @inboxRefund.
  ///
  /// In ru, this message translates to:
  /// **'Вернуть залог водителю'**
  String get inboxRefund;

  /// No description provided for @inboxDispute.
  ///
  /// In ru, this message translates to:
  /// **'Спор по рейсу'**
  String get inboxDispute;

  /// No description provided for @inboxNoGps.
  ///
  /// In ru, this message translates to:
  /// **'Нет GPS от машины'**
  String get inboxNoGps;

  /// No description provided for @tripNotes.
  ///
  /// In ru, this message translates to:
  /// **'Заметки диспетчера'**
  String get tripNotes;

  /// No description provided for @addNote.
  ///
  /// In ru, this message translates to:
  /// **'Добавить заметку'**
  String get addNote;

  /// No description provided for @pickedCount.
  ///
  /// In ru, this message translates to:
  /// **'Выбрано: {n}'**
  String pickedCount(String n);

  /// No description provided for @etaLabel.
  ///
  /// In ru, this message translates to:
  /// **'Прибытие'**
  String get etaLabel;

  /// No description provided for @etaApprox.
  ///
  /// In ru, this message translates to:
  /// **'примерно {time}'**
  String etaApprox(String time);

  /// No description provided for @kmLeft.
  ///
  /// In ru, this message translates to:
  /// **'осталось {km} км'**
  String kmLeft(String km);

  /// No description provided for @batterySettings.
  ///
  /// In ru, this message translates to:
  /// **'Настройки батареи'**
  String get batterySettings;

  /// No description provided for @copyOrder.
  ///
  /// In ru, this message translates to:
  /// **'Создать похожий'**
  String get copyOrder;
}

class _LDelegate extends LocalizationsDelegate<L> {
  const _LDelegate();

  @override
  Future<L> load(Locale locale) {
    return SynchronousFuture<L>(lookupL(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'fa', 'kk', 'ru'].contains(locale.languageCode);

  @override
  bool shouldReload(_LDelegate old) => false;
}

L lookupL(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return LEn();
    case 'fa':
      return LFa();
    case 'kk':
      return LKk();
    case 'ru':
      return LRu();
  }

  throw FlutterError(
    'L.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
