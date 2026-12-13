// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class LEn extends L {
  LEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'KVIN';

  @override
  String get save => 'Save';

  @override
  String get cancel => 'Cancel';

  @override
  String get close => 'Close';

  @override
  String get confirm => 'Confirm';

  @override
  String get retry => 'Retry';

  @override
  String get next => 'Next';

  @override
  String get done => 'Done';

  @override
  String get edit => 'Edit';

  @override
  String get delete => 'Delete';

  @override
  String get add => 'Add';

  @override
  String get search => 'Search';

  @override
  String get refresh => 'Refresh';

  @override
  String get yes => 'Yes';

  @override
  String get no => 'No';

  @override
  String get loading => 'Loading…';

  @override
  String get errorGeneric => 'Something went wrong';

  @override
  String get noData => 'Nothing here yet';

  @override
  String get required => 'Required';

  @override
  String get language => 'Language';

  @override
  String get logout => 'Log out';

  @override
  String get notifications => 'Notifications';

  @override
  String get markAllRead => 'Mark all as read';

  @override
  String get call => 'Call';

  @override
  String get open => 'Open';

  @override
  String get details => 'Details';

  @override
  String get comment => 'Comment';

  @override
  String get reason => 'Reason';

  @override
  String get status => 'Status';

  @override
  String get total => 'Total';

  @override
  String get phone => 'Phone';

  @override
  String get settings => 'Settings';

  @override
  String get copy => 'Copy';

  @override
  String get copied => 'Copied';

  @override
  String get saved => 'Saved';

  @override
  String get filterAll => 'All';

  @override
  String get profile => 'Profile';

  @override
  String get download => 'Download';

  @override
  String get loginTitle => 'Sign in';

  @override
  String get loginSubtitle => 'Cars and freight transport';

  @override
  String get phoneLabel => 'Phone number';

  @override
  String get sendCode => 'Get code';

  @override
  String codeSentTo(String phone) {
    return 'Code sent to $phone';
  }

  @override
  String get codeLabel => 'SMS code';

  @override
  String get signIn => 'Sign in';

  @override
  String get changePhone => 'Change number';

  @override
  String get resendCode => 'Resend code';

  @override
  String get invalidCode => 'Invalid or expired code';

  @override
  String get blockedTitle => 'Access blocked';

  @override
  String get blockedText =>
      'Your account is blocked. Please contact the dispatcher.';

  @override
  String get roleDriver => 'Driver';

  @override
  String get roleClient => 'Client';

  @override
  String get roleDispatcher => 'Dispatcher';

  @override
  String get roleAdmin => 'Administrator';

  @override
  String get onboardingTitle => 'Driver registration';

  @override
  String get stepProfile => 'Profile';

  @override
  String get stepTruck => 'Truck and body';

  @override
  String get stepDocuments => 'Documents';

  @override
  String get fullName => 'Full name';

  @override
  String get citizenship => 'Citizenship';

  @override
  String get extraContact => 'Extra contact (WhatsApp / Telegram)';

  @override
  String get acceptTerms =>
      'I accept the public offer (including deposit rules) and consent to processing of my personal data';

  @override
  String get tractorPlate => 'Tractor plate number';

  @override
  String get trailerPlate => 'Trailer plate number';

  @override
  String get truckModel => 'Make / model';

  @override
  String get capacity => 'Capacity, cars';

  @override
  String get documentsHint =>
      'Take a photo of each document. The dispatcher usually checks them within a day.';

  @override
  String get takePhoto => 'Camera';

  @override
  String get fromGallery => 'Gallery / file';

  @override
  String get expiresAt => 'Valid until';

  @override
  String docPages(String n) {
    return 'Photos: $n';
  }

  @override
  String get submit => 'Submit';

  @override
  String get verifIncomplete =>
      'Fill in profile, car carrier and all documents';

  @override
  String get verifPending => 'Documents under review';

  @override
  String get verifRejected => 'Some documents were rejected';

  @override
  String get verifExpired => 'A document has expired';

  @override
  String get verifVerified => 'Verified';

  @override
  String get docPending => 'Under review';

  @override
  String get docApproved => 'Approved';

  @override
  String get docRejected => 'Rejected';

  @override
  String get docMissing => 'Not uploaded';

  @override
  String rejectReasonText(String reason) {
    return 'Reason: $reason';
  }

  @override
  String get tabOrders => 'Orders';

  @override
  String get tabMyTrips => 'My trips';

  @override
  String get noOrders => 'No open orders for your truck right now';

  @override
  String get loadingAt => 'Loading';

  @override
  String carsCount(String n) {
    return 'Cars: $n';
  }

  @override
  String freePlaces(String n) {
    return 'Free places: $n';
  }

  @override
  String get onlyReserve => 'Full — reserve only';

  @override
  String get ratePerCar => 'Rate per car';

  @override
  String get deposit => 'Deposit';

  @override
  String reserveCount(String n) {
    return 'In reserve: $n';
  }

  @override
  String get transit => 'Transit';

  @override
  String get bookAction => 'Book';

  @override
  String get joinReserve => 'Join reserve';

  @override
  String get completeVerification =>
      'Get your documents verified to book orders';

  @override
  String bookingTitle(String number) {
    return 'Booking for order #$number';
  }

  @override
  String holdTimer(String time) {
    return 'Place held for $time';
  }

  @override
  String payDeposit(String amount) {
    return 'Transfer the $amount deposit and upload the receipt';
  }

  @override
  String get paymentDetails => 'Payment details';

  @override
  String get uploadReceipt => 'Upload receipt';

  @override
  String get replaceReceipt => 'Replace receipt';

  @override
  String get receiptOnReview => 'Receipt is being checked by the dispatcher';

  @override
  String queueNo(String n) {
    return 'You are #$n in the queue';
  }

  @override
  String reserveNo(String n) {
    return 'You are #$n in reserve';
  }

  @override
  String get reserveOfferTitle => 'A place is offered to you!';

  @override
  String offerTimer(String time) {
    return 'Pay the deposit within $time';
  }

  @override
  String get cancelBooking => 'Cancel booking';

  @override
  String get leaveReserve => 'Leave reserve';

  @override
  String get cancelConfirmTitle => 'Cancel the booking?';

  @override
  String cancelRefundYes(String deadline) {
    return 'The deposit will be refunded: free cancellation until $deadline.';
  }

  @override
  String cancelRefundNo(String deadline) {
    return 'The deposit will NOT be refunded: free cancellation was possible until $deadline.';
  }

  @override
  String get cancelNoDeposit =>
      'No deposit yet — cancelling has no consequences.';

  @override
  String freeCancelUntil(String deadline) {
    return 'Free cancellation until $deadline';
  }

  @override
  String get bkHold => 'Hold';

  @override
  String get bkOnReview => 'Receipt under review';

  @override
  String get bkConfirmed => 'In queue';

  @override
  String get bkCompleted => 'Completed';

  @override
  String get bkRejected => 'Receipt rejected';

  @override
  String get bkExpired => 'Hold expired';

  @override
  String get bkCancelledByDriver => 'Cancelled by you';

  @override
  String get bkCancelledByCompany => 'Cancelled by company';

  @override
  String get bkNoShow => 'No-show';

  @override
  String get bkReserve => 'Reserve';

  @override
  String get bkReserveOffered => 'Place offered';

  @override
  String get bkOfferExpired => 'Offer expired';

  @override
  String get bkReserveLeft => 'Left reserve';

  @override
  String get depPending => 'Under review';

  @override
  String get depConfirmed => 'Paid';

  @override
  String get depToRefund => 'To refund';

  @override
  String get depRefunded => 'Refunded';

  @override
  String get depForfeited => 'Forfeited';

  @override
  String get depSettled => 'Added to payout';

  @override
  String get depRejected => 'Rejected';

  @override
  String tripTitle(String number) {
    return 'Trip · order #$number';
  }

  @override
  String get cars => 'Cars';

  @override
  String get carDocuments => 'Car documents';

  @override
  String get noCarsYet => 'Cars are not assigned yet';

  @override
  String get actToLoading => 'Heading to loading';

  @override
  String get actAtLoading => 'I\'m at loading';

  @override
  String get actLoaded => 'Loaded — video and waybill';

  @override
  String get actArrived => 'Arrived for unloading';

  @override
  String get actUnloaded => 'Unloaded — video and waybill';

  @override
  String get actBorder => 'Border crossed';

  @override
  String get chooseCountry => 'Which country did you enter?';

  @override
  String get trackingOn => 'Location sharing is on';

  @override
  String get trackingOff => 'Location sharing is off';

  @override
  String pendingSync(String n) {
    return 'Waiting to be sent: $n';
  }

  @override
  String get allSynced => 'Everything is sent';

  @override
  String get locationPermissionNeeded =>
      'Allow location access “Always” — otherwise the client won\'t see the truck on the map';

  @override
  String get batteryHint =>
      'Disable battery optimization for the app (Xiaomi, Huawei, Samsung), otherwise the phone may stop tracking';

  @override
  String get openSettings => 'Open settings';

  @override
  String get recordVideo => 'Video record';

  @override
  String recording(String s) {
    return 'Recording: $s s';
  }

  @override
  String get videoHint =>
      'Film the whole truck with the cargo — up to 15 seconds';

  @override
  String get startRecording => 'Start recording';

  @override
  String get stopRecording => 'Stop';

  @override
  String get retake => 'Retake';

  @override
  String get useVideo => 'Send video';

  @override
  String get mobileOnly => 'This feature is available in the mobile app';

  @override
  String get callDispatcher => 'Call the dispatcher';

  @override
  String get tsFormed => 'Formed';

  @override
  String get tsToLoading => 'Heading to loading';

  @override
  String get tsAtLoading => 'At loading';

  @override
  String get tsInTransit => 'In transit';

  @override
  String get tsArrived => 'Arrived';

  @override
  String get tsUnloaded => 'Unloaded';

  @override
  String get tsDisputed => 'Dispute';

  @override
  String get tsClosed => 'Closed';

  @override
  String get tsCancelled => 'Cancelled';

  @override
  String get finance => 'Finance';

  @override
  String get rate => 'Rate';

  @override
  String get toPay => 'To pay';

  @override
  String get payoutToPay => 'Awaiting payout';

  @override
  String get payoutPaid => 'Paid';

  @override
  String get myOrders => 'My orders';

  @override
  String orderTitle(String number) {
    return 'Order #$number';
  }

  @override
  String get delivered => 'Delivered';

  @override
  String get inTransitCount => 'In transit';

  @override
  String get trucks => 'Trucks';

  @override
  String updatedAgo(String ago) {
    return 'Updated $ago';
  }

  @override
  String get noPosition => 'No location data';

  @override
  String get timeline => 'Timeline';

  @override
  String get videos => 'Videos';

  @override
  String get loadingVideo => 'Loading video';

  @override
  String get unloadingVideo => 'Unloading video';

  @override
  String get disputePhoto => 'Claim photo';

  @override
  String get acceptTrip => 'Accept trip';

  @override
  String get rejectTrip => 'Reject';

  @override
  String get rejectHint => 'Describe the problem';

  @override
  String get addPhotos => 'Add photos';

  @override
  String get acceptConfirm =>
      'Confirm that all cars were received without claims';

  @override
  String get waitingAcceptance => 'Waiting for your acceptance';

  @override
  String get decisionAccepted => 'Accepted';

  @override
  String get decisionRejected => 'Rejected';

  @override
  String get driver => 'Driver';

  @override
  String get truck => 'Truck';

  @override
  String minutesAgo(String n) {
    return '$n min ago';
  }

  @override
  String hoursAgo(String n) {
    return '$n h ago';
  }

  @override
  String daysAgo(String n) {
    return '$n d ago';
  }

  @override
  String get justNow => 'just now';

  @override
  String borderEvent(String country) {
    return 'Border: $country';
  }

  @override
  String get osDraft => 'Draft';

  @override
  String get osPublished => 'Booking open';

  @override
  String get osStaffed => 'Fully staffed';

  @override
  String get osInProgress => 'In progress';

  @override
  String get osCompleted => 'Completed';

  @override
  String get osCancelled => 'Cancelled';

  @override
  String get dashboard => 'Dashboard';

  @override
  String get drivers => 'Drivers';

  @override
  String get clients => 'Clients';

  @override
  String get orders => 'Orders';

  @override
  String get monitoring => 'Monitoring';

  @override
  String get disputes => 'Disputes';

  @override
  String get deposits => 'Deposits';

  @override
  String get payouts => 'Payouts';

  @override
  String get admin => 'Administration';

  @override
  String get audit => 'Audit log';

  @override
  String get dashAttention => 'Needs attention';

  @override
  String get dashNothingPending => 'Nothing pending';

  @override
  String get dashDriversPending => 'Drivers to verify';

  @override
  String get dashReceipts => 'Receipts to check';

  @override
  String get dashDisputes => 'Open disputes';

  @override
  String get dashAwaiting => 'Awaiting client acceptance';

  @override
  String get dashRefunds => 'Deposits to refund';

  @override
  String get dashPayouts => 'Payouts to make';

  @override
  String get dashActiveTrips => 'Active trips';

  @override
  String get dashStale => 'No signal from the truck';

  @override
  String get dashOpenOrders => 'Open orders';

  @override
  String get approve => 'Approve';

  @override
  String get reject => 'Reject';

  @override
  String get block => 'Block';

  @override
  String get unblock => 'Unblock';

  @override
  String get blocked => 'Blocked';

  @override
  String get enterReason => 'Enter a reason';

  @override
  String get newClient => 'New client';

  @override
  String get companyName => 'Company';

  @override
  String get contactName => 'Contact person';

  @override
  String get addClientUser => 'Add client user';

  @override
  String get newOrder => 'New order';

  @override
  String get client => 'Client';

  @override
  String get origin => 'Loading point';

  @override
  String get destination => 'Unloading point';

  @override
  String get transitCountries =>
      'Transit countries (codes, comma separated: UZ, TM)';

  @override
  String get loadingDate => 'Loading date and time';

  @override
  String get notes => 'Notes';

  @override
  String get publish => 'Publish';

  @override
  String get unpublish => 'Unpublish';

  @override
  String get cancelOrder => 'Cancel order';

  @override
  String get reschedule => 'Reschedule';

  @override
  String get importExcel => 'Import from Excel';

  @override
  String get downloadTemplate => 'Excel template';

  @override
  String get addCar => 'Add car';

  @override
  String get vin => 'VIN';

  @override
  String get make => 'Make';

  @override
  String get model => 'Model';

  @override
  String get year => 'Year';

  @override
  String get color => 'Color';

  @override
  String importPreview(String bad, String ok) {
    return 'Rows: $ok, with errors: $bad';
  }

  @override
  String importDone(String n) {
    return 'Cars imported: $n';
  }

  @override
  String get uploadDocs => 'Upload documents';

  @override
  String get bulkDocsHint =>
      'You can pick many files at once: if a file name starts with the VIN it is attached to that car automatically';

  @override
  String unmatchedFiles(String files) {
    return 'Not matched: $files';
  }

  @override
  String get tabCars => 'Cars';

  @override
  String get tabQueue => 'Queue';

  @override
  String get tabTrips => 'Trips';

  @override
  String get reserve => 'Reserve';

  @override
  String get receipt => 'Receipt';

  @override
  String get confirmReceipt => 'Confirm deposit';

  @override
  String get rejectReceipt => 'Reject receipt';

  @override
  String get removeBooking => 'Remove from order';

  @override
  String get moveUp => 'Up';

  @override
  String get moveDown => 'Down';

  @override
  String get moveCar => 'Move to trip';

  @override
  String get manualMode => 'Manual distribution';

  @override
  String get resetDistribution => 'Back to automatic distribution';

  @override
  String unassignedCars(String n) {
    return 'Unassigned cars: $n';
  }

  @override
  String get markNoShow => 'No-show';

  @override
  String get manualStatus => 'Change status manually';

  @override
  String get closeTrip => 'Close trip';

  @override
  String get resolution => 'Dispute resolution';

  @override
  String get tripRate => 'Trip rate';

  @override
  String get markRefunded => 'Mark refunded';

  @override
  String get markPaid => 'Mark paid';

  @override
  String get exportPdf => 'PDF report';

  @override
  String get exportExcel => 'Export to Excel';

  @override
  String get documentTypes => 'Document types';

  @override
  String get locations => 'Locations';

  @override
  String get staffUsers => 'Staff';

  @override
  String get inviteStaff => 'Invite staff member';

  @override
  String get settingDeposit => 'Default deposit, ₸';

  @override
  String get settingFreeCancel => 'Free cancellation, hours before loading';

  @override
  String get settingHold => 'Place hold, minutes';

  @override
  String get settingReserve => 'Reserve reply window, hours';

  @override
  String get settingPayment => 'Deposit payment details';

  @override
  String get settingRetention => 'Video retention, months';

  @override
  String get settingDispatcherPhone => 'Dispatcher phone for drivers';

  @override
  String get nameRu => 'Name (RU)';

  @override
  String get nameKk => 'Name (KZ)';

  @override
  String get nameEn => 'Name (EN)';

  @override
  String get nameFa => 'Name (FA)';

  @override
  String get countryCode => 'Country (ISO code)';

  @override
  String get latitude => 'Latitude';

  @override
  String get longitude => 'Longitude';

  @override
  String get hasExpiry => 'Has expiry date';

  @override
  String get requiredDoc => 'Required';

  @override
  String get appliesTo => 'Applies to';

  @override
  String get pages => 'Photos / pages';

  @override
  String get reportTrip => 'Trip report';

  @override
  String get reportOrder => 'Order report';

  @override
  String generatedAt(String date) {
    return 'Generated $date';
  }

  @override
  String get route => 'Route';

  @override
  String get all => 'All';

  @override
  String get action => 'Action';

  @override
  String get user => 'User';

  @override
  String get when => 'When';

  @override
  String get closedByDispatcher => 'Closed by dispatcher';

  @override
  String get track => 'Track';

  @override
  String countPoints(String n) {
    return 'Points: $n';
  }

  @override
  String get queueEmpty => 'Nobody has booked yet';

  @override
  String get driverDocs => 'Driver documents';

  @override
  String get sum => 'Amount';

  @override
  String get noTrip => 'Trip not formed yet';

  @override
  String get pickFile => 'Choose file';

  @override
  String get staleBadge => 'No data';

  @override
  String get battery => 'Battery';

  @override
  String get selectRole => 'Role';

  @override
  String get errNotAllowed => 'Not allowed';

  @override
  String get errNotEligible => 'Get your documents verified first';

  @override
  String get errNoCapacity => 'No places left — you can join the reserve';

  @override
  String get errAlreadyEngaged => 'You already have an active booking or trip';

  @override
  String get errOrderNotOpen => 'Booking for this order is closed';

  @override
  String get errLoadingPassed => 'Loading time has passed';

  @override
  String get errHasCapacity => 'There are free places — book directly';

  @override
  String get errBookingExpired => 'The hold has expired';

  @override
  String get errInvalidPath => 'File upload error';

  @override
  String get errInvalidState => 'Action not available in the current status';

  @override
  String get errInvalidTransition => 'Steps cannot be skipped';

  @override
  String get errVideoRequired => 'Record the video first';

  @override
  String get errVideoTooLong => 'Video is longer than 15 seconds';

  @override
  String get errFileNotUploaded => 'The file has not uploaded yet, try again';

  @override
  String get errFileTooSmall => 'The file is empty or damaged, record it again';

  @override
  String get errInvalidFileType =>
      'Wrong file type: a video or photo is needed';

  @override
  String get errNoCars => 'No cars in this trip';

  @override
  String get errTripInProgress =>
      'Trip already started — contact the dispatcher';

  @override
  String get errTripCancelled => 'Trip cancelled';

  @override
  String get errCommentRequired => 'A comment is required';

  @override
  String get errReasonRequired => 'Please give a reason';

  @override
  String get errPhoneTaken => 'This number is already registered';

  @override
  String get errPasswordNotChanged =>
      'The new password must differ from the temporary one';

  @override
  String get errAccountNotSaved =>
      'The account was not saved, please try again';

  @override
  String get errInvalidPhone => 'Invalid phone number';

  @override
  String get errCapacityExceeded => 'No free space on this car carrier';

  @override
  String get errCarLocked => 'Car already loaded — cannot change';

  @override
  String get errInvalidTrip => 'Invalid trip';

  @override
  String get errHasBookings => 'The order has active bookings';

  @override
  String get errOrderClosed => 'Order is closed';

  @override
  String get errOrderLockedFields =>
      'These fields can only be changed via Reschedule / Cancel';

  @override
  String get errTermsRequired => 'You need to accept the offer';

  @override
  String get errDocExpired => 'The document has already expired';

  @override
  String get errValidation => 'Please check the fields';

  @override
  String get errNotFound => 'Not found';

  @override
  String get errNetwork =>
      'No connection. Try later — trip data will be sent automatically';

  @override
  String get errTrackingInactive => 'Tracking is not active for this trip';

  @override
  String get errInvalidList => 'The list has changed, refresh the page';

  @override
  String get errUseRpc => 'Use the dedicated button for this action';

  @override
  String get history => 'History';

  @override
  String get bkCancelledByDriverStaff => 'Cancelled by driver';

  @override
  String holdUntil(String time) {
    return 'Hold until $time';
  }

  @override
  String offerUntil(String time) {
    return 'Offer valid until $time';
  }

  @override
  String get tabStaffLogin => 'Client / staff';

  @override
  String get emailLabel => 'Email';

  @override
  String get passwordLabel => 'Password';

  @override
  String get passwordRepeat => 'Repeat password';

  @override
  String get firstLoginOrForgot => 'First login or forgot password';

  @override
  String get sendCodeEmail => 'Send code by email';

  @override
  String codeSentEmail(String email) {
    return 'Code sent to $email. If you don\'t see it, check the Spam folder.';
  }

  @override
  String get codeFromEmail => 'Code from the email';

  @override
  String get newPassword => 'New password (at least 8 characters)';

  @override
  String get setPasswordAndLogin => 'Save password and sign in';

  @override
  String get passwordsMismatch => 'Passwords do not match';

  @override
  String get passwordTooShort => 'At least 8 characters';

  @override
  String get invalidCredentials => 'Wrong email or password';

  @override
  String inviteSent(String email) {
    return 'Login code sent to $email';
  }

  @override
  String get staffLoginHint =>
      'Your account is created by the dispatcher. The first-login code will arrive by email.';

  @override
  String get sendLoginCode => 'Send login code';

  @override
  String get contactPhoneOptional => 'Contact phone (optional)';

  @override
  String get errInvalidEmail => 'Invalid email';

  @override
  String get errEmailTaken => 'This email is already in use';

  @override
  String get dashEmptyTrips => 'Car carriers without cars';

  @override
  String get noCarsWarning => 'No cars — remove the driver with a full refund';

  @override
  String get freePlacesLabel => 'Free places';

  @override
  String get queueNoLabel => 'Queue number';

  @override
  String get unassignedLabel => 'Unassigned';

  @override
  String get verificationStatus => 'Document check';

  @override
  String get cargo => 'Cargo';

  @override
  String get cargoKind => 'Cargo type';

  @override
  String get cargoKindCars => 'Cars';

  @override
  String get cargoKindGeneral => 'Other cargo';

  @override
  String get cargoName => 'Cargo description';

  @override
  String get quantity => 'Quantity';

  @override
  String get unit => 'Unit';

  @override
  String get unitCar => 'cars';

  @override
  String get unitT => 't';

  @override
  String get unitM3 => 'm³';

  @override
  String get unitPallet => 'pallets';

  @override
  String get unitTruck => 'trucks';

  @override
  String get unitTLong => 'Tonnes';

  @override
  String get unitM3Long => 'Cubic metres';

  @override
  String get unitPalletLong => 'Pallets';

  @override
  String get unitTruckLong => 'Whole trucks';

  @override
  String get cargoWeight => 'Cargo weight, t';

  @override
  String get cargoVolume => 'Cargo volume, m³';

  @override
  String get dangerous => 'Dangerous goods (ADR)';

  @override
  String get temperature => 'Temperature';

  @override
  String get tempMin => 'Temperature from, °C';

  @override
  String get tempMax => 'Temperature to, °C';

  @override
  String tempRange(String from, String to) {
    return '$from…$to °C';
  }

  @override
  String get bodyType => 'Body type';

  @override
  String get bodyTypes => 'Body types';

  @override
  String get allowedBodies => 'Allowed body types';

  @override
  String get anyBody => 'Any suitable body';

  @override
  String get ratePerUnit => 'Rate per unit';

  @override
  String get planByTruck => 'Plan by truck';

  @override
  String get plan => 'Plan';

  @override
  String get fact => 'Actual';

  @override
  String get editPlan => 'Edit plan';

  @override
  String planLeft(String n) {
    return 'Not planned: $n';
  }

  @override
  String get sealNo => 'Seal No.';

  @override
  String get loadedQty => 'Actually loaded';

  @override
  String get loadedQtyHint => 'Optional: if it differs from the plan';

  @override
  String get waybillPhotos => 'Waybill / CMR photos';

  @override
  String waybillHint(String max) {
    return 'Photograph the waybill or CMR: 1 to $max photos';
  }

  @override
  String get loadingWaybill => 'Waybill at loading';

  @override
  String get unloadingWaybill => 'Waybill at unloading';

  @override
  String get photosDone => 'Done';

  @override
  String truckTakes(String qty) {
    return 'Your truck takes up to $qty';
  }

  @override
  String progressTrucks(String n, String total) {
    return 'On the way: $n of $total trucks';
  }

  @override
  String progressQty(String n, String total) {
    return '$n of $total';
  }

  @override
  String get pricesEnabled => 'Amounts in the system';

  @override
  String get pricesEnabledHint =>
      'When off, rates and payouts are not entered or shown to anyone; a payout is marked “Settled”. The deposit works as before.';

  @override
  String get settingWaybillMax => 'Waybill photos: maximum';

  @override
  String get markSettled => 'Mark “Settled”';

  @override
  String get payoutSettled => 'Settled';

  @override
  String get payloadT => 'Payload, t';

  @override
  String get volumeM3 => 'Body volume, m³';

  @override
  String get palletsCount => 'Pallet places';

  @override
  String get containerFt => 'Container, ft';

  @override
  String get bodyFirstHint =>
      'Choose the body type first: the fields and the document list depend on it';

  @override
  String get forDangerous => 'For dangerous goods (ADR)';

  @override
  String get forBodies => 'For body types (empty = all)';

  @override
  String get temperatureBody => 'Temperature-controlled';

  @override
  String get capacitiesToFill => 'Capacities the driver fills in';

  @override
  String get optionalDoc => 'Optional';

  @override
  String get code => 'Code';

  @override
  String get errBodyNotAllowed => 'Your truck does not fit this order';

  @override
  String get errAdrRequired =>
      'An ADR certificate is required — upload it in your documents';

  @override
  String get errWaybillRequired => 'Photograph the waybill (CMR) first';

  @override
  String get errPricesDisabled => 'Amounts are switched off';

  @override
  String get errTooManyPhotos => 'Too many photos';

  @override
  String get errNoCargo => 'No cargo planned for this trip';

  @override
  String get errNotCarsOrder => 'This order has no car list';

  @override
  String get errNotGeneralOrder => 'The plan is only for “Other cargo” orders';

  @override
  String get capacityGeneric => 'Capacity';

  @override
  String freeQty(String n) {
    return 'Free: $n';
  }

  @override
  String get freeQtyLabel => 'Free';

  @override
  String ratePerUnitOf(String unit) {
    return 'Rate per $unit';
  }

  @override
  String get cameraUnavailable => 'The camera is not available on this device';

  @override
  String get cameraDenied =>
      'No access to the camera. Allow it in the phone settings';

  @override
  String get debugTestFile => 'Test file (debug only)';

  @override
  String get loadedTitle => 'Loaded';

  @override
  String get optionalField => 'Optional';

  @override
  String get pageNotFound => 'This page doesn\'t exist';

  @override
  String get goHome => 'Go home';

  @override
  String get deleteAccount => 'Delete account';

  @override
  String get deleteAccountConfirm =>
      'Login will be blocked right away. Once the dispatcher closes your trips and settlements, your personal data and documents are deleted; financial records stay without your name. The request cannot be undone.';

  @override
  String get deleteAccountDone => 'Request accepted, login blocked';

  @override
  String get deletionRequests => 'Account deletion';

  @override
  String get anonymize => 'Anonymise';

  @override
  String get anonymizeConfirm =>
      'Personal data and document files will be deleted permanently. Continue?';

  @override
  String get anonymized => 'Anonymised';

  @override
  String get deletionReady => 'Ready to anonymise';

  @override
  String get blockerActiveBooking => 'Active booking';

  @override
  String get blockerActiveTrip => 'Unfinished trip';

  @override
  String get blockerDepositOpen => 'Deposit not settled';

  @override
  String get blockerPayoutOpen => 'Payout not made';

  @override
  String get deletionRequestedText =>
      'Your account is being deleted at your request.';

  @override
  String get deduction => 'Deduction';

  @override
  String get deductionReason => 'Deduction reason';

  @override
  String deductionMax(String amount) {
    return 'At most $amount';
  }

  @override
  String get errDeductionTooLarge => 'Deduction exceeds the payout';

  @override
  String get errDeductionOnlyDispute =>
      'A deduction is only possible when closing a dispute';

  @override
  String get errDeletionBlocked => 'Close the trips and settlements first';

  @override
  String get errNoDeletionRequest => 'No deletion request';

  @override
  String get errOtherTripActive => 'Unload the current trip first';

  @override
  String get acceptOrder => 'Take the order';

  @override
  String get acceptOrderTitle => 'Take this order?';

  @override
  String acceptOrderText(String amount, String minutes) {
    return 'The order will be held for you. Within $minutes min transfer the $amount deposit and upload the receipt, otherwise the order goes to others. If you refuse after uploading the receipt, the deposit is forfeited.';
  }

  @override
  String get orderTaken => 'Another driver has already taken this order';

  @override
  String get cancelForfeit =>
      'The deposit will be forfeited: after the receipt is uploaded, refusal is non-refundable. The owner will be notified and the order will go to another driver.';

  @override
  String get cancelBeforeDeposit =>
      'No deposit yet, so refusing is free. Other drivers will see the order again.';

  @override
  String get refuseOrder => 'Refuse the order';

  @override
  String get managerTitle => 'Your manager';

  @override
  String get managerHint =>
      'Call your manager: they will tell you where and when to arrive.';

  @override
  String get managerAfterDeposit =>
      'The manager\'s number appears once the deposit is confirmed.';

  @override
  String get callManager => 'Call the manager';

  @override
  String get manager => 'Manager';

  @override
  String get managerNone => 'Not assigned';

  @override
  String get orderMode => 'Order scenario';

  @override
  String get orderModeFirstCome => 'First to take it carries it';

  @override
  String get orderModeQueue => 'Queue by receipts and reserve';

  @override
  String get loadingTimeLock => 'No taking orders after the loading time';

  @override
  String get staffPhone => 'Phone for drivers';

  @override
  String get errManagerNotStaff =>
      'Only a dispatcher or admin can be a manager';

  @override
  String get errReserveDisabled =>
      'The reserve is off: the order goes to whoever takes it first';

  @override
  String get cancelRefundGranted =>
      'The deposit will be refunded: the dispatcher allowed refusing without loss.';

  @override
  String get stgSearching => 'Looking for trucks';

  @override
  String get stgFound => 'Trucks found';

  @override
  String get stgToLoading => 'Heading to loading';

  @override
  String get stgInTransit => 'In transit';

  @override
  String get stgAtBorder => 'At the border';

  @override
  String get stgUnloading => 'Unloading';

  @override
  String get stgDelivered => 'Delivered';

  @override
  String get stgCancelled => 'Cancelled';

  @override
  String get ctyKZ => 'Kazakhstan';

  @override
  String get ctyUZ => 'Uzbekistan';

  @override
  String get ctyKG => 'Kyrgyzstan';

  @override
  String get ctyTM => 'Turkmenistan';

  @override
  String get ctyIR => 'Iran';

  @override
  String get ctyCN => 'China';

  @override
  String get ctyRU => 'Russia';

  @override
  String get ctyTJ => 'Tajikistan';

  @override
  String get ctyAZ => 'Azerbaijan';

  @override
  String get ctyGE => 'Georgia';

  @override
  String get ctyTR => 'Türkiye';

  @override
  String get ctyAF => 'Afghanistan';

  @override
  String trkWhereNow(String ago, String city, String country) {
    return '$country, near $city, $ago';
  }

  @override
  String trkLastPointAgo(String ago) {
    return 'Last point: $ago';
  }

  @override
  String trkNoSignalSince(String city, String time) {
    return 'No signal since $time, last point: $city';
  }

  @override
  String trkNoSignalSinceShort(String time) {
    return 'No signal since $time';
  }

  @override
  String trkAtCheckpointSince(String name, String time) {
    return 'At $name checkpoint since $time';
  }

  @override
  String trkCrossedInto(String country) {
    return 'Entered $country';
  }

  @override
  String trkCheckpoint(String name) {
    return '$name checkpoint';
  }

  @override
  String trkHoursAtBorder(String hours) {
    return '$hours at the border';
  }

  @override
  String trkHoursShort(String n) {
    return '$n h';
  }

  @override
  String trkMinShort(String n) {
    return '$n min';
  }

  @override
  String get trkLoadingPoint => 'Loading';

  @override
  String get trkUnloadingPoint => 'Unloading';

  @override
  String trkPassedAt(String time) {
    return 'Passed $time';
  }

  @override
  String trkWaitingSince(String time) {
    return 'Waiting since $time';
  }

  @override
  String get trkNext => 'Next';

  @override
  String trkUsually(String hours) {
    return 'usually $hours';
  }

  @override
  String trkEta(String dates) {
    return 'Arrives around $dates';
  }

  @override
  String trkNextBorder(String checkpoint, String dir) {
    return 'Next: border $dir, $checkpoint';
  }

  @override
  String trkNextUnloading(String city) {
    return 'Next: unloading, $city';
  }

  @override
  String get trkRouteNotReady => 'The route is not ready yet';

  @override
  String get trkNoEvents => 'No marks yet';

  @override
  String get trkSearching => 'Looking for trucks…';

  @override
  String get trkAtCheckpointNow => 'At the checkpoint';

  @override
  String get navBack => 'Back';

  @override
  String get analytics => 'Analytics';

  @override
  String tripCrumb(String plate) {
    return 'Trip $plate';
  }

  @override
  String get checkpointsDirectory => 'Border checkpoints';

  @override
  String get orderNeed => 'Needed';

  @override
  String get orderTakenCount => 'Taken';

  @override
  String get orderMoving => 'On the way';

  @override
  String onTrucks(String n) {
    return 'on $n trucks';
  }

  @override
  String get moreActions => 'More';

  @override
  String get searchTripsHint => 'Plate, driver, order, client';

  @override
  String get sortProblemsFirst => 'Problems first';

  @override
  String get byCheckpoint => 'By checkpoint';

  @override
  String get onMap => 'On the map';

  @override
  String get longAtBorder => 'Long at the border';

  @override
  String hoursAtCheckpoint(String h) {
    return '$h at the checkpoint';
  }

  @override
  String usuallyHours(String h) {
    return 'usually $h';
  }

  @override
  String sinceTime(String time) {
    return 'since $time';
  }

  @override
  String get nobodyAtBorder =>
      'Nobody is at a border now. Trucks show up here when they reach a checkpoint.';

  @override
  String get noTripsMatch =>
      'Nothing found. Clear the filters or change the search.';

  @override
  String get clearFilters => 'Clear filters';

  @override
  String get dashAtBorder => 'At the border now';

  @override
  String dashAtBorderLongest(String checkpoint, String h) {
    return 'longest $h at $checkpoint';
  }

  @override
  String get routeAuto => 'Automatic by route countries';

  @override
  String get routeEdit => 'Edit route';

  @override
  String get routePickHint =>
      'Tick checkpoints in the order the trucks pass them. Nothing ticked — we pick them automatically.';

  @override
  String get routeResetAuto => 'Reset to automatic';

  @override
  String get bordersTitle => 'Borders';

  @override
  String get colCheckpoint => 'Checkpoint';

  @override
  String get colDirection => 'From → to';

  @override
  String get borderArrived => 'Arrived';

  @override
  String get borderLeft => 'Left';

  @override
  String get hoursOnBorder => 'Hours at the border';

  @override
  String get exportBorders => 'Borders to Excel';

  @override
  String get noBordersYet => 'No borders yet';

  @override
  String weeksN(String n) {
    return '$n wk';
  }

  @override
  String get weekCol => 'Week';

  @override
  String get crossingsCol => 'Crossings';

  @override
  String get avgHoursCol => 'Average, h';

  @override
  String get maxHoursCol => 'Maximum, h';

  @override
  String get tripsCol => 'Trips';

  @override
  String get avgTransitCol => 'In transit, days';

  @override
  String get avgBorderCol => 'At borders, h';

  @override
  String get analyticsByRoute => 'By route';

  @override
  String get analyticsEmpty =>
      'Not enough data yet: about a month of trips is needed.';

  @override
  String get addCheckpoint => 'Add checkpoint';

  @override
  String get countryA => 'Country A';

  @override
  String get countryB => 'Country B';

  @override
  String get radiusKm => 'Radius, km';

  @override
  String get checkpointActive => 'Active';

  @override
  String get checkpointInactive => 'Off';

  @override
  String get noCheckpoints =>
      'No checkpoints yet. Add the first one: the route scheme and automatic border marks depend on them.';

  @override
  String get settingBorderAutodetect => 'Automatic border marks by GPS';

  @override
  String get settingBorderAutodetectHint =>
      'A truck inside a checkpoint radius is marked as arrived; when it leaves, the border is crossed';

  @override
  String get settingEtaEnabled => 'Estimated arrival';

  @override
  String get settingEtaEnabledHint =>
      'Outside the spec: the customer decides. Seen by clients and dispatchers';

  @override
  String get settingEtaKmh => 'Average speed for the estimate, km/h';

  @override
  String get settingEtaBorderHours => 'Default hours at a border';

  @override
  String get settingStaleMinutes => '«No signal» after, min';

  @override
  String get trackingSettings => 'Tracking and borders';

  @override
  String get mediaTitle => 'Photos and videos';

  @override
  String get trkShareLink => 'Share a link';

  @override
  String get trkRevokeLink => 'Revoke the link';

  @override
  String get trkShareTitle => 'Tracking link';

  @override
  String get trkShareText =>
      'Anyone with the link sees the order\'s route, trucks and borders without signing in. Prices, phones and documents are not shown.';

  @override
  String get trkLinkCopied => 'Link copied';

  @override
  String get trkLinkRevoked => 'Link revoked, it will no longer open';

  @override
  String get trkRevokeConfirm =>
      'Revoke the link? It will no longer open the order.';

  @override
  String trkDeliveredOf(String n, String total) {
    return 'Delivered $n of $total';
  }

  @override
  String trkMovingN(String n) {
    return 'On the way: $n';
  }

  @override
  String trkPublicTitle(String number) {
    return 'Tracking order #$number';
  }

  @override
  String get trkPublicHint => 'The page refreshes by itself every few minutes';

  @override
  String get errLinkInvalid =>
      'The link was not found or has been revoked. Ask the sender for a new one.';

  @override
  String get errLinkExpired =>
      'The link no longer works: the order is finished.';

  @override
  String get trkSelectOrder =>
      'Pick an order on the left to see its map and trucks';

  @override
  String get trkNoOrdersClient =>
      'No orders yet. When the dispatcher creates your order, it will appear here.';

  @override
  String get trkNoTrucksYet =>
      'Looking for trucks — as soon as a driver takes the order, it will appear here';

  @override
  String get trkNoMediaYet => 'Videos and waybill photos appear after loading';

  @override
  String get trkLastBorder => 'Last border';

  @override
  String trkAtCheckpointQ(String name) {
    return 'Are you at $name checkpoint?';
  }

  @override
  String get trkMarkPassed => 'Mark as crossed';

  @override
  String get trkOtherBorder => 'Another border';

  @override
  String get trkRouteCheckpoints => 'Checkpoints on the route';

  @override
  String trkBorderMarked(String name) {
    return 'Border marked: $name';
  }

  @override
  String get trkBorderSheetTitle => 'Which border did you cross?';

  @override
  String trkCondDeposit(String amount) {
    return 'Deposit $amount — transfer it after taking the order';
  }

  @override
  String trkCondTime(String minutes) {
    return '$minutes min to transfer and upload the receipt';
  }

  @override
  String get trkCondForfeit =>
      'If you refuse after the receipt is checked, the deposit is not returned';

  @override
  String get trkHoldToAccept => 'Hold to take the order';

  @override
  String get trkHoldHint => 'Hold the button for a second';

  @override
  String get trkDisplay => 'Display';

  @override
  String get trkBigFont => 'Large text';

  @override
  String get trkHighContrast => 'High contrast';

  @override
  String get trkBigFontHint => 'Bigger text and buttons — easier in the cab';

  @override
  String get trkHighContrastHint =>
      'Brighter secondary text — easier to read in the sun';

  @override
  String get trkImportant => 'Important';

  @override
  String get trkGeneral => 'General';

  @override
  String get trkNoNotifications =>
      'No notifications yet. News about your orders and trips will appear here.';

  @override
  String get trkNoTripsDriver =>
      'No trips yet. Take an order on the Orders tab.';

  @override
  String get trkNoCarsYet =>
      'The car list appears once the dispatcher assigns the cars';

  @override
  String get trkWhereNowTitle => 'Where now';

  @override
  String get trkOpenOrder => 'Open the order';

  @override
  String trkShowMore(String n) {
    return '$n more';
  }

  @override
  String get settingNoGpsHours => '«No data» about a truck after, h';

  @override
  String get ctyIntoKZ => 'Kazakhstan';

  @override
  String get ctyIntoUZ => 'Uzbekistan';

  @override
  String get ctyIntoKG => 'Kyrgyzstan';

  @override
  String get ctyIntoTM => 'Turkmenistan';

  @override
  String get ctyIntoIR => 'Iran';

  @override
  String get ctyIntoCN => 'China';

  @override
  String get ctyIntoRU => 'Russia';

  @override
  String get ctyIntoTJ => 'Tajikistan';

  @override
  String get ctyIntoAZ => 'Azerbaijan';

  @override
  String get ctyIntoGE => 'Georgia';

  @override
  String get ctyIntoTR => 'Türkiye';

  @override
  String get ctyIntoAF => 'Afghanistan';

  @override
  String get trkNoOrdersDriver =>
      'No orders for your truck right now. You will get a notification when a suitable one appears; pull down to refresh.';

  @override
  String get errDeletionRequested =>
      'The user asked to delete the account, it can\'t be unblocked';

  @override
  String get invalidPhoneOrPassword => 'Wrong phone or password';

  @override
  String get driverLoginHint =>
      'The dispatcher gives you the login and password. Forgot the password? Ask the dispatcher to reset it.';

  @override
  String get changePassword => 'Change password';

  @override
  String get changeTempPasswordTitle => 'Choose your own password';

  @override
  String get changeTempPasswordText =>
      'You have a temporary password from the dispatcher. Choose your own so that only you can sign in.';

  @override
  String get passwordChanged => 'Password changed';

  @override
  String get addDriver => 'Add driver';

  @override
  String get driverAccountCreated => 'Driver account created';

  @override
  String get driverPasswordReset => 'Driver password reset';

  @override
  String get driverCredentialsText =>
      'Give the driver the login and the temporary password. At first sign-in the app asks for a new password. The temporary password won\'t be shown again.';

  @override
  String get loginLabel => 'Login';

  @override
  String get tempPassword => 'Temporary password';

  @override
  String get resetPassword => 'Reset password';

  @override
  String get resetPasswordConfirm =>
      'The old password stops working and the driver is signed out on all phones.';

  @override
  String get tempPasswordNotChanged => 'Temporary password not changed';

  @override
  String get copyLoginPassword => 'Copy login and password';

  @override
  String credentialsCopyText(String login, String password) {
    return 'KVIN sign-in: login $login, password $password';
  }

  @override
  String get newPasswordSame => 'The new password must differ from the old one';

  @override
  String get gpsSuspect => 'Suspicious GPS';

  @override
  String get gpsMocked => 'The phone reported a fake-location app';

  @override
  String gpsSpeedJump(String kmh) {
    return 'Point jump: $kmh km/h, a truck cannot drive that fast';
  }

  @override
  String get gpsChecked => 'Checked';

  @override
  String get inbox => 'Inbox';

  @override
  String get inboxEmpty => 'All clear, nothing is waiting';

  @override
  String get inboxReceipt => 'Deposit receipt to check';

  @override
  String get inboxDriverDocs => 'Driver documents to check';

  @override
  String get inboxRefused => 'Driver refused after the deposit';

  @override
  String get inboxRefund => 'Return the deposit to the driver';

  @override
  String get inboxDispute => 'Trip dispute';

  @override
  String get inboxNoGps => 'No GPS from the truck';

  @override
  String get tripNotes => 'Dispatcher notes';

  @override
  String get addNote => 'Add a note';

  @override
  String pickedCount(String n) {
    return 'Selected: $n';
  }

  @override
  String get etaLabel => 'Arrival';

  @override
  String etaApprox(String time) {
    return 'about $time';
  }

  @override
  String kmLeft(String km) {
    return '$km km left';
  }

  @override
  String get batterySettings => 'Battery settings';

  @override
  String get copyOrder => 'Create a similar one';
}
