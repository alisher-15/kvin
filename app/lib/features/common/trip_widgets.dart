import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../core/config.dart';
import '../../core/format.dart';
import '../../core/labels.dart';
import '../../core/storage.dart';
import '../../core/supa.dart';
import '../../core/widgets.dart';
import '../../core/theme.dart';
import 'route_widgets.dart';
import 'trip_data.dart';


/// Status chip for a trip. With [role] the colour says whose move it is (G-1, [tripTone]);
/// without it the old semantic colour ([statusColor]) is kept.
class TripStatusChip extends StatelessWidget {
  const TripStatusChip(this.status, {super.key, this.role, this.stale = false});
  final String? status;
  final String? role;
  final bool stale;

  @override
  Widget build(BuildContext context) => StatusChip(tripStatusLabel(context.l, status),
      role == null ? statusColor(status) : toneColor(tripTone(role, status, stale: stale)));
}

/// Trip timeline: statuses, borders, manual changes (TZ 6.3 A-11, C-4).
class TripTimeline extends ConsumerWidget {
  const TripTimeline(this.tripId, {super.key});
  final String tripId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final lang = context.lang;
    // Checkpoint names and hours at the border come from the route (K-2); the timeline still
    // works without it (old servers, no route yet).
    final stops = {
      for (final s in routeStops(ref.watch(tripRouteProvider(tripId)).value))
        if (s['checkpoint_id'] != null) s['checkpoint_id']: s
    };
    return AsyncBody(
      value: ref.watch(tripEventsProvider(tripId)),
      data: (all) {
        // newest on top: the current step is the first row
        final events = all.reversed.toList();
        if (events.isEmpty) return Text(l.trkNoEvents, style: const TextStyle(color: Kvin.textSecondary));
        return Column(children: [
          for (var i = 0; i < events.length; i++)
            _TimelineRow(
              icon: events[i]['type'] == 'border'
                  ? Icons.flag_outlined
                  : events[i]['type'] == 'manual'
                      ? Icons.edit_note
                      : null,
              color: events[i]['type'] == 'border' ? Kvin.gold : statusColor(events[i]['status'] as String?),
              current: i == 0,
              last: i == events.length - 1,
              title: events[i]['type'] == 'border'
                  ? borderLine(l, lang, events[i], stop: stops[events[i]['checkpoint_id']], withTime: false)
                  : tripStatusLabel(l, events[i]['status'] as String?),
              subtitle: [
                fmtDateTime(parseTs(events[i]['at']), lang),
                if (events[i]['note'] != null && events[i]['note'] != '') events[i]['note'],
              ].join(' · '),
            ),
        ]);
      },
    );
  }
}

/// One step of the trip timeline: a dot on a hairline rail, newest on top.
class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    required this.title,
    required this.subtitle,
    required this.color,
    required this.current,
    required this.last,
    this.icon,
  });
  final String title, subtitle;
  final Color color;
  final bool current, last;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final dot = icon != null
        ? Icon(icon, size: 16, color: color)
        : Container(
            width: current ? 12 : 8,
            height: current ? 12 : 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: current ? color : Kvin.hairlineStrong,
              boxShadow: current ? [BoxShadow(color: color.withValues(alpha: 0.45), blurRadius: 10)] : null,
            ),
          );
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: 24,
          child: Column(children: [
            const SizedBox(height: 4),
            SizedBox(height: 16, child: Center(child: dot)),
            if (!last) const Expanded(child: VerticalDivider(width: 1, thickness: 1, color: Kvin.hairlineStrong)),
          ]),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: last ? 0 : 18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title,
                  style: t.bodyLarge?.copyWith(
                      fontWeight: current ? FontWeight.w700 : FontWeight.w400,
                      color: current ? Kvin.text : Kvin.textSecondary)),
              const SizedBox(height: 2),
              Text(subtitle, style: t.bodySmall?.copyWith(color: Kvin.textMuted, fontFeatures: Kvin.tabular)),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// Cars of a trip with their documents (D-9, C-5).
