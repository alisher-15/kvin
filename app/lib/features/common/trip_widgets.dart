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
import 'trip_data.dart';


/// Status chip for a trip.
class TripStatusChip extends StatelessWidget {
  const TripStatusChip(this.status, {super.key});
  final String? status;

  @override
  Widget build(BuildContext context) => StatusChip(tripStatusLabel(context.l, status), statusColor(status));
}

/// Trip timeline: statuses, borders, manual changes (TZ 6.3 A-11, C-4).
class TripTimeline extends ConsumerWidget {
  const TripTimeline(this.tripId, {super.key});
  final String tripId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    return AsyncBody(
      value: ref.watch(tripEventsProvider(tripId)),
      data: (events) => events.isEmpty
          ? Text(l.noData)
          : Column(children: [
              for (final e in events)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    e['type'] == 'border'
                        ? Icons.flag_outlined
                        : e['type'] == 'manual'
                            ? Icons.edit_note
                            : Icons.radio_button_checked,
                    color: statusColor(e['status'] as String?),
                  ),
                  title: Text(e['type'] == 'border'
                      ? l.borderEvent(e['country_code'] as String? ?? '')
                      : tripStatusLabel(l, e['status'] as String?)),
                  subtitle: Text([
                    fmtDateTime(parseTs(e['at']), context.lang),
                    if (e['note'] != null && e['note'] != '') e['note'],
                  ].join(' · ')),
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
          ? Text(l.noCarsYet)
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
          ? Text(l.noData)
          : Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              for (final m in media)
                if (m['kind'] == 'dispute_photo')
                  StorageThumb('trip-media', m['storage_path'] as String)
                else if ((m['kind'] as String).endsWith('_waybill'))
                  Tooltip(
                    message: '${m['kind'] == 'loading_waybill' ? l.loadingWaybill : l.unloadingWaybill} · '
                        '${fmtDateTime(parseTs(m['recorded_at']), context.lang)}',
                    child: Stack(children: [
                      StorageThumb('trip-media', m['storage_path'] as String, size: 84),
                      PositionedDirectional(
                        start: 4,
                        bottom: 4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                          decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(4)),
                          child: Text(m['kind'] == 'loading_waybill' ? 'CMR ↑' : 'CMR ↓',
                              style: const TextStyle(color: Colors.white, fontSize: 10)),
                        ),
                      ),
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

/// Map tiles (self-hosted OSM tiles in production).
TileLayer tileLayer() => TileLayer(urlTemplate: Config.tileUrl, userAgentPackageName: 'kz.avtovoz.app');

class MapAttribution extends StatelessWidget {
  const MapAttribution({super.key});

  @override
  Widget build(BuildContext context) => Align(
        alignment: AlignmentDirectional.bottomEnd,
        child: Container(
          color: Colors.white70,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: const Text(Config.tileAttribution, style: TextStyle(fontSize: 10, color: Colors.black87)),
        ),
      );
}

Widget truckMarker(Color color, {String? label}) => Column(mainAxisSize: MainAxisSize.min, children: [
      if (label != null)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(4)),
          child: Text(label, style: const TextStyle(fontSize: 10, color: Colors.black)),
        ),
      Icon(Icons.local_shipping, color: color, size: 30),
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
        borderRadius: BorderRadius.circular(12),
        child: FlutterMap(
          key: ValueKey('track-${pts.length}'),
          options: MapOptions(
            initialCenter: last,
            initialZoom: 7,
            initialCameraFit:
                bounds == null ? null : CameraFit.bounds(bounds: bounds, padding: const EdgeInsets.all(32)),
          ),
          children: [
            tileLayer(),
            if (pts.length > 1)
              PolylineLayer(polylines: [Polyline(points: pts, strokeWidth: 4, color: const Color(0xFF0B5CAD))]),
            MarkerLayer(markers: [
              Marker(point: last, width: 90, height: 50, child: truckMarker(const Color(0xFFC62828))),
            ]),
            const MapAttribution(),
          ],
        ),
      ),
    );
  }
}
