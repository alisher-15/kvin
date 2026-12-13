import 'dart:math' as math;

import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/format.dart';
import '../../core/labels.dart';
import '../../core/supa.dart';
import '../../core/theme.dart';
import '../../core/throttle.dart';
import '../../core/widgets.dart';
import '../common/route_widgets.dart' show CodeBadge, countryDir, fmtClock, fmtHours, whereNowLine;
import '../common/trip_widgets.dart';
import 'staff_shell.dart';
import 'staff_tones.dart';

final activeTripsProvider = FutureProvider.autoDispose<List<Json>>((ref) async {
  return rows(
    await sb
        .from('v_trips')
        .select()
        .inFilter('status', ['to_loading', 'at_loading', 'in_transit', 'arrived', 'unloaded', 'disputed'])
        .order('last_point_at', ascending: false),
  );
});

/// T-3 / A-5: open border crossings of active trips (`staff_border_now`): trip, order, plate, driver,
/// checkpoint, since when, hours and the checkpoint's usual hours.
final borderNowProvider = FutureProvider.autoDispose<List<Json>>((ref) async {
  final data = await rpc('staff_border_now');
  return [
    for (final r in (data as List? ?? const []))
      if (r is Map) r.cast<String, dynamic>(),
  ];
});

/// Client names for search and the client filter (v_trips carries only client_id).
final _clientNamesProvider = FutureProvider.autoDispose<Map<String, String>>((ref) async {
  final list = rows(await sb.from('clients').select('id, company_name'));
  return {for (final c in list) c['id'] as String: '${c['company_name'] ?? ''}'};
});

double? borderHours(Json r) {
  final h = asNum(r['hours'])?.toDouble();
  if (h != null) return h;
  final since = parseTs(r['arrived_at'] ?? r['since']);
  return since == null ? null : DateTime.now().difference(since).inMinutes / 60;
}

/// Longer than usual at the checkpoint: 1.5× its average, or 12 h when there is no history yet.
bool borderTooLong(Json r) {
  final h = borderHours(r);
  if (h == null) return false;
  final avg = asNum(r['avg_hours'])?.toDouble();
  return h > (avg == null || avg <= 0 ? 12 : math.max(avg * 1.5, avg + 2));
}

String _cpName(Json r, String lang) => locName(r['checkpoint_name'] ?? r['name'], lang);

const _statuses = ['to_loading', 'at_loading', 'in_transit', 'arrived', 'unloaded', 'disputed'];

/// A-4, A-10, T-3: active trips on one map and in a list — search, filters, problems first,
/// grouped markers when zoomed out, and «По КПП»: who is standing at which border and for how long.
class StaffMonitoringScreen extends ConsumerStatefulWidget {
  const StaffMonitoringScreen({super.key, this.byCheckpoint = false});
  final bool byCheckpoint;

  @override
  ConsumerState<StaffMonitoringScreen> createState() => _StaffMonitoringScreenState();
}

class _StaffMonitoringScreenState extends ConsumerState<StaffMonitoringScreen> {
  RealtimeChannel? _channel;
  // M3b: every GPS batch of every truck updates its trip row; refetch v_trips and staff_border_now
  // at most every 20 s. The refresh button and retry stay immediate.
  late final _throttle = RefreshThrottle(_refetch);
  final _map = MapController();
  final _search = TextEditingController();
  late bool _byCheckpoint = widget.byCheckpoint;
  bool _problemsFirst = true;
  bool _noData = false;
  String? _client;
  String? _order;
  String? _status;
  double _zoom = 5;

