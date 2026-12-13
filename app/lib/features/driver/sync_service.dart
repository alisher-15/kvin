import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:battery_plus/battery_plus.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:cross_file/cross_file.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show StorageException;

import '../../core/config.dart';
import '../../core/errors.dart';
import '../../core/storage.dart';
import '../../core/supa.dart';
import 'local_db.dart';

/// Driver-side offline engine (BR-27, BR-28, TZ 9.1):
///  * background GPS while a trip is active (Android foreground service / iOS background updates),
///  * points stored locally and sent in batches,
///  * status changes, border events and videos queued FIFO and replayed when online
///    (video is always uploaded before the status that requires it).
class TripSync {
  TripSync._();
  static final instance = TripSync._();

  LocalDb? _db;
  StreamSubscription<Position>? _posSub;
  StreamSubscription<List<ConnectivityResult>>? _connSub;
  Timer? _timer;
  bool _flushing = false;
  DateTime? _lastFlush;
  Position? _lastStored;
  DateTime? _lastStoredAt;
  Position? lastPosition;
  final _battery = Battery();

  String? activeTripId;
  final pending = ValueNotifier<int>(0);
  final tracking = ValueNotifier<bool>(false);

  /// Last business error returned by the server for a queued action (e.g. VIDEO_REQUIRED).
  final lastError = ValueNotifier<String?>(null);

  /// Bumps after every successful flush so screens can refresh server data.
  final synced = ValueNotifier<int>(0);

  Future<LocalDb> get db async => _db ??= await LocalDb.open();

  Future<void> init() async {
    final d = await db;
    activeTripId = await d.get('active_trip');
    _connSub = Connectivity().onConnectivityChanged.listen((r) {
      if (!r.contains(ConnectivityResult.none)) unawaited(flush());
    });
    _timer = Timer.periodic(Config.syncInterval, (_) => unawaited(flush()));
    await _refreshPending();
    if (activeTripId != null) await _startStream();
  }

  Future<void> dispose() async {
    await _posSub?.cancel();
    await _connSub?.cancel();
    _timer?.cancel();
  }

