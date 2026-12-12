import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/supa.dart';
import 'route_widgets.dart';

/// Trip row from v_trips (RLS: driver/own, client/own orders, staff/all).
final tripProvider = FutureProvider.autoDispose.family<Json?, String>((ref, id) async {
  return await sb.from('v_trips').select().eq('id', id).maybeSingle();
});

final tripEventsProvider = FutureProvider.autoDispose.family<List<Json>, String>((ref, id) async {
  return rows(await sb.from('trip_events').select().eq('trip_id', id).order('at').order('id'));
});

final tripMediaProvider = FutureProvider.autoDispose.family<List<Json>, String>((ref, id) async {
  return rows(await sb.from('trip_media').select().eq('trip_id', id).order('recorded_at'));
});

final tripCarsProvider = FutureProvider.autoDispose.family<List<Json>, String>((ref, id) async {
  return rows(await sb.from('cars').select('*, car_documents(*)').eq('trip_id', id).order('seq'));
});

final tripTrackProvider = FutureProvider.autoDispose.family<List<List<dynamic>>, String>((ref, id) async {
  final data = await rpc('trip_track', {'p_trip': id, 'p_max_points': 1500});
  return (data as List).cast<List<dynamic>>();
});

void invalidateTrip(WidgetRef ref, String id) {
  ref.invalidate(tripProvider(id));
  ref.invalidate(tripEventsProvider(id));
  ref.invalidate(tripMediaProvider(id));
  ref.invalidate(tripCarsProvider(id));
  ref.invalidate(tripTrackProvider(id));
  ref.invalidate(tripRouteProvider(id));
}
