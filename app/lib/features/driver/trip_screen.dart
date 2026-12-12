import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';

import 'package:camera/camera.dart' show XFile;

import '../../core/cargo.dart';
import '../../core/config.dart';
import '../../core/errors.dart';
import '../../core/format.dart';
import '../../core/session.dart';
import '../../core/supa.dart';
import '../../core/widgets.dart';
import '../../l10n/gen/app_localizations.dart';
import '../common/route_widgets.dart';
import '../common/trip_data.dart';
import '../common/trip_widgets.dart';
import 'driver_data.dart';
import 'sync_service.dart';
import 'video_capture_screen.dart';
import 'waybill_capture_screen.dart';
import '../../core/theme.dart';

const _flow = ['formed', 'to_loading', 'at_loading', 'in_transit', 'arrived', 'unloaded'];

/// D-9..D-12: the driver's active trip.
class DriverTripScreen extends ConsumerStatefulWidget {
  const DriverTripScreen({super.key, required this.tripId});
  final String tripId;

  @override
  ConsumerState<DriverTripScreen> createState() => _DriverTripScreenState();
}

class _DriverTripScreenState extends ConsumerState<DriverTripScreen> {
  final sync = TripSync.instance;
  String? _queued;
  Set<String> _queuedCps = const {};
  LocationPermission? _perm;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    sync.synced.addListener(_onSynced);
    sync.lastError.addListener(_onSyncError);
    _refreshLocal();
  }

  @override
  void dispose() {
    sync.synced.removeListener(_onSynced);
    sync.lastError.removeListener(_onSyncError);
    super.dispose();
  }

  void _onSynced() {
    invalidateTrip(ref, widget.tripId);
    ref.invalidate(myBookingsProvider);
    _refreshLocal();
  }

  void _onSyncError() {
    final code = sync.lastError.value;
    if (code == null || !mounted) return;
    showSnack(context, codeText(context.l, code), error: true);
    sync.lastError.value = null;
    _refreshLocal();
  }

  Future<void> _refreshLocal() async {
    if (kIsWeb) return;
    final q = await sync.queuedStatus(widget.tripId);
    final cps = await sync.queuedCheckpoints(widget.tripId);
    final perm = await Geolocator.checkPermission();
    if (mounted) {
      setState(() {
        _queued = q;
        _queuedCps = cps;
        _perm = perm;
      });
    }
  }

  String _effective(String server) {
    if (_queued == null) return server;
    return _flow.indexOf(_queued!) > _flow.indexOf(server) ? _queued! : server;
  }

  Future<void> _advance(Json trip, String current) async {
    final l = context.l;
    final next = _flow[_flow.indexOf(current) + 1];
    setState(() => _busy = true);
    try {
      if (next == 'to_loading') {
        _perm = await sync.ensurePermission();
        if (_perm == LocationPermission.denied || _perm == LocationPermission.deniedForever) {
          if (mounted) showSnack(context, l.locationPermissionNeeded, error: true);
          return;
        }
        await sync.startTracking(widget.tripId);
      }
      num? loadedQty;
      String? seal;
      if (next == 'in_transit' || next == 'unloaded') {
        if (!mounted) return;
        final kind = next == 'in_transit' ? 'loading' : 'unloading';
        final video = await Navigator.of(context).push<RecordedVideo>(MaterialPageRoute(
          builder: (_) => VideoCaptureScreen(title: next == 'in_transit' ? l.loadingVideo : l.unloadingVideo),
        ));
        if (video == null || !mounted) return;
        // BR-26 (rev.): 1..4 photos of the waybill / CMR (trips formed before the change: video only)
        var photos = const <XFile>[];
        if (trip['waybill_required'] != false) {
          final max = asNum(ref.read(settingsProvider).value?['waybill_photos_max'])?.toInt() ?? 4;
          final taken = await Navigator.of(context).push<List<XFile>>(MaterialPageRoute(
            builder: (_) => WaybillCaptureScreen(
                title: next == 'in_transit' ? l.loadingWaybill : l.unloadingWaybill, max: max),
          ));
          if (taken == null || taken.isEmpty || !mounted) return;
          photos = taken;
        }
        if (next == 'in_transit') {
          final extra = await _loadedDialog(trip);
          if (extra == null) return;
          (loadedQty, seal) = extra;
        }
        await sync.queueVideo(widget.tripId, kind, video.file, video.seconds);
        for (final ph in photos) {
          await sync.queuePhoto(widget.tripId, kind, ph);
        }
      }
      if (sync.activeTripId != widget.tripId && next != 'unloaded') await sync.startTracking(widget.tripId);
      await sync.queueStatus(widget.tripId, next, loadedQty: loadedQty, sealNo: seal);
      // apple-design §13: confirm the commit on the same frame as the visual change.
      HapticFeedback.mediumImpact();
    } finally {
      await _refreshLocal();
      if (mounted) setState(() => _busy = false);
    }
  }

  /// "Loaded": optional seal number and (general cargo) the fact quantity (BR-42).
  Future<(num?, String?)?> _loadedDialog(Json trip) async {
    final l = context.l;
    final general = isGeneral(trip);
    final qty = TextEditingController();
    final seal = TextEditingController(text: trip['seal_no'] as String? ?? '');
    final unit = trip['unit'] as String?;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.loadedTitle),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          if (general) ...[
            TextField(
              controller: qty,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
              decoration: InputDecoration(
                labelText: '${l.loadedQty} (${unitLabel(l, unit)})',
                hintText: fmtNum(asNum(trip['planned_qty']), context.lang),
                helperText: l.loadedQtyHint,
                helperMaxLines: 3,
              ),
            ),
            const SizedBox(height: 16),
          ],
          TextField(controller: seal, decoration: InputDecoration(labelText: l.sealNo, helperText: l.optionalField)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.cancel)),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(l.confirm)),
        ],
      ),
    );
    if (ok != true) return null;
    final q = num.tryParse(qty.text.replaceAll(' ', '').replaceAll(',', '.'));
    return (q != null && q > 0 ? q : null, seal.text.trim().isEmpty ? null : seal.text.trim());
  }

  /// V-1: the route's checkpoints with names and countries first, any country as a fallback.
  Future<void> _border(Json trip, Json? route) async {
    final l = context.l;
    final stops = routeStops(route).where((s) => s['state'] != 'passed' && !_queuedCps.contains(s['checkpoint_id'])).toList();
    final transit = ((trip['transit_countries'] as List?) ?? const []).cast<String>();
    final countries = {...transit, ...countryCodes}.toList();
    final picked = await showModalBottomSheet<(String, Json?)>(
      context: context,
      isScrollControlled: true,
      builder: (c) => _BorderSheet(stops: stops, countries: countries),
    );
    if (picked == null) return;
    final (country, stop) = picked;
    await _markBorder(country, stop);
    if (!mounted) return;
    showSnack(
        context,
        stop == null
            ? l.trkBorderMarked(countryName(l, country))
            : l.trkBorderMarked(l.trkCheckpoint(locName(stop['name'], context.lang))));
  }

  Future<void> _markBorder(String country, Json? stop) async {
    HapticFeedback.mediumImpact();
    await sync.queueBorder(widget.tripId, country, checkpointId: stop?['checkpoint_id'] as String?);
    await _refreshLocal();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final tripAsync = ref.watch(tripProvider(widget.tripId));
    final route = ref.watch(tripRouteProvider(widget.tripId)).value;
    final settings = ref.watch(settingsProvider).value ?? const {};
    // The order's manager (shown after the deposit is confirmed); the general
    // dispatcher number when the order has no manager with a phone.
    final booking = ref.watch(myBookingsProvider).value?.where((b) => b['trip_id'] == widget.tripId).firstOrNull;
    final managerPhone = booking?['manager_phone'] as String?;
    final dispatcherPhone = managerPhone ?? settings['dispatcher_phone']?.toString();

    // The next step is the driver's main action: pinned to the bottom, always in
    // reach of the thumb, never scrolled away by cards above it.
    final current = tripAsync.value;
    final curStatus = current == null ? null : _effective(current['status'] as String);
    final curIdx = curStatus == null ? -1 : _flow.indexOf(curStatus);
    final showAction = current != null &&
        (!kIsWeb || Config.screenshotMode) &&
        curIdx >= 0 &&
        curIdx < _flow.length - 1 &&
        current['status'] != 'cancelled';

    return Scaffold(
      bottomNavigationBar: showAction
          ? BottomActionBar(
              label: _actionLabel(l, curStatus!),
              busy: _busy,
              // V-2: what comes after this step on the road
              caption: curStatus == 'in_transit' ? nextStopLine(l, context.lang, route) : null,
              onPressed: () => _advance(current, curStatus),
            )
          : null,
      appBar: AppBar(
        title: tripAsync.value?['order_number'] == null ? null : Text(l.tripTitle('${tripAsync.value!['order_number']}')),
        actions: [
          if (dispatcherPhone != null)
            IconButton(
              tooltip: managerPhone != null ? l.callManager : l.callDispatcher,
              icon: const Icon(Icons.support_agent),
              onPressed: () => callPhone(dispatcherPhone),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await sync.flush();
          invalidateTrip(ref, widget.tripId);
        },
        child: AsyncBody(
          value: tripAsync,
          onRetry: () => invalidateTrip(ref, widget.tripId),
          data: (trip) {
            if (trip == null) return EmptyState(l.errNotFound);
            final server = trip['status'] as String;
            final status = _effective(server);
            final idx = _flow.indexOf(status);
            return ListView(padding: const EdgeInsets.only(top: 8, bottom: 24), children: [
              SectionCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Align(alignment: AlignmentDirectional.centerStart, child: TripStatusChip(status, role: 'driver')),
                  const SizedBox(height: 10),
                  Text(
                    '${locName(trip['origin_name'], context.lang)} ${context.arrow} ${locName(trip['destination_name'], context.lang)}',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700, height: 1.15),
                  ),
                  if (idx >= 0) ...[
                    const SizedBox(height: 16),
                    _TripProgress(step: idx, total: _flow.length),
                  ],
                  if (route != null && routeStops(route).isNotEmpty) ...[
                    const SizedBox(height: 14),
                    RouteScheme(route: route, compact: true),
                  ],
                  const SizedBox(height: 12),
                  const Divider(),
                  const SizedBox(height: 8),
                  InfoRow(l.loadingAt, fmtDateTime(parseTs(trip['loading_at']), context.lang)),
                  if (trip['queue_no'] != null) InfoRow(l.queueNoLabel, '${trip['queue_no']}'),
                  if (isGeneral(trip)) ...[
                    InfoRow(l.cargo, '${trip['cargo_name'] ?? ''}'),
                    InfoRow(l.plan, fmtQty(l, asNum(trip['planned_qty']), trip['unit'] as String?, context.lang)),
                    if (trip['loaded_qty'] != null)
                      InfoRow(l.fact, fmtQty(l, asNum(trip['loaded_qty']), trip['unit'] as String?, context.lang)),
                  ] else
                    InfoRow(l.cars, '${trip['cars_count']}'),
                  if (trip['seal_no'] != null) InfoRow(l.sealNo, trip['seal_no'] as String),
                  if (trip['rate'] != null) InfoRow(l.rate, fmtMoney(asNum(trip['rate']), context.lang)),
                  const SizedBox(height: 4),
                  CargoBadges(trip),
                ]),
              ),
              if (kIsWeb && !Config.screenshotMode)
                SectionCard(child: Text(l.mobileOnly))
              else ...[
                _TrackingCard(perm: _perm, onFix: () async {
                  await sync.ensurePermission();
                  await Geolocator.openAppSettings();
                  await _refreshLocal();
                }),
                if (status == 'in_transit' || status == 'arrived') ...[
                  if (checkpointHere(route, skip: _queuedCps) case final open?)
                    _AtCheckpointCard(
                        stop: open,
                        onMark: () async {
                          await _markBorder(stopDir(open).$2 ?? '', open);
                          if (context.mounted) {
                            showSnack(context, l.trkBorderMarked(l.trkCheckpoint(locName(open['name'], context.lang))));
                          }
                        }),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.flag_outlined),
                      label: Text(l.actBorder),
                      onPressed: () => _border(trip, route),
                    ),
                  ),
                ],
              ],
              if (!isGeneral(trip)) SectionCard(title: l.cars, child: TripCars(widget.tripId)),
              SectionCard(title: l.mediaTitle, child: TripMediaList(widget.tripId)),
              SectionCard(title: l.timeline, child: TripTimeline(widget.tripId)),
            ]);
          },
        ),
      ),
    );
  }

  String _actionLabel(L l, String status) => switch (status) {
        'formed' => l.actToLoading,
        'to_loading' => l.actAtLoading,
        'at_loading' => l.actLoaded,
        'in_transit' => l.actArrived,
        'arrived' => l.actUnloaded,
        _ => '',
      };
}

