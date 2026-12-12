import 'package:material_ui/material_ui.dart';

import '../l10n/gen/app_localizations.dart';
import 'theme.dart';

String roleLabel(L l, String? r) => switch (r) {
      'driver' => l.roleDriver,
      'client' => l.roleClient,
      'dispatcher' => l.roleDispatcher,
      'admin' => l.roleAdmin,
      _ => r ?? '—',
    };

/// [staff]: wording for the dispatcher ("cancelled by driver" instead of "by you").
String bookingStatusLabel(L l, String? s, {bool staff = false}) => switch (s) {
      'hold' => l.bkHold,
      'on_review' => l.bkOnReview,
      'confirmed' => l.bkConfirmed,
      'completed' => l.bkCompleted,
      'rejected' => l.bkRejected,
      'expired' => l.bkExpired,
      'cancelled_by_driver' => staff ? l.bkCancelledByDriverStaff : l.bkCancelledByDriver,
      'cancelled_by_company' => l.bkCancelledByCompany,
      'no_show' => l.bkNoShow,
      'reserve' => l.bkReserve,
      'reserve_offered' => l.bkReserveOffered,
      'offer_expired' => l.bkOfferExpired,
      'reserve_left' => l.bkReserveLeft,
      _ => s ?? '—',
    };

String depositStatusLabel(L l, String? s) => switch (s) {
      'pending' => l.depPending,
      'confirmed' => l.depConfirmed,
      'to_refund' => l.depToRefund,
      'refunded' => l.depRefunded,
      'forfeited' => l.depForfeited,
      'settled' => l.depSettled,
      'rejected' => l.depRejected,
      _ => s ?? '—',
    };

String tripStatusLabel(L l, String? s) => switch (s) {
      'formed' => l.tsFormed,
      'to_loading' => l.tsToLoading,
      'at_loading' => l.tsAtLoading,
      'in_transit' => l.tsInTransit,
      'arrived' => l.tsArrived,
      'unloaded' => l.tsUnloaded,
      'disputed' => l.tsDisputed,
      'closed' => l.tsClosed,
      'cancelled' => l.tsCancelled,
      _ => s ?? '—',
    };

String orderStatusLabel(L l, String? s) => switch (s) {
      'draft' => l.osDraft,
      'published' => l.osPublished,
      'staffed' => l.osStaffed,
      'in_progress' => l.osInProgress,
      'completed' => l.osCompleted,
      'cancelled' => l.osCancelled,
      _ => s ?? '—',
    };

String verificationLabel(L l, String? s) => switch (s) {
      'incomplete' => l.verifIncomplete,
      'pending' => l.verifPending,
      'rejected' => l.verifRejected,
      'expired' => l.verifExpired,
      'verified' => l.verifVerified,
      _ => s ?? '—',
    };

String docStatusLabel(L l, String? s) => switch (s) {
      'pending' => l.docPending,
      'approved' => l.docApproved,
      'rejected' => l.docRejected,
      _ => l.docMissing,
    };

String payoutStatusLabel(L l, String? s) => s == 'paid' ? l.payoutPaid : l.payoutToPay;

/// Semantic colour for any status string.
Color statusColor(String? s) => switch (s) {
      'verified' || 'approved' || 'confirmed' || 'completed' || 'closed' || 'refunded' || 'settled' || 'paid' =>
        Kvin.success,
      'hold' || 'on_review' || 'pending' || 'reserve_offered' || 'to_refund' || 'to_pay' || 'unloaded' ||
      'staffed' =>
        Kvin.warning,
      'rejected' || 'expired' || 'forfeited' || 'no_show' || 'disputed' || 'cancelled' || 'cancelled_by_driver' ||
      'cancelled_by_company' || 'blocked' || 'offer_expired' =>
        Kvin.danger,
      'to_loading' || 'at_loading' || 'in_transit' || 'arrived' || 'in_progress' || 'published' =>
        Kvin.info,
      _ => Kvin.neutral,
    };


/// Reason of the S-7 mark in words: 'mocked' or 'speed N km/h'.
String gpsSuspectText(L l, String? reason) {
  if (reason == 'mocked') return l.gpsMocked;
  final kmh = RegExp(r'\d+').firstMatch(reason ?? '')?.group(0);
  return kmh == null ? (reason ?? '') : l.gpsSpeedJump(kmh);
}
