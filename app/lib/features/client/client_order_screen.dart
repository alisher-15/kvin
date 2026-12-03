import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/cargo.dart';
import '../../core/format.dart';
import '../../core/labels.dart';
import '../../core/supa.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../common/trip_widgets.dart';

final orderTripsProvider = FutureProvider.autoDispose.family<List<Json>, String>((ref, orderId) async {
  return rows(await sb.from('v_trips').select().eq('order_id', orderId).neq('status', 'cancelled').order('queue_no'));
});

final orderRowProvider = FutureProvider.autoDispose.family<Json?, String>((ref, id) async {
  return await sb.from('v_orders').select().eq('id', id).maybeSingle();
});

/// C-3: all car carriers of the order on a live map.
class ClientOrderScreen extends ConsumerStatefulWidget {
  const ClientOrderScreen({super.key, required this.orderId});
  final String orderId;

  @override
  ConsumerState<ClientOrderScreen> createState() => _ClientOrderScreenState();
}

class _ClientOrderScreenState extends ConsumerState<ClientOrderScreen> {
  RealtimeChannel? _channel;

  @override
  void initState() {
    super.initState();
    // Realtime: every GPS batch updates trips.last_* -> refresh markers.
    _channel = sb
        .channel('order-${widget.orderId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'trips',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'order_id', value: widget.orderId),
          callback: (_) => ref.invalidate(orderTripsProvider(widget.orderId)),
        )
        .subscribe();
  }

  @override
  void dispose() {
    if (_channel != null) sb.removeChannel(_channel!);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final lang = context.lang;
    final order = ref.watch(orderRowProvider(widget.orderId)).value;
    final trips = ref.watch(orderTripsProvider(widget.orderId));
    return Scaffold(
      appBar: AppBar(title: Text(l.orderTitle('${order?['number'] ?? ''}'))),
      body: AsyncBody(
        value: trips,
        onRetry: () => ref.invalidate(orderTripsProvider(widget.orderId)),
        data: (list) {
          final withPos = list.where((t) => t['last_lat'] != null).toList();
          final points = [
            for (final t in withPos) LatLng((t['last_lat'] as num).toDouble(), (t['last_lon'] as num).toDouble())
          ];
          return Column(children: [
            SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.42,
              child: points.isEmpty
                  ? Center(child: Text(l.noPosition))
                  : FlutterMap(
                      key: ValueKey('order-map-${points.length}'),
                      options: MapOptions(
                        initialCenter: points.first,
                        initialZoom: 6,
                        initialCameraFit: points.length > 1
                            ? CameraFit.bounds(bounds: LatLngBounds.fromPoints(points), padding: const EdgeInsets.all(48), maxZoom: mapFitMaxZoom)
                            : null,
                      ),
                      children: [
                        tileLayer(),
                        MarkerLayer(markers: [
                          for (final t in withPos)
                            Marker(
                              point: LatLng((t['last_lat'] as num).toDouble(), (t['last_lon'] as num).toDouble()),
                              width: 120,
                              height: 58,
                              child: GestureDetector(
                                onTap: () => context.push('/client/trip/${t['id']}'),
                                child: truckMarker(statusColor(t['status'] as String?),
                                    label: t['tractor_plate'] as String?),
                              ),
                            ),
                        ]),
                        const MapAttribution(),
                      ],
                    ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => ref.refresh(orderTripsProvider(widget.orderId).future),
                child: ListView(children: [
                  if (order != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                      child: Text(
                        '${locName(order['origin_name'], lang)} ${context.arrow} ${locName(order['destination_name'], lang)} · '
                        '${fmtDateTime(parseTs(order['loading_at']), lang)}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  if (order != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: Text([
                        cargoLine(l, order, lang),
                        l.progressTrucks('${order['trips_moving'] ?? 0}', '${order['trips_count']}'),
                        if (isGeneral(order))
                          l.progressQty(fmtNum(asNum(order['qty_moving']) ?? 0, lang),
                              fmtQty(l, orderQuantity(order), order['unit'] as String?, lang)),
                      ].join(' · ')),
                    ),
                  if (list.isEmpty) EmptyState(l.noData),
                  for (final t in list)
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      leading: CircleAvatar(
                        backgroundColor: Kvin.surfaceHighest,
                        foregroundColor: Kvin.goldLight,
                        child: Text('${t['queue_no'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      ),
                      title: Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                        if (t['tractor_plate'] != null) PlateBadge(t['tractor_plate'] as String),
                        Text('${t['driver_name'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w600)),
                      ]),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text('${tripLoadLine(l, t, lang)} · ${l.updatedAgo(ago(l, parseTs(t['last_point_at'])))}'),
                      ),
                      trailing: t['status'] == 'unloaded'
                          ? StatusChip(l.waitingAcceptance, statusColor('unloaded'))
                          : TripStatusChip(t['status'] as String?),
                      onTap: () => context.push('/client/trip/${t['id']}'),
                    ),
                ]),
              ),
            ),
          ]);
        },
      ),
    );
  }
}
