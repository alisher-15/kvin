import 'package:flutter/services.dart';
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
import '../../core/throttle.dart';
import '../../core/widgets.dart';
import '../common/route_widgets.dart';
import '../common/trip_widgets.dart';

final orderTripsProvider = FutureProvider.autoDispose.family<List<Json>, String>((ref, orderId) async {
  return rows(await sb.from('v_trips').select().eq('order_id', orderId).neq('status', 'cancelled').order('queue_no'));
});

final orderRowProvider = FutureProvider.autoDispose.family<Json?, String>((ref, id) async {
  return await sb.from('v_orders').select().eq('id', id).maybeSingle();
});

/// C-3 / K-3: the whole convoy of an order on the route map and the metro scheme.
class ClientOrderScreen extends ConsumerStatefulWidget {
  const ClientOrderScreen({super.key, required this.orderId, this.embedded = false});
  final String orderId;

  /// Shown inside the wide client home (K-6): no own app bar back button.
  final bool embedded;

  @override
  ConsumerState<ClientOrderScreen> createState() => _ClientOrderScreenState();
}

class _ClientOrderScreenState extends ConsumerState<ClientOrderScreen> {
  RealtimeChannel? _channel;
  // M3b: a convoy sends GPS batches all the time; refetch the order, trucks and route (order_route)
  // at most every 20 s. Pull to refresh and retry stay immediate.
  late final _throttle = RefreshThrottle(_invalidate);

  @override
  void initState() {
    super.initState();
    _subscribe();
  }

  @override
  void didUpdateWidget(ClientOrderScreen old) {
    super.didUpdateWidget(old);
    if (old.orderId != widget.orderId) {
      if (_channel != null) sb.removeChannel(_channel!);
      _throttle.dispose();
      _subscribe();
    }
  }

  void _subscribe() {
    // Realtime: every GPS batch updates trips.last_* -> refresh markers and the scheme.
    _channel = sb
        .channel('order-${widget.orderId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'trips',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'order_id', value: widget.orderId),
          callback: (_) => _throttle(),
        )
        .subscribe();
  }

  void _invalidate() {
    if (!mounted) return;
    ref.invalidate(orderTripsProvider(widget.orderId));
    ref.invalidate(orderRouteProvider(widget.orderId));
    ref.invalidate(orderRowProvider(widget.orderId));
  }

  @override
  void dispose() {
    if (_channel != null) sb.removeChannel(_channel!);
    _throttle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final order = ref.watch(orderRowProvider(widget.orderId)).value;
    final trips = ref.watch(orderTripsProvider(widget.orderId));
    final route = ref.watch(orderRouteProvider(widget.orderId)).value;
    final wide = !widget.embedded && MediaQuery.sizeOf(context).width >= 1000;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !widget.embedded,
        title: Text(l.orderTitle('${order?['number'] ?? ''}')),
        actions: [
          if (order != null && order['status'] != 'cancelled')
            IconButton(
              tooltip: l.trkShareLink,
              icon: const Icon(Icons.ios_share),
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                builder: (_) => _ShareSheet(orderId: widget.orderId),
              ),
            ),
        ],
      ),
      body: AsyncBody(
        value: trips,
        onRetry: _throttle.now,
        data: (list) {
          final map = route != null
              ? RouteMap(
                  route: route,
                  height: wide ? 600 : 300,
                  trackTripIds: [
                    for (final t in list)
                      if (t['last_lat'] != null) t['id'] as String,
                  ],
                  onTruckTap: (id) => context.push('/client/trip/$id'),
                )
              : _MarkersMap(trips: list, height: wide ? 600 : 300);
          final cards = <Widget>[
            if (!wide) Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 6), child: map),
            if (order != null) _OrderHeader(order: order, route: route),
            if (list.isEmpty && order != null && orderClientStage(order) == 'cancelled')
              const SizedBox.shrink()
            else if (list.isEmpty)
              SectionCard(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(l.trkNoTrucksYet, style: const TextStyle(color: Kvin.textSecondary)),
                      ),
                    ],
                  ),
                ),
              )
            else
              SectionCard(
                title: l.trucks,
                child: Column(
                  children: [
                    for (var i = 0; i < list.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      _TruckRow(trip: list[i], truck: _truckOf(route, list[i]['id'] as String)),
                    ],
                  ],
                ),
              ),
          ];
          return RefreshIndicator(
            onRefresh: () async => _throttle.now(),
            child: wide
                ? MaxWidth(
                    maxWidth: 1600,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 5,
                          child: ListView(padding: const EdgeInsets.only(top: 6, bottom: 32), children: cards),
                        ),
                        Expanded(
                          flex: 6,
                          child: Padding(padding: const EdgeInsetsDirectional.fromSTEB(4, 12, 16, 16), child: map),
                        ),
                      ],
                    ),
                  )
                : MaxWidth(
                    maxWidth: widget.embedded ? 900 : 760,
                    child: ListView(padding: const EdgeInsets.only(bottom: 32), children: cards),
                  ),
          );
        },
      ),
    );
  }

  Json? _truckOf(Json? route, String tripId) => routeTrucks(route).where((t) => t['trip_id'] == tripId).firstOrNull;
}