  @override
  void initState() {
    super.initState();
    _channel = sb
        .channel('monitoring')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'trips',
          callback: (_) => _throttle(),
        )
        .subscribe();
  }

  void _refetch() {
    if (!mounted) return;
    ref.invalidate(activeTripsProvider);
    ref.invalidate(borderNowProvider);
  }

  @override
  void didUpdateWidget(StaffMonitoringScreen old) {
    super.didUpdateWidget(old);
    if (old.byCheckpoint != widget.byCheckpoint) _byCheckpoint = widget.byCheckpoint;
  }

  @override
  void dispose() {
    if (_channel != null) sb.removeChannel(_channel!);
    _throttle.dispose();
    _search.dispose();
    super.dispose();
  }

  bool get _filtered => _search.text.isNotEmpty || _noData || _client != null || _order != null || _status != null;

  void _clear() => setState(() {
    _search.clear();
    _noData = false;
    _client = _order = _status = null;
  });

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final lang = context.lang;
    final staleH = ref.watch(staleHoursProvider);
    final clients = ref.watch(_clientNamesProvider).value ?? const {};
    final borders = ref.watch(borderNowProvider);
    final borderByTrip = {for (final r in borders.value ?? const <Json>[]) '${r['trip_id']}': r};
    final wide = MediaQuery.sizeOf(context).width >= 1000;

    return AsyncBody(
      value: ref.watch(activeTripsProvider),
      onRetry: _throttle.now,
      data: (all) {
        // Problem rank: no signal, then a dispute to close, then too long at a border.
        int rank(Json t) {
          if (tripIsStale(t, staleH)) return 0;
          if (t['status'] == 'disputed') return 1;
          final b = borderByTrip['${t['id']}'];
          if (b != null && borderTooLong(b)) return 2;
          return 3;
        }

        final q = _search.text.trim().toLowerCase();
        final trips = all.where((t) {
          if (_noData && !tripIsStale(t, staleH)) return false;
          if (_client != null && t['client_id'] != _client) return false;
          if (_order != null && t['order_id'] != _order) return false;
          if (_status != null && t['status'] != _status) return false;
          if (q.isEmpty) return true;
          final hay = [
            t['tractor_plate'],
            t['trailer_plate'],
            t['driver_name'],
            '${t['order_number']}',
            '№${t['order_number']}',
            clients[t['client_id']],
          ].whereType<String>().join(' ').toLowerCase().replaceAll(' ', '');
          return hay.contains(q.replaceAll(' ', ''));
        }).toList();
        if (_problemsFirst) {
          final idx = {for (var i = 0; i < trips.length; i++) trips[i]['id']: i};
          trips.sort((a, b) {
            final r = rank(a).compareTo(rank(b));
            return r != 0 ? r : idx[a['id']]!.compareTo(idx[b['id']]!);
          });
        }

        final filters = _FilterBar(
          search: _search,
          onSearch: () => setState(() {}),
          children: [
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: false, icon: const Icon(Icons.map_outlined, size: 18), label: Text(l.onMap)),
                ButtonSegment(
                  value: true,
                  icon: const Icon(Icons.flag_outlined, size: 18),
                  label: Text(l.byCheckpoint),
                ),
              ],
              selected: {_byCheckpoint},
              onSelectionChanged: (v) => setState(() => _byCheckpoint = v.first),
            ),
            if (!_byCheckpoint) ...[
              FilterChip(
                label: Text(l.sortProblemsFirst),
                selected: _problemsFirst,
                onSelected: (v) => setState(() => _problemsFirst = v),
              ),
              FilterChip(
                avatar: const Icon(Icons.gps_off, size: 16),
                label: Text(l.staleBadge),
                selected: _noData,
                onSelected: (v) => setState(() => _noData = v),
              ),
              _MenuChip<String>(
                label: l.client,
                value: _client == null ? null : clients[_client],
                options: {
                  for (final id in {for (final t in all) t['client_id']}.whereType<String>()) id: clients[id] ?? '—',
                },
                onSelected: (v) => setState(() => _client = v),
              ),
              _MenuChip<String>(
                label: l.orders,
                value: _order == null
                    ? null
                    : '№${all.firstWhere((t) => t['order_id'] == _order, orElse: () => {})['order_number'] ?? ''}',
                options: {for (final t in all) t['order_id'] as String: '№${t['order_number']}'},
                onSelected: (v) => setState(() => _order = v),
              ),
              _MenuChip<String>(
                label: l.status,
                value: _status == null ? null : tripStatusLabel(l, _status),
                options: {for (final s in _statuses) s: tripStatusLabel(l, s)},
                onSelected: (v) => setState(() => _status = v),
              ),
              if (_filtered) TextButton(onPressed: _clear, child: Text(l.clearFilters)),
            ],
            IconButton(tooltip: l.refresh, icon: const Icon(Icons.refresh), onPressed: _throttle.now),
          ],
        );

        if (_byCheckpoint) {
          return Column(
            children: [
              filters,
              const Divider(height: 1),
              Expanded(
                child: _BordersView(value: borders, query: q),
              ),
            ],
          );
        }
        if (all.isEmpty) return EmptyState(l.noData, icon: Icons.map_outlined);

        final list = trips.isEmpty
            ? ListView(
                children: [
                  EmptyState(l.noTripsMatch, icon: Icons.search_off),
                  if (_filtered)
                    Center(
                      child: TextButton(onPressed: _clear, child: Text(l.clearFilters)),
                    ),
                ],
              )
            : ListView.separated(
                itemCount: trips.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (c, i) {
                  final t = trips[i];
                  final stale = tripIsStale(t, staleH);
                  final b = borderByTrip['${t['id']}'];
                  final long = b != null && borderTooLong(b);
                  final color = toneColor(staffTripTone(t, stale: stale));
                  return RowTile(
                    dense: true,
                    leading: Icon(
                      stale ? Icons.gps_off : (b != null ? Icons.flag : Icons.local_shipping),
                      color: color,
                    ),
                    title: Text('${t['tractor_plate'] ?? ''} · №${t['order_number']} · ${t['driver_name'] ?? ''}'),
                    subtitle: Text(
                      [
                        tripStatusLabel(l, t['status'] as String?),
                        if (clients[t['client_id']] case final c? when c.isNotEmpty) c,
                        if (b != null)
                          '${_cpName(b, lang)}: ${l.hoursAtCheckpoint(fmtHours(l, borderHours(b), lang))}'
                        else
                          ?(whereNowLine(l, lang, t) ?? updatedLine(l, parseTs(t['last_point_at']))),
                      ].join(' · '),
                    ),
                    trailing: stale
                        ? StatusChip(l.staleBadge, Kvin.danger)
                        : long
                        ? StatusChip(l.longAtBorder, Kvin.danger)
                        : t['status'] == 'disputed'
                        ? StatusChip(tripStatusLabel(l, 'disputed'), toneColor(Tone.you))
                        : null,
                    onTap: () {
                      if (t['last_lat'] != null) {
                        _map.move(LatLng((t['last_lat'] as num).toDouble(), (t['last_lon'] as num).toDouble()), 10);
                      } else {
                        context.go('/staff/trips/${t['id']}');
                      }
                    },
                    onLongPress: () => context.go('/staff/trips/${t['id']}'),
                  );
                },
              );
        final map = _TripsMap(
          controller: _map,
          trips: trips,
          allForFit: all,
          zoom: _zoom,
          staleHours: staleH,
          onZoom: (z) {
            // Re-cluster on half-zoom steps only (pinch emits dozens of events per second).
            // Deferred: the map may report its first camera while it is being laid out.
            if ((z * 2).round() == (_zoom * 2).round()) return;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) setState(() => _zoom = z);
            });
          },
        );
        return Column(
          children: [
            filters,
            const Divider(height: 1),
            Expanded(
              child: wide
                  ? Row(
                      children: [
                        Expanded(flex: 3, child: map),
                        const VerticalDivider(width: 1),
                        SizedBox(width: 400, child: list),
                      ],
                    )
                  : Column(
                      children: [
                        Expanded(flex: 3, child: map),
                        Expanded(flex: 2, child: list),
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({required this.search, required this.onSearch, required this.children});
  final TextEditingController search;
  final VoidCallback onSearch;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: 300,
            child: TextField(
              controller: search,
              onChanged: (_) => onSearch(),
              decoration: InputDecoration(
                isDense: true,
                prefixIcon: const Icon(Icons.search, size: 20),
                hintText: l.searchTripsHint,
                suffixIcon: search.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () {
                          search.clear();
                          onSearch();
                        },
                      ),
              ),
            ),
          ),
          ...children,
        ],
      ),
    );
  }
}

