import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/session.dart';
import '../../core/supa.dart';

class DriverState {
  DriverState(this.profile, this.truck, this.types, this.docs);
  final Json profile;
  final Json? truck;
  final List<Json> types;
  final List<Json> docs;

  String get verification => profile['verification_status'] as String;
  bool get verified => verification == 'verified';
  bool get termsAccepted => profile['offer_accepted_at'] != null;
  Json? docFor(String typeId) => docs.where((d) => d['type_id'] == typeId).firstOrNull;
}

final driverStateProvider = FutureProvider.autoDispose<DriverState>((ref) async {
  final uid = ref.watch(sessionProvider)!.user.id;
  final results = await Future.wait([
    sb.from('driver_profiles').select().eq('driver_id', uid).single(),
    sb.from('trucks').select().eq('driver_id', uid).maybeSingle(),
    sb.from('document_types').select().eq('active', true).order('sort', ascending: true),
    sb.from('driver_documents').select().eq('driver_id', uid),
  ]);
  return DriverState(results[0] as Json, results[1] as Json?, rows(results[2]), rows(results[3]));
});

final feedProvider = FutureProvider.autoDispose<List<Json>>((ref) async => rows(await rpc('orders_feed')));

final myBookingsProvider = FutureProvider.autoDispose<List<Json>>((ref) async => rows(await rpc('driver_my_bookings')));

/// Realtime: own bookings changed (confirmed, offer from reserve...).
final myBookingsChangesProvider = StreamProvider.autoDispose<List<Json>>((ref) {
  final uid = ref.watch(sessionProvider)?.user.id;
  if (uid == null) return const Stream.empty();
  return sb.from('bookings').stream(primaryKey: ['id']).eq('driver_id', uid);
});

const activeBookingStatuses = {'hold', 'on_review', 'confirmed', 'reserve', 'reserve_offered'};
