import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/labels.dart';
import '../../core/session.dart';
import '../../core/supa.dart';
import '../../core/widgets.dart';

/// G-1 for the dispatcher: the colour says whose move it is. Built on the shared
/// [orderTone] / [tripTone] / [bookingTone] (core/labels.dart) plus what only the staff lists know:
/// a receipt waiting for review, a dispute to close, a deposit to refund or a driver who refused is
/// the dispatcher's move (gold); a trip without GPS for `alert_no_gps_hours` is a problem (red).

/// A numeric 0/1 switch in `settings` (e.g. `trip_eta_enabled`); also takes true/false and '1'/'0'.
bool settingOn(dynamic v) => v is bool ? v : ((v is num ? v : num.tryParse('${v ?? ''}')) ?? 0) != 0;

/// Hours without GPS after which a moving trip counts as «нет данных» (setting `alert_no_gps_hours`, default 2).
final staleHoursProvider = Provider<double>((ref) {
  final v = ref.watch(settingsProvider).value?['alert_no_gps_hours'];
  final h = (v is num ? v : num.tryParse('${v ?? ''}'))?.toDouble();
  return h == null || h <= 0 ? 2 : h;
});

const _gpsStatuses = {'to_loading', 'at_loading', 'in_transit', 'arrived'};

/// `v_trips.stale` when the view has it; otherwise the last point is older than [hours].
bool tripIsStale(Json t, double hours) {
  if (!_gpsStatuses.contains(t['status'])) return false;
  final flag = t['stale'];
  if (flag is bool) return flag;
  // A row without position data (e.g. a booking's trip status) can't tell — don't cry wolf.
  if (!t.containsKey('last_point_at')) return false;
  final last = parseTs(t['last_point_at']) ?? parseTs(t['updated_at']);
  return last == null || DateTime.now().difference(last) > Duration(minutes: (hours * 60).round());
}

Tone staffOrderTone(Json o) {
  if (((o['receipts_pending'] as num?) ?? 0) > 0) return Tone.you;
  return orderTone('staff', o['status'] as String?);
}

Tone staffTripTone(Json t, {bool stale = false}) {
  final s = t['status'] as String?;
  if (s == 'disputed') return Tone.you; // the dispatcher closes the dispute
  return tripTone('staff', s, stale: stale);
}

/// A driver who refused after the deposit was checked (first come): the order went back to the feed
/// and the dispatcher decides what to do with the deposit and the free place.
bool bookingRefused(Json b) =>
    b['status'] == 'cancelled_by_driver' && const {'confirmed', 'forfeited'}.contains(b['deposit_status']);

Tone staffBookingTone(Json b) {
  if (bookingRefused(b)) return Tone.you;
  return bookingTone('staff', b['status'] as String?);
}

Color staffOrderColor(Json o) => toneColor(staffOrderTone(o));

/// Status chip of a trip in staff lists; red «нет связи» wins over the status.
class StaffTripChip extends ConsumerWidget {
  const StaffTripChip(this.trip, {super.key});
  final Json trip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stale = tripIsStale(trip, ref.watch(staleHoursProvider));
    final s = trip['status'] as String?;
    return StatusChip(stale ? '${tripStatusLabel(context.l, s)} · ${context.l.staleBadge}' : tripStatusLabel(context.l, s),
        toneColor(staffTripTone(trip, stale: stale)));
  }
}

/// Deposits in «Финансы»: a refund to make is the dispatcher's move; returned or settled is done.
Tone staffDepositTone(String? s) => switch (s) {
      'to_refund' => Tone.you,
      'pending' || 'confirmed' => Tone.moving,
      'refunded' || 'settled' => Tone.done,
      'rejected' => Tone.problem,
      _ => Tone.neutral, // forfeited, unknown
    };

/// Payouts: to pay is the dispatcher's move, paid / settled is done.
Tone staffPayoutTone(String? s) => s == 'paid' || s == 'settled' ? Tone.done : Tone.you;