class _OrderHeader extends StatelessWidget {
  const _OrderHeader({required this.order, required this.route});
  final Json order;
  final Json? route;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final lang = context.lang;
    final t = Theme.of(context).textTheme;
    final stage = orderClientStage(order);
    final total = (order['trips_count'] as num?)?.toInt() ?? 0;
    final delivered = (order['trips_delivered'] as num?)?.toInt() ?? (order['trips_closed'] as num?)?.toInt() ?? 0;
    // trips_moving counts every trip that has left loading, delivered ones too (K-4)
    final moving = ((((order['trips_moving'] as num?)?.toInt() ?? 0) - delivered).clamp(0, total)).toInt();
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              StatusChip(clientStageLabel(l, stage), toneColor(stageTone(stage))),
              const Spacer(),
              Text(
                fmtDateTime(parseTs(order['loading_at']), lang),
                style: t.labelMedium?.copyWith(color: Kvin.textMuted, fontFeatures: Kvin.tabular),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${locName(order['origin_name'], lang)} ${context.arrow} ${locName(order['destination_name'], lang)}',
            style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w700, height: 1.15),
          ),
          const SizedBox(height: 4),
          Text(
            [
              cargoLine(l, order, lang),
              if (isGeneral(order))
                l.progressQty(
                  fmtNum(asNum(order['qty_moving']) ?? 0, lang),
                  fmtQty(l, orderQuantity(order), order['unit'] as String?, lang),
                ),
            ].join(' · '),
            style: t.bodyMedium?.copyWith(color: Kvin.textSecondary),
          ),
          if (total > 0) ...[
            const SizedBox(height: 14),
            DeliveryBar(closed: delivered, moving: moving, total: total),
            const SizedBox(height: 6),
            DeliveryCaption(delivered: delivered, moving: moving, total: total),
          ],
          if (route != null && route!['origin'] != null) ...[
            const SizedBox(height: 12),
            const Divider(),
            const SizedBox(height: 4),
            RouteScheme(route: route!),
          ],
        ],
      ),
    );
  }
}

/// «Доставлено 2 из 5» in green and «В пути: 3» in blue under a [DeliveryBar] (K-4). [moving] text
/// can be replaced by [movingText] in [movingColor] (the order list says «В пути 3 из 5 машин», or
/// «21,5 из 100 т» shipped of the total for other cargo).
class DeliveryCaption extends StatelessWidget {
  const DeliveryCaption({
    super.key,
    required this.delivered,
    required this.moving,
    required this.total,
    this.movingText,
    this.movingColor = Kvin.info,
  });
  final int delivered, moving, total;
  final String? movingText;
  final Color movingColor;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context).textTheme.bodySmall?.copyWith(fontFeatures: Kvin.tabular);
    final right = movingText ?? (moving > 0 ? l.trkMovingN('$moving') : null);
    return Row(
      children: [
        Expanded(
          child: Text(l.trkDeliveredOf('$delivered', '$total'), style: t?.copyWith(color: Kvin.success)),
        ),
        if (right != null) Text(right, style: t?.copyWith(color: movingColor)),
      ],
    );
  }
}

/// One truck of the convoy: plate, stage, where it is now and its last border (K-3, K-5, K-2).
class _TruckRow extends StatelessWidget {
  const _TruckRow({required this.trip, this.truck});
  final Json trip;
  final Json? truck;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final lang = context.lang;
    final t = trip;
    final tt = Theme.of(context).textTheme;
    final stage = (truck?['client_stage'] as String?) ?? tripClientStage(t);
    final status = t['status'] as String?;
    final done = stage == 'delivered' || stage == 'cancelled';
    final stale = truck?['stale'] == true || t['stale'] == true;
    final where = done ? null : whereNowLine(l, lang, {...t, ...?truck});
    final lastBorder = truck?['last_border'] ?? t['last_border'];
    final eta = done ? null : etaLine(l, lang, truck?['eta'] ?? {'from': t['eta_from'], 'to': t['eta_to']});
    return InkWell(
      borderRadius: BorderRadius.circular(Kvin.radius),
      onTap: () => context.push('/client/trip/${t['id']}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Monogram('${t['queue_no'] ?? ''}', color: Kvin.goldLight),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (t['tractor_plate'] != null) PlateBadge(t['tractor_plate'] as String),
                      status == 'unloaded'
                          ? StatusChip(l.waitingAcceptance, toneColor(Tone.you))
                          : status == 'disputed'
                          ? TripStatusChip(status, role: 'client')
                          : StatusChip(
                              clientStageLabel(l, stage),
                              toneColor(stale && !done ? Tone.problem : stageTone(stage)),
                            ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(tripLoadLine(l, t, lang), style: tt.bodySmall?.copyWith(color: Kvin.textSecondary)),
                  if (where != null) ...[
                    const SizedBox(height: 2),
                    Text(where, style: tt.bodyMedium?.copyWith(color: stale ? Kvin.danger : Kvin.text)),
                  ],
                  if (lastBorder is Map && lastBorder['country'] != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      borderLine(l, lang, lastBorder.cast<String, dynamic>()),
                      style: tt.bodySmall?.copyWith(color: Kvin.textSecondary),
                    ),
                  ],
                  if (eta != null) ...[
                    const SizedBox(height: 2),
                    Text(eta, style: tt.bodySmall?.copyWith(color: Kvin.textSecondary)),
                  ],
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Kvin.textMuted),
          ],
        ),
      ),
    );
  }
}