class TripCars extends ConsumerWidget {
  const TripCars(this.tripId, {super.key, this.trailing});
  final String tripId;
  final Widget Function(Json car)? trailing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    return AsyncBody(
      value: ref.watch(tripCarsProvider(tripId)),
      data: (cars) => cars.isEmpty
          ? Text(l.trkNoCarsYet, style: const TextStyle(color: Kvin.textSecondary))
          : Column(children: [
              for (final c in cars)
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  leading: CircleAvatar(child: Text('${c['seq']}')),
                  title: Text('${c['make'] ?? ''} ${c['model'] ?? ''}'.trim().isEmpty
                      ? c['vin'] as String
                      : '${c['make'] ?? ''} ${c['model'] ?? ''} · ${c['color'] ?? ''}'),
                  subtitle: SelectableText('VIN ${c['vin']}'),
                  trailing: trailing?.call(c),
                  children: [
                    for (final d in (c['car_documents'] as List? ?? const []).cast<Json>())
                      ListTile(
                        dense: true,
                        leading: const Icon(Icons.description_outlined),
                        title: Text((d['title'] as String?) ?? (d['storage_path'] as String).split('/').last),
                        onTap: () => openStorageFile(context, 'car-docs', d['storage_path'] as String),
                      ),
                    if ((c['car_documents'] as List? ?? const []).isEmpty)
                      ListTile(dense: true, title: Text(l.noData)),
                  ],
                ),
            ]),
    );
  }
}

/// Loading/unloading videos and dispute photos (BR-26, C-4).
class TripMediaList extends ConsumerWidget {
  const TripMediaList(this.tripId, {super.key});
  final String tripId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    return AsyncBody(
      value: ref.watch(tripMediaProvider(tripId)),
      data: (media) => media.isEmpty
          ? Text(l.trkNoMediaYet, style: const TextStyle(color: Kvin.textSecondary))
          : Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              for (final m in media)
                if (m['kind'] == 'dispute_photo')
                  StorageThumb('trip-media', m['storage_path'] as String)
                else if ((m['kind'] as String).endsWith('_waybill'))
                  Tooltip(
                    message: '${m['kind'] == 'loading_waybill' ? l.loadingWaybill : l.unloadingWaybill} · '
                        '${fmtDateTime(parseTs(m['recorded_at']), context.lang)}',
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      StorageThumb('trip-media', m['storage_path'] as String, size: 84),
                      const SizedBox(height: 4),
                      Text(m['kind'] == 'loading_waybill' ? l.loadingWaybill : l.unloadingWaybill,
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Kvin.textSecondary)),
                    ]),
                  )
                else
                  ActionChip(
                    avatar: const Icon(Icons.play_circle_outline),
                    label: Text('${m['kind'] == 'loading_video' ? l.loadingVideo : l.unloadingVideo} · '
                        '${fmtDateTime(parseTs(m['recorded_at']), context.lang)}'),
                    onPressed: () => showDialog(
                      context: context,
                      builder: (_) => VideoDialog(path: m['storage_path'] as String),
                    ),
                  ),
            ]),
    );
  }
}

class VideoDialog extends StatefulWidget {
  const VideoDialog({super.key, required this.path});
  final String path;

  @override
  State<VideoDialog> createState() => _VideoDialogState();
}

class _VideoDialogState extends State<VideoDialog> {
  VideoPlayerController? _c;
  Object? _error;

  @override
  void initState() {
    super.initState();
    signedUrl('trip-media', widget.path).then((url) async {
      final c = VideoPlayerController.networkUrl(Uri.parse(url));
      await c.initialize();
      await c.play();
      if (mounted) setState(() => _c = c);
    }).catchError((Object e) {
      if (mounted) setState(() => _error = e);
    });
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720, maxHeight: 640),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Flexible(
              child: _error != null
                  ? Padding(padding: const EdgeInsets.all(24), child: Text(context.l.errorGeneric))
                  : _c == null
                      ? const Padding(padding: EdgeInsets.all(48), child: CircularProgressIndicator())
                      : AspectRatio(aspectRatio: _c!.value.aspectRatio, child: VideoPlayer(_c!)),
            ),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              if (_c != null)
                IconButton(
                  icon: const Icon(Icons.replay),
                  onPressed: () => _c!.seekTo(Duration.zero).then((_) => _c!.play()),
                ),
              TextButton(
                onPressed: () => openStorageFile(context, 'trip-media', widget.path),
                child: Text(context.l.download),
              ),
              TextButton(onPressed: () => Navigator.pop(context), child: Text(context.l.close)),
            ]),
          ]),
        ),
      );
}

