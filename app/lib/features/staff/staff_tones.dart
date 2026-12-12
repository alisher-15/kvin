import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/labels.dart';
import '../../core/session.dart';
import '../../core/supa.dart';
import '../../core/widgets.dart';

/// G-1 for the dispatcher: the colour says whose move it is. Built on the shared
/// [orderTone] / [tripTone] / [bookingTone] (core/labels.dart) plus what only the staff lists know:
/// a receipt waiting for review, a dispute to close or a driver who refused is the dispatcher's
/// move (gold); a trip without GPS for `stale_after_minutes` is a problem (red).

/// Minutes without GPS after which a moving trip counts as «нет связи» (setting, default 120).
final staleMinutesProvider = Provider<int>((ref) {
  final v = ref.watch(settingsProvider).value?['stale_after_minutes'];
  return (v is num ? v : num.tryParse('$v'))?.toInt() ?? 120;
});

const _gpsStatuses = {'to_loading', 'at_loading', 'in_transit', 'arrived'};

/// `v_trips.stale` when the view has it; otherwise the last point is older than [minutes].
bool tripIsStale(Json t, int minutes) {
  if (!_gpsStatuses.contains(t['status'])) return false;
  final flag = t['stale'];
  if (flag is bool) return flag;
  // A row without position data (e.g. a booking's trip status) can't tell — don't cry wolf.
  if (!t.containsKey('last_point_at')) return false;
  final last = parseTs(t['last_point_at']) ?? parseTs(t['updated_at']);
  return last == null || DateTime.now().difference(last) > Duration(minutes: minutes);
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
    final stale = tripIsStale(trip, ref.watch(staleMinutesProvider));
    final s = trip['status'] as String?;
    return StatusChip(stale ? '${tripStatusLabel(context.l, s)} · ${context.l.staleBadge}' : tripStatusLabel(context.l, s),
        toneColor(staffTripTone(trip, stale: stale)));
  }
}