/// Fallback map (server without `order_route`): last positions of the trucks.
class _MarkersMap extends StatelessWidget {
  const _MarkersMap({required this.trips, required this.height});
  final List<Json> trips;
  final double height;

  @override
  Widget build(BuildContext context) {
    final withPos = trips.where((t) => t['last_lat'] != null).toList();
    final points = [
      for (final t in withPos) LatLng((t['last_lat'] as num).toDouble(), (t['last_lon'] as num).toDouble()),
    ];
    if (points.isEmpty) return SizedBox(height: 60, child: Center(child: Text(context.l.noPosition)));
    return SizedBox(
      height: height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Kvin.radius),
        child: FlutterMap(
          key: ValueKey('order-map-${points.length}'),
          options: MapOptions(
            initialCenter: points.first,
            initialZoom: 6,
            initialCameraFit: points.length > 1
                ? CameraFit.bounds(
                    bounds: LatLngBounds.fromPoints(points),
                    padding: const EdgeInsets.all(48),
                    maxZoom: mapFitMaxZoom,
                  )
                : null,
          ),
          children: [
            tileLayer(),
            MarkerLayer(
              markers: [
                for (var i = 0; i < withPos.length; i++)
                  Marker(
                    point: points[i],
                    width: 120,
                    height: 58,
                    child: GestureDetector(
                      onTap: () => context.push('/client/trip/${withPos[i]['id']}'),
                      child: truckMarker(
                        toneColor(tripTone('client', withPos[i]['status'] as String?)),
                        label: withPos[i]['tractor_plate'] as String?,
                      ),
                    ),
                  ),
              ],
            ),
            const MapAttribution(),
          ],
        ),
      ),
    );
  }
}

/// T-6: a link that opens the order's tracking page without signing in; can be revoked.
class _ShareSheet extends StatefulWidget {
  const _ShareSheet({required this.orderId});
  final String orderId;

  @override
  State<_ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<_ShareSheet> {
  String? _token;
  Object? _error;
  bool _busy = false;
  bool _copied = false;

  @override
  void initState() {
    super.initState();
    _create();
  }

  Future<void> _create() async {
    setState(() {
      _error = null;
      _busy = true;
    });
    try {
      final t = await rpc('create_tracking_link', {'p_order': widget.orderId});
      if (mounted) setState(() => _token = t?.toString());
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context).textTheme;
    final url = _token == null ? null : trackingUrl(_token!);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.trkShareTitle, style: t.titleLarge),
            const SizedBox(height: 8),
            Text(l.trkShareText, style: t.bodyMedium?.copyWith(color: Kvin.textSecondary)),
            const SizedBox(height: 16),
            if (_error != null)
              AsyncBody<void>(
                value: AsyncValue.error(_error!, StackTrace.empty),
                data: (_) => const SizedBox(),
                onRetry: _create,
              )
            else if (url == null)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Kvin.surfaceHighest,
                  borderRadius: BorderRadius.circular(Kvin.radius),
                  border: Border.all(color: Kvin.hairline),
                ),
                child: SelectableText(
                  url,
                  textDirection: TextDirection.ltr,
                  style: t.bodyMedium?.copyWith(fontFeatures: Kvin.tabular),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                icon: Icon(_copied ? Icons.check_rounded : Icons.copy_rounded),
                label: Text(_copied ? l.trkLinkCopied : l.copy),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: url));
                  HapticFeedback.selectionClick();
                  if (mounted) setState(() => _copied = true);
                },
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: Kvin.danger),
                icon: const Icon(Icons.link_off),
                label: Text(l.trkRevokeLink),
                onPressed: _busy
                    ? null
                    : () async {
                        if (!await confirmDialog(
                          context,
                          l.trkRevokeLink,
                          text: l.trkRevokeConfirm,
                          okLabel: l.trkRevokeLink,
                          danger: true,
                        )) {
                          return;
                        }
                        if (!context.mounted) return;
                        setState(() => _busy = true);
                        final ok = await runAction(
                          context,
                          () async => rpc('revoke_tracking_link', {'p_token': _token}),
                          success: l.trkLinkRevoked,
                        );
                        if (!context.mounted) return;
                        setState(() => _busy = false);
                        if (ok) Navigator.pop(context);
                      },
              ),
            ],
          ],
        ),
      ),
    );
  }
}