/// Map tiles (self-hosted OSM tiles in production), recoloured to the KVIN
/// noir style: light OSM tiles become a dark graphite map with readable labels.
/// (A native dark tile style on our tileserver would be sharper; see docs/design-audit.)
Widget tileLayer() => ColorFiltered(
      colorFilter: _noirTiles,
      child: TileLayer(
        urlTemplate: Config.tileUrl,
        userAgentPackageName: 'kz.avtovoz.app',
        // Review C-7: when our tile server or the network drops, failed tiles are dropped and loaded again as the map
        // moves, instead of staying blank for the whole session. No third-party fallback host (web has no CDNs).
        evictErrorTileStrategy: EvictErrorTileStrategy.notVisibleRespectMargin,
      ),
    );

// out = 171 − 0.6·luminance (+ a warm tint): white roads → near-black, dark labels → light grey.
const _noirTiles = ColorFilter.matrix(<double>[
  -0.1276, -0.4291, -0.0433, 0, 174, //
  -0.1276, -0.4291, -0.0433, 0, 171, //
  -0.1276, -0.4291, -0.0433, 0, 166, //
  0, 0, 0, 1, 0, //
]);

/// Furthest a map may zoom in when it fits a set of points: when trucks stand
/// next to each other the fit would otherwise end at street level.
const mapFitMaxZoom = 13.0;

class MapAttribution extends StatelessWidget {
  const MapAttribution({super.key});

  @override
  Widget build(BuildContext context) => Align(
        alignment: AlignmentDirectional.bottomEnd,
        child: Container(
          margin: const EdgeInsets.all(6),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: Kvin.black.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(Kvin.radiusS),
          ),
          child: const Text(Config.tileAttribution, style: TextStyle(fontSize: 11, color: Kvin.textSecondary)),
        ),
      );
}

Widget truckMarker(Color color, {String? label}) => Column(mainAxisSize: MainAxisSize.min, children: [
      if (label != null)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
          decoration: BoxDecoration(
            color: Kvin.surfaceHighest,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: color.withValues(alpha: 0.7)),
          ),
          child: Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Kvin.text)),
        ),
      const SizedBox(height: 2),
      Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: Kvin.black,
          shape: BoxShape.circle,
          border: Border.all(color: color, width: 2),
          boxShadow: [BoxShadow(color: color.withValues(alpha: 0.45), blurRadius: 10)],
        ),
        child: Icon(Icons.local_shipping, color: color, size: 17),
      ),
    ]);

/// Track polyline + current position of one trip.
class TripTrackMap extends ConsumerWidget {
  const TripTrackMap({super.key, required this.trip, this.height = 280});
  final Json trip;
  final double height;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final trackAsync = ref.watch(tripTrackProvider(trip['id'] as String));
    // Build the map once the track is known: re-creating it (new key) while tiles
    // are still loading aborts those requests and leaves grey tiles on slow networks.
    if (!trackAsync.hasValue && !trackAsync.hasError) {
      return SizedBox(height: height, child: const Center(child: CircularProgressIndicator()));
    }
    final track = trackAsync.value ?? const [];
    final pts = [for (final p in track) LatLng((p[0] as num).toDouble(), (p[1] as num).toDouble())];
    final last = trip['last_lat'] != null
        ? LatLng((trip['last_lat'] as num).toDouble(), (trip['last_lon'] as num).toDouble())
        : (pts.isNotEmpty ? pts.last : null);
    if (last == null) return SizedBox(height: 60, child: Center(child: Text(l.noPosition)));
    final bounds = pts.length > 1 ? LatLngBounds.fromPoints([...pts, last]) : null;
    return SizedBox(
      height: height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Kvin.radius),
        child: FlutterMap(
          key: ValueKey('track-${pts.length}'),
          options: MapOptions(
            initialCenter: last,
            initialZoom: 7,
            initialCameraFit:
                bounds == null ? null : CameraFit.bounds(bounds: bounds, padding: const EdgeInsets.all(40), maxZoom: mapFitMaxZoom),
          ),
          children: [
            tileLayer(),
            if (pts.length > 1)
              PolylineLayer(polylines: [Polyline(points: pts, strokeWidth: 4, color: Kvin.gold, borderStrokeWidth: 2, borderColor: Kvin.black)]),
            MarkerLayer(markers: [
              Marker(point: last, width: 40, height: 40, child: truckMarker(Kvin.goldLight)),
            ]),
            const MapAttribution(),
          ],
        ),
      ),
    );
  }
}
