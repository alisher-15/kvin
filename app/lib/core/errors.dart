import 'package:http/http.dart' show ClientException;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../l10n/gen/app_localizations.dart';

/// True if the error is a connectivity problem (offline, DNS, timeout).
bool isNetworkError(Object e) {
  if (e is ClientException) return true;
  if (e is AuthRetryableFetchException) return true;
  if (e is StorageException && (e.statusCode == null || e.statusCode == '0')) return true;
  final s = e.toString();
  return s.contains('SocketException') ||
      s.contains('Failed host lookup') ||
      s.contains('Connection refused') ||
      s.contains('Connection closed') ||
      s.contains('TimeoutException') ||
      s.contains('XMLHttpRequest error') ||
      s.contains('Failed to fetch');
}

/// Business error code raised by app.fail() in the database (e.g. NO_CAPACITY).
String? businessCode(Object e) {
  if (e is PostgrestException && e.code == 'P0001') return e.message;
  return null;
}

String errorText(L l, Object e) {
  if (isNetworkError(e)) return l.errNetwork;
  if (e is AuthException) {
    if (e.code == 'invalid_credentials' || e.message.contains('Invalid login credentials')) return l.invalidCredentials;
    if (e.code == 'weak_password') return l.passwordTooShort;
    if (e.code == 'same_password') return l.errPasswordNotChanged;
    if (e.code == 'user_banned') return l.blockedText;
    return l.invalidCode;
  }
  if (e is FunctionException) {
    final d = e.details;
    if (d is Map && d['error'] is String) return codeText(l, d['error'] as String);
    return l.errorGeneric;
  }
  final code = businessCode(e);
  if (code != null) return codeText(l, code);
  if (e is PostgrestException && e.code == '23505') return l.errValidation;
  return l.errorGeneric;
}

/// Localized text for a business error code from the database.
String codeText(L l, String code) {
  switch (code) {
    case 'NOT_ALLOWED':
      return l.errNotAllowed;
    case 'NOT_ELIGIBLE':
      return l.errNotEligible;
    case 'NO_CAPACITY':
      return l.errNoCapacity;
    case 'ALREADY_ENGAGED':
      return l.errAlreadyEngaged;
    case 'ORDER_NOT_OPEN':
      return l.errOrderNotOpen;
    case 'LOADING_PASSED':
      return l.errLoadingPassed;
    case 'HAS_CAPACITY':
      return l.errHasCapacity;
    case 'BOOKING_EXPIRED':
      return l.errBookingExpired;
    case 'INVALID_PATH':
      return l.errInvalidPath;
    case 'INVALID_STATE':
      return l.errInvalidState;
    case 'INVALID_TRANSITION':
      return l.errInvalidTransition;
    case 'VIDEO_REQUIRED':
      return l.errVideoRequired;
    case 'VIDEO_TOO_LONG':
      return l.errVideoTooLong;
    case 'FILE_NOT_UPLOADED':
      return l.errFileNotUploaded;
    case 'FILE_TOO_SMALL':
      return l.errFileTooSmall;
    case 'INVALID_FILE_TYPE':
      return l.errInvalidFileType;
    case 'NO_CARS':
      return l.errNoCars;
    case 'TRIP_IN_PROGRESS':
      return l.errTripInProgress;
    case 'TRIP_CANCELLED':
      return l.errTripCancelled;
    case 'COMMENT_REQUIRED':
      return l.errCommentRequired;
    case 'REASON_REQUIRED':
      return l.errReasonRequired;
    case 'PHONE_TAKEN':
      return l.errPhoneTaken;
    case 'PASSWORD_NOT_CHANGED':
      return l.errPasswordNotChanged;
    case 'CREATE_FAILED':
    case 'UPDATE_FAILED':
      return l.errAccountNotSaved;
    case 'INVALID_PHONE':
      return l.errInvalidPhone;
    case 'CAPACITY_EXCEEDED':
      return l.errCapacityExceeded;
    case 'CAR_LOCKED':
      return l.errCarLocked;
    case 'INVALID_TRIP':
      return l.errInvalidTrip;
    case 'HAS_BOOKINGS':
      return l.errHasBookings;
    case 'ORDER_CLOSED':
      return l.errOrderClosed;
    case 'ORDER_LOCKED_FIELDS':
      return l.errOrderLockedFields;
    case 'TERMS_REQUIRED':
      return l.errTermsRequired;
    case 'DOC_EXPIRED':
      return l.errDocExpired;
    case 'VALIDATION':
      return l.errValidation;
    case 'NOT_FOUND':
      return l.errNotFound;
    case 'TRACKING_INACTIVE':
      return l.errTrackingInactive;
    case 'INVALID_LIST':
      return l.errInvalidList;
    case 'USE_RPC':
      return l.errUseRpc;
    case 'INVALID_EMAIL':
      return l.errInvalidEmail;
    case 'EMAIL_TAKEN':
      return l.errEmailTaken;
    case 'BODY_NOT_ALLOWED':
      return l.errBodyNotAllowed;
    case 'ADR_REQUIRED':
      return l.errAdrRequired;
    case 'WAYBILL_REQUIRED':
      return l.errWaybillRequired;
    case 'PRICES_DISABLED':
      return l.errPricesDisabled;
    case 'TOO_MANY_PHOTOS':
      return l.errTooManyPhotos;
    case 'NO_CARGO':
      return l.errNoCargo;
    case 'NOT_CARS_ORDER':
      return l.errNotCarsOrder;
    case 'NOT_GENERAL_ORDER':
      return l.errNotGeneralOrder;
    case 'DEDUCTION_TOO_LARGE':
      return l.errDeductionTooLarge;
    case 'MANAGER_NOT_STAFF':
      return l.errManagerNotStaff;
    case 'RESERVE_DISABLED':
      return l.errReserveDisabled;
    case 'DEDUCTION_ONLY_DISPUTE':
      return l.errDeductionOnlyDispute;
    case 'DELETION_BLOCKED':
      return l.errDeletionBlocked;
    case 'NO_DELETION_REQUEST':
      return l.errNoDeletionRequest;
    case 'OTHER_TRIP_ACTIVE':
      return l.errOtherTripActive;
    case 'LINK_INVALID':
      return l.errLinkInvalid;
    case 'LINK_EXPIRED':
      return l.errLinkExpired;
    case 'DELETION_REQUESTED':
      return l.errDeletionRequested;
  }
  return l.errorGeneric;
}