/// V-1: the server saw the truck at a checkpoint (auto mark, T-2): one tap confirms the crossing.
class _AtCheckpointCard extends StatelessWidget {
  const _AtCheckpointCard({required this.stop, required this.onMark});
  final Json stop;
  final VoidCallback onMark;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context).textTheme;
    final (a, b) = stopDir(stop);
    return SectionCard(
      highlight: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Icon(Icons.flag, color: Kvin.goldLight),
          const SizedBox(width: 10),
          Expanded(child: Text(l.trkAtCheckpointQ(locName(stop['name'], context.lang)), style: t.titleMedium)),
        ]),
        const SizedBox(height: 6),
        Row(children: [
          CodeBadge(countryDir(a, b)),
          const SizedBox(width: 8),
          Expanded(
            child: Text('${countryName(l, a)} ${context.arrow} ${countryName(l, b)}',
                style: t.bodyMedium?.copyWith(color: secondaryText(context))),
          ),
        ]),
        const SizedBox(height: 14),
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          icon: const Icon(Icons.check_rounded),
          label: Text(l.trkMarkPassed),
          onPressed: onMark,
        ),
      ]),
    );
  }
}

/// Border picker: route checkpoints (name, «KZ → UZ», country names), then any other country.
class _BorderSheet extends StatefulWidget {
  const _BorderSheet({required this.stops, required this.countries});
  final List<Json> stops;
  final List<String> countries;