  // ------------------------------------------------------------------ permission
  /// Returns the current permission, requesting it if needed.
  Future<LocationPermission> ensurePermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) return LocationPermission.denied;
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
    return perm;
  }

  // ------------------------------------------------------------------ tracking
  Future<void> startTracking(String tripId) async {
    activeTripId = tripId;
    await (await db).set('active_trip', tripId);
    await _startStream();
  }

  Future<void> stopTracking() async {
    await _posSub?.cancel();
    _posSub = null;
    activeTripId = null;
    tracking.value = false;
    await (await db).set('active_trip', null);
  }

  LocationSettings _settings() {
    if (defaultTargetPlatform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: LocationAccuracy.high,
        intervalDuration: const Duration(seconds: 30),
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: 'KVIN',
          notificationText: 'GPS',
          notificationChannelName: 'Trip tracking',
          enableWakeLock: true,
          setOngoing: true,
        ),
      );
    }
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return AppleSettings(
        accuracy: LocationAccuracy.high,
        activityType: ActivityType.automotiveNavigation,
        // No distance filter: a truck standing still must keep sending a point every
        // Config.trackInterval (throttled in _onPosition), otherwise staff see "no GPS"
        // instead of "standing".
        distanceFilter: 0,
        pauseLocationUpdatesAutomatically: false,
        showBackgroundLocationIndicator: true,
        allowBackgroundLocationUpdates: true,
      );
    }
    return const LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 50);
  }

  Future<void> _startStream() async {
    await _posSub?.cancel();
    final perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
      tracking.value = false;
      return;
    }
    _posSub = Geolocator.getPositionStream(locationSettings: _settings()).listen(
      (pos) => unawaited(_onPosition(pos)),
      onError: (_) => tracking.value = false,
    );
    tracking.value = true;
  }

  Future<void> _onPosition(Position pos) async {
    final trip = activeTripId;
    if (trip == null) return;
    lastPosition = pos;
    final now = DateTime.now();
    final moved = _lastStored == null
        ? double.infinity
        : Geolocator.distanceBetween(_lastStored!.latitude, _lastStored!.longitude, pos.latitude, pos.longitude);
    final elapsed = _lastStoredAt == null ? const Duration(days: 1) : now.difference(_lastStoredAt!);
    if (elapsed < Config.trackInterval && moved < Config.trackDistanceMeters) return;
    _lastStored = pos;
    _lastStoredAt = now;
    int? bat;
    try {
      bat = await _battery.batteryLevel;
    } catch (_) {}
    await (await db).addPoint(trip, {
      't': pos.timestamp.toUtc().toIso8601String(),
      'lat': pos.latitude,
      'lon': pos.longitude,
      'acc': pos.accuracy,
      'spd': pos.speed,
      'hdg': pos.heading,
      'bat': bat,
      if (pos.isMocked) 'mck': 1,
    });
    await _refreshPending();
    if (_lastFlush == null || now.difference(_lastFlush!) >= Config.syncInterval) unawaited(flush());
  }

  Future<Position?> currentPosition() async {
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 8)),
      );
    } catch (_) {
      return lastPosition ?? await Geolocator.getLastKnownPosition();
    }
  }

  // ------------------------------------------------------------------ queue
  String _now() => DateTime.now().toUtc().toIso8601String();

  /// [loadedQty] / [sealNo]: optional fact quantity and seal number when loaded (BR-42).
  Future<void> queueStatus(String tripId, String status, {num? loadedQty, String? sealNo}) async {
    final pos = await currentPosition();
    await (await db).enqueue('status', tripId, {
      'status': status,
      'at': _now(),
      'lat': pos?.latitude,
      'lon': pos?.longitude,
      'loaded_qty': ?loadedQty,
      if (sealNo != null && sealNo.trim().isNotEmpty) 'seal_no': sealNo.trim(),
    });
    await _refreshPending();
    unawaited(flush());
  }

  /// [checkpointId]: the route's checkpoint the driver confirmed (V-1); without it the old
  /// country-only mark is sent. Items queued by older builds have no checkpoint and replay as before.
  Future<void> queueBorder(String tripId, String country, {String? checkpointId}) async {
    final pos = await currentPosition();
    await (await db).enqueue('border', tripId, {
      'country': country,
      'at': _now(),
      'lat': pos?.latitude,
      'lon': pos?.longitude,
      'checkpoint': ?checkpointId,
    });
    await _refreshPending();
    unawaited(flush());
  }

  /// Copies the recorded video into app storage (temp files may be purged) and queues it.
  Future<void> queueVideo(String tripId, String kind, XFile video, double durationS) async {
    final dir = await getApplicationDocumentsDirectory();
    final id = newId();
    final local = p.join(dir.path, 'pending_media', '$id.mp4');
    await Directory(p.dirname(local)).create(recursive: true);
    await video.saveTo(local);
    final pos = await currentPosition();
    await (await db).enqueue('media', tripId, {
      'kind': kind == 'loading' ? 'loading_video' : 'unloading_video',
      'file': local,
      'path': '$tripId/$kind/$id.mp4',
      'recorded_at': _now(),
      'lat': pos?.latitude,
      'lon': pos?.longitude,
      'duration': durationS,
    });
    await _refreshPending();
  }

  /// Waybill / CMR photo (BR-26 rev.): same offline queue as the video, sent before the status.
  Future<void> queuePhoto(String tripId, String kind, XFile photo) async {
    final dir = await getApplicationDocumentsDirectory();
    final id = newId();
    final local = p.join(dir.path, 'pending_media', '$id.jpg');
    await Directory(p.dirname(local)).create(recursive: true);
    await photo.saveTo(local);
    final pos = await currentPosition();
    await (await db).enqueue('media', tripId, {
      'kind': kind == 'loading' ? 'loading_waybill' : 'unloading_waybill',
      'file': local,
      'path': '$tripId/$kind/waybill_$id.jpg',
      'content_type': 'image/jpeg',
      'recorded_at': _now(),
      'lat': pos?.latitude,
      'lon': pos?.longitude,
    });
    await _refreshPending();
  }

  /// Latest queued (not yet sent) status for the trip, to show optimistic UI.
  Future<String?> queuedStatus(String tripId) async {
    final items = await (await db).outbox();
    String? s;
    for (final i in items) {
      if (i['trip_id'] == tripId && i['kind'] == 'status') {
        s = (jsonDecode(i['payload'] as String) as Map)['status'] as String?;
      }
    }
    return s;
  }

  /// Checkpoints with a queued (not yet sent) border mark, so the trip screen stops asking.
  Future<Set<String>> queuedCheckpoints(String tripId) async {
    final items = await (await db).outbox();
    return {
      for (final i in items)
        if (i['trip_id'] == tripId && i['kind'] == 'border')
          if ((jsonDecode(i['payload'] as String) as Map)['checkpoint'] case final String c) c
    };
  }

  Future<bool> hasQueuedMedia(String tripId, String kind) async {
    final items = await (await db).outbox();
    return items.any((i) =>
        i['trip_id'] == tripId &&
        i['kind'] == 'media' &&
        (jsonDecode(i['payload'] as String) as Map)['kind'] == kind);
  }

  // ------------------------------------------------------------------ sending
  Future<void> flush() async {
    if (_flushing || sb.auth.currentSession == null) return;
    _flushing = true;
    _lastFlush = DateTime.now();
    var sentSomething = false;
    try {
      final d = await db;
      for (final item in await d.outbox()) {
        final id = item['id'] as int;
        try {
          await _send(item);
          await d.removeOutbox(id);
          sentSomething = true;
        } catch (e) {
          if (isNetworkError(e)) return; // keep order, retry later
          final code = businessCode(e) ?? (e is _PermanentError ? e.code : null);
          if (code != null) {
            lastError.value = code; // permanent business error: drop and tell the user
            await d.removeOutbox(id);
            continue;
          }
          await d.markOutboxError(id, e.toString());
          return;
        }
      }
      for (final tripId in await d.tripsWithPoints()) {
        while (true) {
          final batch = await d.pendingPoints(tripId);
          if (batch.isEmpty) break;
          try {
            await rpc('ingest_locations', {
              'p_trip': tripId,
              'p_points': [
                for (final r in batch)
                  {
                    't': r['t'],
                    'lat': r['lat'],
                    'lon': r['lon'],
                    'acc': r['acc'],
                    'spd': r['spd'],
                    'hdg': r['hdg'],
                    'bat': r['bat'],
                    if (r['mck'] == 1) 'mck': true,
                  }
              ],
            });
            await d.deletePoints([for (final r in batch) r['id'] as int]);
            sentSomething = true;
          } catch (e) {
            final code = businessCode(e);
            if (code == 'TRACKING_INACTIVE' || code == 'NOT_FOUND') {
              await d.deleteTripPoints(tripId);
              break;
            }
            return;
          }
        }
      }
    } finally {
      _flushing = false;
      await _refreshPending();
      if (sentSomething) synced.value++;
    }
  }

  Future<void> _send(Map<String, Object?> item) async {
    final trip = item['trip_id'] as String;
    final p = (jsonDecode(item['payload'] as String) as Map).cast<String, dynamic>();
    switch (item['kind']) {
      case 'status':
        await rpc('driver_set_trip_status', {
          'p_trip': trip,
          'p_status': p['status'],
          'p_at': p['at'],
          'p_lat': p['lat'],
          'p_lon': p['lon'],
          if (p['loaded_qty'] != null) 'p_loaded_qty': p['loaded_qty'],
          if (p['seal_no'] != null) 'p_seal_no': p['seal_no'],
        });
        if (p['status'] == 'unloaded' && activeTripId == trip) await stopTracking();
      case 'border':
        await rpc('driver_log_border', {
          'p_trip': trip,
          'p_country': p['country'],
          'p_at': p['at'],
          'p_lat': p['lat'],
          'p_lon': p['lon'],
          if (p['checkpoint'] != null) 'p_checkpoint': p['checkpoint'],
        });
      case 'media':
        final file = File(p['file'] as String);
        final isPhoto = (p['kind'] as String).endsWith('_waybill');
        if (!await file.exists()) throw _PermanentError(isPhoto ? 'WAYBILL_REQUIRED' : 'VIDEO_REQUIRED');
        try {
          await uploadBytes('trip-media', p['path'] as String, await file.readAsBytes(),
              contentType: (p['content_type'] as String?) ?? 'video/mp4');
        } on StorageException catch (e) {
          // Uploaded by a previous attempt whose RPC call then failed: files are immutable, just register it.
          final duplicate = e.statusCode == '409' || e.message.toLowerCase().contains('exists');
          // Storage refuses by policy (the trip left the upload window while the phone was offline, or the file
          // limit is reached): retrying never helps, so drop the item instead of blocking the whole queue.
          final refused = e.statusCode == '403' || e.message.toLowerCase().contains('row-level security');
          // Storage may check the policy before it notices the file is already there: register it then.
          if (refused && !await _alreadyUploaded(p['path'] as String)) throw const _PermanentError('INVALID_STATE');
          if (!duplicate && !refused) rethrow;
        }
        await rpc('driver_add_media', {
          'p_trip': trip,
          'p_kind': p['kind'],
          'p_path': p['path'],
          'p_recorded_at': p['recorded_at'],
          'p_lat': p['lat'],
          'p_lon': p['lon'],
          'p_duration': p['duration'],
          'p_size': await file.length(),
        });
        try {
          await file.delete();
        } catch (_) {}
    }
  }

  Future<bool> _alreadyUploaded(String path) async {
    try {
      return await sb.storage.from('trip-media').exists(path);
    } catch (e) {
      if (isNetworkError(e)) rethrow; // offline: keep the item and retry later
      return false;
    }
  }

  Future<void> _refreshPending() async {
    final d = await db;
    pending.value = await d.outboxCount() + await d.pointsCount();
  }
}

class _PermanentError implements Exception {
  const _PermanentError(this.code);
  final String code;
}
