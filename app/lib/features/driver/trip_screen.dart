import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config.dart';
import '../../core/errors.dart';
import '../../core/format.dart';
import '../../core/session.dart';
import '../../core/supa.dart';
import '../../core/widgets.dart';
import '../../l10n/gen/app_localizations.dart';
import '../common/trip_data.dart';
import '../common/trip_widgets.dart';
import 'driver_data.dart';
import 'sync_service.dart';
import 'video_capture_screen.dart';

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
    final perm = await Geolocator.checkPermission();
    if (mounted) {
      setState(() {
        _queued = q;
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
      if (next == 'in_transit' || next == 'unloaded') {
        if (!mounted) return;
        final video = await Navigator.of(context).push<RecordedVideo>(MaterialPageRoute(
          builder: (_) => VideoCaptureScreen(title: next == 'in_transit' ? l.loadingVideo : l.unloadingVideo),
        ));
        if (video == null) return;
        await sync.queueVideo(widget.tripId, next == 'in_transit' ? 'loading' : 'unloading', video.file, video.seconds);
      }
      if (sync.activeTripId != widget.tripId && next != 'unloaded') await sync.startTracking(widget.tripId);
      await sync.queueStatus(widget.tripId, next);
    } finally {
      await _refreshLocal();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _border(Json trip) async {
    final l = context.l;
    final transit = ((trip['transit_countries'] as List?) ?? const []).cast<String>();
    final options = {...transit, ...countryCodes}.toList();
    final code = await showDialog<String>(
      context: context,
      builder: (c) => SimpleDialog(
        title: Text(l.chooseCountry),
        children: [for (final o in options) SimpleDialogOption(onPressed: () => Navigator.pop(c, o), child: Text(o))],
      ),
    );
    if (code == null) return;
    await sync.queueBorder(widget.tripId, code);
    if (mounted) showSnack(context, l.borderEvent(code));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final tripAsync = ref.watch(tripProvider(widget.tripId));
    final settings = ref.watch(settingsProvider).value ?? const {};
    final dispatcherPhone = settings['dispatcher_phone']?.toString();

    return Scaffold(
      appBar: AppBar(
        title: Text(l.tripTitle('${tripAsync.value?['order_number'] ?? ''}')),
        actions: [
          if (dispatcherPhone != null)
            IconButton(
              tooltip: l.callDispatcher,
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
            final canAdvance = idx >= 0 && idx < _flow.length - 1;
            return ListView(padding: const EdgeInsets.only(bottom: 32), children: [
              SectionCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Expanded(
                      child: Text(
                        '${locName(trip['origin_name'], context.lang)} ${context.arrow} ${locName(trip['destination_name'], context.lang)}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    TripStatusChip(status),
                  ]),
                  const SizedBox(height: 6),
                  InfoRow(l.loadingAt, fmtDateTime(parseTs(trip['loading_at']), context.lang)),
                  if (trip['queue_no'] != null) InfoRow(l.queueNoLabel, '${trip['queue_no']}'),
                  InfoRow(l.cars, '${trip['cars_count']}'),
                  if (trip['rate'] != null) InfoRow(l.rate, fmtMoney(asNum(trip['rate']), context.lang)),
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
                if (canAdvance && server != 'cancelled')
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: FilledButton.icon(
                      icon: _busy
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.arrow_forward),
                      label: Padding(padding: const EdgeInsets.all(14), child: Text(_actionLabel(l, status))),
                      onPressed: _busy ? null : () => _advance(trip, status),
                    ),
                  ),
                if (status == 'in_transit' || status == 'arrived')
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.flag_outlined),
                      label: Text(l.actBorder),
                      onPressed: () => _border(trip),
                    ),
                  ),
              ],
              SectionCard(title: l.cars, child: TripCars(widget.tripId)),
              SectionCard(title: l.videos, child: TripMediaList(widget.tripId)),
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
            Icon(on ? Icons.gps_fixed : Icons.gps_off, color: on ? Colors.green : Colors.grey),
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
        ],
      ]),
    );
  }
}