  @override
  State<_BorderSheet> createState() => _BorderSheetState();
}

class _BorderSheetState extends State<_BorderSheet> {
  late bool _other = widget.stops.isEmpty;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context).textTheme;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(8, 0, 8, 16), children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: Text(l.trkBorderSheetTitle, style: t.titleLarge),
          ),
          if (widget.stops.isNotEmpty) ...[
            Padding(padding: const EdgeInsets.fromLTRB(12, 8, 12, 4), child: Overline(l.trkRouteCheckpoints)),
            for (final s in widget.stops)
              ListTile(
                minTileHeight: 64,
                leading: Icon(Icons.flag, color: s['state'] == 'at' ? Kvin.goldLight : Kvin.gold),
                title: Text(l.trkCheckpoint(locName(s['name'], context.lang)),
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('${countryName(l, stopDir(s).$1)} ${context.arrow} ${countryName(l, stopDir(s).$2)}'),
                trailing: CodeBadge(countryDir(stopDir(s).$1, stopDir(s).$2)),
                onTap: () => Navigator.pop(context, (stopDir(s).$2 ?? '', s)),
              ),
            const Divider(),
          ],
          if (!_other)
            ListTile(
              leading: const Icon(Icons.public),
              title: Text(l.trkOtherBorder),
              trailing: const Icon(Icons.expand_more),
              onTap: () => setState(() => _other = true),
            )
          else ...[
            Padding(padding: const EdgeInsets.fromLTRB(12, 8, 12, 4), child: Overline(l.chooseCountry)),
            for (final c in widget.countries)
              ListTile(
                leading: CodeBadge(c),
                title: Text(countryName(l, c)),
                onTap: () => Navigator.pop(context, (c, null)),
              ),
          ],
        ]),
      ),
    );
  }
}