/// A filter as a chip: «Клиент» → menu of values; selected shows the value and a clear «×».
class _MenuChip<T> extends StatelessWidget {
  const _MenuChip({required this.label, required this.value, required this.options, required this.onSelected});
  final String label;
  final String? value;
  final Map<T, String> options;
  final ValueChanged<T?> onSelected;

  @override
  Widget build(BuildContext context) {
    final sorted = options.entries.toList()..sort((a, b) => a.value.compareTo(b.value));
    return PopupMenuButton<T>(
      tooltip: label,
      onSelected: onSelected,
      itemBuilder: (_) => [for (final e in sorted) PopupMenuItem(value: e.key, child: Text(e.value))],
      child: InputChip(
        label: Text(value == null ? label : '$label: $value'),
        selected: value != null,
        showCheckmark: false,
        onDeleted: value == null ? null : () => onSelected(null),
        deleteIcon: const Icon(Icons.close, size: 16),
        avatar: value == null ? const Icon(Icons.arrow_drop_down, size: 18) : null,
      ),
    );
  }
}

/// Markers with simple grid clustering in screen space: trucks closer than ~56 px at the current zoom
/// become one bubble with a count (tap zooms in). Labels appear only from zoom 8.
class _TripsMap extends StatelessWidget {
  const _TripsMap({
    required this.controller,
    required this.trips,
    required this.allForFit,
    required this.zoom,
    required this.staleHours,
    required this.onZoom,
  });
  final MapController controller;
  final List<Json> trips;
  final List<Json> allForFit;
  final double zoom;
  final double staleHours;
  final ValueChanged<double> onZoom;

