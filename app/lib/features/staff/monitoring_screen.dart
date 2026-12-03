import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/format.dart';
import '../../core/labels.dart';
import '../../core/supa.dart';
import '../../core/widgets.dart';
import '../common/trip_widgets.dart';
import '../../core/theme.dart';

final activeTripsProvider = FutureProvider.autoDispose<List<Json>>((ref) async {
  return rows(await sb
      .from('v_trips')
      .select()
      .inFilter('status', ['to_loading', 'at_loading', 'in_transit', 'arrived', 'unloaded', 'disputed'])
      .order('last_point_at', ascending: false));
});

bool isStale(Json t) {
  final last = parseTs(t['last_point_at']) ?? parseTs(t['updated_at']);
  return const {'to_loading', 'at_loading', 'in_transit', 'arrived'}.contains(t['status']) &&
      (last == null || DateTime.now().difference(last) > const Duration(hours: 2));
}

/// A-10: all active trips on one map, "no data > 2 h" highlighted.
class StaffMonitoringScreen extends ConsumerStatefulWidget {
  const StaffMonitoringScreen({super.key});

  @override
  ConsumerState<StaffMonitoringScreen> createState() => _StaffMonitoringScreenState();
}

class _StaffMonitoringScreenState extends ConsumerState<StaffMonitoringScreen> {
  RealtimeChannel? _channel;
  final _map = MapController();

  @override
  void initState() {
    super.initState();
    _channel = sb
        .channel('monitoring')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'trips',
          callback: (_) => ref.invalidate(activeTripsProvider),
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
    final wide = MediaQuery.sizeOf(context).width >= 1000;
    return AsyncBody(
      value: ref.watch(activeTripsProvider),
      onRetry: () => ref.invalidate(activeTripsProvider),
      data: (trips) {
        final located = trips.where((t) => t['last_lat'] != null).toList();
        final pts = [for (final t in located) LatLng((t['last_lat'] as num).toDouble(), (t['last_lon'] as num).toDouble())];
        final map = FlutterMap(
          mapController: _map,
          options: MapOptions(
            initialCenter: pts.isNotEmpty ? pts.first : const LatLng(41.0, 64.0),
            initialZoom: 5,
            initialCameraFit: pts.length > 1
                ? CameraFit.bounds(bounds: LatLngBounds.fromPoints(pts), padding: const EdgeInsets.all(48), maxZoom: mapFitMaxZoom)
                : null,
          ),
          children: [
            tileLayer(),
            MarkerLayer(markers: [
              for (final t in located)
                Marker(
                  point: LatLng((t['last_lat'] as num).toDouble(), (t['last_lon'] as num).toDouble()),
                  width: 140,
                  height: 58,
                  child: GestureDetector(
                    onTap: () => context.go('/staff/trips/${t['id']}'),
                    child: truckMarker(isStale(t) ? Kvin.danger : statusColor(t['status'] as String?),
                        label: '${t['tractor_plate'] ?? ''} · №${t['order_number']}'),
                  ),
                ),
            ]),
            const MapAttribution(),
          ],
        );
        final list = ListView.separated(
          itemCount: trips.length,
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemBuilder: (c, i) {
            final t = trips[i];
            final stale = isStale(t);
            return ListTile(
              dense: true,
              leading: Icon(stale ? Icons.gps_off : Icons.local_shipping,
                  color: stale ? Kvin.danger : statusColor(t['status'] as String?)),
              title: Text('${t['tractor_plate'] ?? ''} · №${t['order_number']} · ${t['driver_name'] ?? ''}'),
              subtitle: Text([tripStatusLabel(l, t['status'] as String?), ?updatedLine(l, parseTs(t['last_point_at']))].join(' · ')),
              trailing: stale ? StatusChip(l.staleBadge, Kvin.danger) : null,
              onTap: () {
                if (t['last_lat'] != null) {
                  _map.move(LatLng((t['last_lat'] as num).toDouble(), (t['last_lon'] as num).toDouble()), 9);
                } else {
                  context.go('/staff/trips/${t['id']}');
                }
              },
              onLongPress: () => context.go('/staff/trips/${t['id']}'),
            );
          },
        );
        if (trips.isEmpty) return EmptyState(l.noData, icon: Icons.map_outlined);
        return wide
            ? Row(children: [
                Expanded(flex: 3, child: map),
                const VerticalDivider(width: 1),
                SizedBox(width: 380, child: list),
              ])
            : Column(children: [Expanded(flex: 3, child: map), Expanded(flex: 2, child: list)]);
      },
    );
  }
}