class _TrackingCard extends StatelessWidget {
  const _TrackingCard({required this.perm, required this.onFix});
  final LocationPermission? perm;
  final VoidCallback onFix;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final sync = TripSync.instance;
    return SectionCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ValueListenableBuilder<bool>(
          valueListenable: sync.tracking,
          builder: (_, on, _) => Row(children: [
            Icon(on ? Icons.gps_fixed : Icons.gps_off, color: on ? Kvin.success : Kvin.neutral),
            const SizedBox(width: 8),
            Expanded(child: Text(on ? l.trackingOn : l.trackingOff)),
          ]),
        ),
        ValueListenableBuilder<int>(
          valueListenable: sync.pending,
          builder: (_, n, _) => Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(children: [
              Icon(n == 0 ? Icons.cloud_done_outlined : Icons.cloud_upload_outlined, size: 20),
              const SizedBox(width: 8),
              Text(n == 0 ? l.allSynced : l.pendingSync('$n')),
              const Spacer(),
              if (n > 0) TextButton(onPressed: () => sync.flush(), child: Text(l.retry)),
            ]),
          ),
        ),
        if (perm != null && perm != LocationPermission.always) ...[
          const Divider(),
          Text(l.locationPermissionNeeded, style: Theme.of(context).textTheme.bodySmall),
          if (defaultTargetPlatform == TargetPlatform.android)
            Text(l.batteryHint, style: Theme.of(context).textTheme.bodySmall),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(onPressed: onFix, child: Text(l.openSettings)),
          ),
        ] else if (defaultTargetPlatform == TargetPlatform.android) ...[
          // Review D-9: with location allowed, battery saving can still stop tracking on Xiaomi, Huawei, Samsung.
          const Divider(),
          Text(l.batteryHint, style: Theme.of(context).textTheme.bodySmall),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(onPressed: Geolocator.openAppSettings, child: Text(l.batterySettings)),
          ),
        ],
      ]),
    );
  }
}


/// Five gold segments: where the trip is in formed → unloaded. Fills with a
/// short ease-out when a status is committed (state indication, not decoration).
class _TripProgress extends StatelessWidget {
  const _TripProgress({required this.step, required this.total});
  final int step;
  final int total;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Row(children: [
      for (var i = 1; i < total; i++) ...[
        if (i > 1) const SizedBox(width: 4),
        Expanded(
          child: AnimatedContainer(
            duration: reduce ? Duration.zero : Kvin.medium,
            curve: Kvin.easeOut,
            height: 4,
            decoration: BoxDecoration(
              color: i <= step ? Kvin.gold : Kvin.surfaceHighest,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
      ],
    ]);
  }
}

/// Pinned next-step button with press feedback (scale 0.97) and a spinner
/// that keeps the button's size while the status is being queued.