  static const _cell = 56.0;
  static const _labelZoom = 8.0;

  static LatLng _pt(Json t) => LatLng((t['last_lat'] as num).toDouble(), (t['last_lon'] as num).toDouble());

  @override
  Widget build(BuildContext context) {
    final located = trips.where((t) => t['last_lat'] != null && t['last_lon'] != null).toList();
    final fitPts = [
      for (final t in allForFit)
        if (t['last_lat'] != null && t['last_lon'] != null) _pt(t),
    ];
    // Spherical-mercator pixels at the current zoom (same as the map's CRS), bucketed into cells.
    final scale = 256 * math.pow(2, zoom).toDouble();
    Offset px(LatLng p) {
      final x = (p.longitude + 180) / 360 * scale;
      final s = math.sin(p.latitude.clamp(-85.0, 85.0) * math.pi / 180);
      final y = (0.5 - math.log((1 + s) / (1 - s)) / (4 * math.pi)) * scale;
      return Offset(x, y);
    }

    final cells = <(int, int), List<Json>>{};
    for (final t in located) {
      final o = px(_pt(t));
      cells.putIfAbsent(((o.dx / _cell).floor(), (o.dy / _cell).floor()), () => []).add(t);
    }
    final showLabels = zoom >= _labelZoom;
    Color colorOf(Json t) => toneColor(staffTripTone(t, stale: tripIsStale(t, staleHours)));

    final markers = <Marker>[];
    for (final group in cells.values) {
      if (group.length == 1 || zoom >= 11) {
        for (final t in group) {
          markers.add(
            Marker(
              point: _pt(t),
              width: showLabels ? 150 : 40,
              height: showLabels ? 58 : 40,
              child: GestureDetector(
                onTap: () => context.go('/staff/trips/${t['id']}'),
                child: Tooltip(
                  message: '${t['tractor_plate'] ?? ''} · №${t['order_number']}',
                  child: truckMarker(
                    colorOf(t),
                    label: showLabels ? '${t['tractor_plate'] ?? ''} · №${t['order_number']}' : null,
                  ),
                ),
              ),
            ),
          );
        }
        continue;
      }
      final pts = [for (final t in group) _pt(t)];
      final center = LatLng(
        pts.map((p) => p.latitude).reduce((a, b) => a + b) / pts.length,
        pts.map((p) => p.longitude).reduce((a, b) => a + b) / pts.length,
      );
      // The bubble takes the most urgent tone inside it.
      final tones = [for (final t in group) staffTripTone(t, stale: tripIsStale(t, staleHours))];
      final tone = tones.contains(Tone.problem)
          ? Tone.problem
          : tones.contains(Tone.you)
          ? Tone.you
          : Tone.moving;
      markers.add(
        Marker(
          point: center,
          width: 48,
          height: 48,
          child: GestureDetector(
            onTap: () => controller.fitCamera(
              CameraFit.bounds(
                bounds: LatLngBounds.fromPoints(pts),
                padding: const EdgeInsets.all(64),
                maxZoom: mapFitMaxZoom,
              ),
            ),
            child: _ClusterBubble(count: group.length, color: toneColor(tone)),
          ),
        ),
      );
    }

    return FlutterMap(
      mapController: controller,
      options: MapOptions(
        initialCenter: fitPts.isNotEmpty ? fitPts.first : const LatLng(41.0, 64.0),
        initialZoom: 5,
        initialCameraFit: fitPts.length > 1
            ? CameraFit.bounds(
                bounds: LatLngBounds.fromPoints(fitPts),
                padding: const EdgeInsets.all(48),
                maxZoom: mapFitMaxZoom,
              )
            : null,
        onMapReady: () => onZoom(controller.camera.zoom),
        onPositionChanged: (camera, _) => onZoom(camera.zoom),
      ),
      children: [
        tileLayer(),
        MarkerLayer(markers: markers),
        const MapAttribution(),
      ],
    );
  }
}

