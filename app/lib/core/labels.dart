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

// ---------------------------------------------------------------- tracking (G-1, G-2)

/// Client-facing stage of a trip or an order (`client_stage` in v_trips / v_orders, G-2).
String clientStageLabel(L l, String? stage) => switch (stage) {
      'searching' => l.stgSearching,
      'found' => l.stgFound,
      'to_loading' => l.stgToLoading,
      'in_transit' => l.stgInTransit,
      'at_border' => l.stgAtBorder,
      'unloading' => l.stgUnloading,
      'delivered' => l.stgDelivered,
      'cancelled' => l.stgCancelled,
      _ => stage ?? '—',
    };

/// Whose move it is (G-1): gold — yours, blue — someone is on it, green — done,
/// red — a problem, grey — nothing to do. The same status reads differently per role.
enum Tone { you, moving, done, problem, neutral }

Color toneColor(Tone t) => switch (t) {
      Tone.you => Kvin.gold,
      Tone.moving => Kvin.info,
      Tone.done => Kvin.success,
      Tone.problem => Kvin.danger,
      Tone.neutral => Kvin.neutral,
    };

/// 'dispatcher' / 'admin' / 'staff' → 'staff'.
String _role(String? role) => switch (role) {
      'driver' => 'driver',
      'client' => 'client',
      _ => 'staff',
    };

Tone orderTone(String? role, String? status) {
  final r = _role(role);
  return switch (status) {
    'draft' => r == 'staff' ? Tone.you : Tone.neutral,
    'published' => r == 'driver' ? Tone.you : Tone.moving,
    'staffed' || 'in_progress' => Tone.moving,
    'completed' => Tone.done,
    _ => Tone.neutral, // cancelled, unknown
  };
}

/// [stale]: no GPS for longer than `stale_after_minutes` (K-5) — a moving trip becomes a problem.
Tone tripTone(String? role, String? status, {bool stale = false}) {
  final r = _role(role);
  final active = const {'formed', 'to_loading', 'at_loading', 'in_transit', 'arrived'}.contains(status);
  if (active && stale && status != 'formed') return Tone.problem;
  return switch (status) {
    'formed' || 'to_loading' || 'at_loading' || 'in_transit' || 'arrived' => r == 'driver' ? Tone.you : Tone.moving,
    'unloaded' => r == 'client' ? Tone.you : Tone.moving,
    'disputed' => Tone.problem,
    'closed' => Tone.done,
    _ => Tone.neutral,
  };
}

Tone bookingTone(String? role, String? status) {
  final r = _role(role);
  return switch (status) {
    'hold' => r == 'driver' ? Tone.you : Tone.moving,
    'on_review' => r == 'driver' ? Tone.moving : Tone.you,
    'reserve' => Tone.moving,
    'reserve_offered' => r == 'driver' ? Tone.you : Tone.moving,
    'confirmed' || 'completed' => Tone.done,
    'rejected' || 'no_show' => Tone.problem,
    _ => Tone.neutral, // expired, cancelled_*, offer_expired, reserve_left
  };
}

/// Tone of a client stage: everything in motion is blue, delivered is green.
Tone stageTone(String? stage) => switch (stage) {
      'delivered' => Tone.done,
      'cancelled' || null => Tone.neutral,
      _ => Tone.moving,
    };

/// Country name for an ISO code (the 12 codes of the route region); unknown codes stay as they are.
String countryName(L l, String? code) => switch (code?.toUpperCase()) {
      'KZ' => l.ctyKZ,
      'UZ' => l.ctyUZ,
      'KG' => l.ctyKG,
      'TM' => l.ctyTM,
      'IR' => l.ctyIR,
      'CN' => l.ctyCN,
      'RU' => l.ctyRU,
      'TJ' => l.ctyTJ,
      'AZ' => l.ctyAZ,
      'GE' => l.ctyGE,
      'TR' => l.ctyTR,
      'AF' => l.ctyAF,
      _ => code ?? '—',
    };

/// Country as the object of «Въехал в …» (accusative in Russian, dative in Kazakh, K-2).
String countryInto(L l, String? code) => switch (code?.toUpperCase()) {
      'KZ' => l.ctyIntoKZ,
      'UZ' => l.ctyIntoUZ,
      'KG' => l.ctyIntoKG,
      'TM' => l.ctyIntoTM,
      'IR' => l.ctyIntoIR,
      'CN' => l.ctyIntoCN,
      'RU' => l.ctyIntoRU,
      'TJ' => l.ctyIntoTJ,
      'AZ' => l.ctyIntoAZ,
      'GE' => l.ctyIntoGE,
      'TR' => l.ctyIntoTR,
      'AF' => l.ctyIntoAF,
      _ => code ?? '—',
    };

/// `client_stage` of a v_trips row, derived from the trip status on servers without it.
String tripClientStage(Map t) {
  final s = t['client_stage'] as String?;
  if (s != null) return s;
  return switch (t['status']) {
    'formed' => 'found',
    'to_loading' || 'at_loading' => 'to_loading',
    'in_transit' => 'in_transit',
    'arrived' => 'unloading',
    'unloaded' || 'closed' || 'disputed' => 'delivered',
    'cancelled' => 'cancelled',
    _ => 'found',
  };
}

/// `client_stage` of a v_orders row, derived from the order status on servers without it.
String orderClientStage(Map o) {
  final s = o['client_stage'] as String?;
  if (s != null) return s;
  final trips = (o['trips_count'] as num?)?.toInt() ?? 0;
  return switch (o['status']) {
    'cancelled' => 'cancelled',
    'completed' => 'delivered',
    'in_progress' => 'in_transit',
    _ => trips > 0 ? 'found' : 'searching',
  };
}

/// Reason of the S-7 mark in words: 'mocked' or 'speed N km/h'.
String gpsSuspectText(L l, String? reason) {
  if (reason == 'mocked') return l.gpsMocked;
  final kmh = RegExp(r'\d+').firstMatch(reason ?? '')?.group(0);
  return kmh == null ? (reason ?? '') : l.gpsSpeedJump(kmh);
}