class _ClusterBubble extends StatelessWidget {
  const _ClusterBubble({required this.count, required this.color});
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: Kvin.black,
      shape: BoxShape.circle,
      border: Border.all(color: color, width: 2),
      boxShadow: [BoxShadow(color: color.withValues(alpha: 0.4), blurRadius: 12)],
    ),
    child: Text(
      '$count',
      style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 15, fontFeatures: Kvin.tabular),
    ),
  );
}

/// T-3: open crossings grouped by checkpoint, longest first; each row shows hours against the usual.
class _BordersView extends StatelessWidget {
  const _BordersView({required this.value, required this.query});
  final AsyncValue<List<Json>> value;
  final String query;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final lang = context.lang;
    return AsyncBody(
      value: value,
      data: (all) {
        final list = query.isEmpty
            ? all
            : all
                  .where(
                    (r) => [
                      r['tractor_plate'],
                      r['plate'],
                      r['driver_name'],
                      '${r['order_number']}',
                      _cpName(r, lang),
                    ].whereType<String>().join(' ').toLowerCase().contains(query),
                  )
                  .toList();
        if (list.isEmpty) return EmptyState(all.isEmpty ? l.nobodyAtBorder : l.noTripsMatch, icon: Icons.flag_outlined);
        final groups = <String, List<Json>>{};
        for (final r in list) {
          groups.putIfAbsent('${r['checkpoint_id'] ?? _cpName(r, lang)}', () => []).add(r);
        }
        for (final g in groups.values) {
          g.sort((a, b) => (borderHours(b) ?? 0).compareTo(borderHours(a) ?? 0));
        }
        final ordered = groups.values.toList()
          ..sort((a, b) => (borderHours(b.first) ?? 0).compareTo(borderHours(a.first) ?? 0));
        return StaffPage(
          maxWidth: 960,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 40),
            children: [
              for (final g in ordered)
                SectionCard(
                  title: '${_cpName(g.first, lang)} · ${g.length}',
                  actions: [
                    if (g.first['country_a'] != null)
                      CodeBadge(countryDir(g.first['country_a'] as String?, g.first['country_b'] as String?)),
                    if (asNum(g.first['avg_hours']) != null) ...[
                      const SizedBox(width: 8),
                      Text(
                        l.usuallyHours(fmtHours(l, asNum(g.first['avg_hours']), lang)),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Kvin.textSecondary),
                      ),
                    ],
                  ],
                  child: Column(
                    children: [
                      for (final r in g)
                        RowTile(
                          dense: true,
                          leading: PlateBadge('${r['tractor_plate'] ?? r['plate'] ?? ''}'),
                          title: Text('№${r['order_number'] ?? ''} · ${r['driver_name'] ?? ''}'),
                          subtitle: Text(
                            l.sinceTime(fmtClock(parseTs(r['arrived_at'] ?? r['since']) ?? DateTime.now(), lang)),
                          ),
                          trailing: Text(
                            fmtHours(l, borderHours(r), lang),
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              color: borderTooLong(r) ? Kvin.danger : Kvin.text,
                              fontFeatures: Kvin.tabular,
                            ),
                          ),
                          onTap: () => context.go('/staff/trips/${r['trip_id']}'),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
