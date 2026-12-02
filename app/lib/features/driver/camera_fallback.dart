import 'dart:convert';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/storage.dart' show newId;
import '../../core/widgets.dart';

/// Why the in-app camera cannot be used.
enum CameraIssue { unavailable, denied }

/// Opens the back camera or tells why it is impossible (no camera on a simulator / access denied).
Future<(CameraController?, CameraIssue?)> openBackCamera({required bool audio}) async {
  try {
    final cams = await availableCameras();
    if (cams.isEmpty) return (null, CameraIssue.unavailable);
    final back = cams.firstWhere((c) => c.lensDirection == CameraLensDirection.back, orElse: () => cams.first);
    final c = CameraController(back, ResolutionPreset.high, enableAudio: audio, imageFormatGroup: ImageFormatGroup.jpeg);
    await c.initialize();
    return (c, null);
  } on CameraException catch (e) {
    final denied = e.code.contains('AccessDenied') || e.code.contains('Restricted');
    return (null, denied ? CameraIssue.denied : CameraIssue.unavailable);
  } catch (_) {
    return (null, CameraIssue.unavailable);
  }
}

/// Clear message instead of a dead end. In debug builds (simulator) a test file can be used instead.
class CameraProblem extends StatelessWidget {
  const CameraProblem({super.key, required this.issue, this.onTestFile, this.photo = false});
  final CameraIssue issue;
  final bool photo;
  final VoidCallback? onTestFile;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(issue == CameraIssue.denied || photo ? Icons.no_photography_outlined : Icons.videocam_off_outlined,
              size: 56, color: Colors.white70),
          const SizedBox(height: 12),
          Text(issue == CameraIssue.denied ? l.cameraDenied : l.cameraUnavailable,
              textAlign: TextAlign.center, style: const TextStyle(color: Colors.white)),
          const SizedBox(height: 16),
          if (issue == CameraIssue.denied)
            FilledButton(onPressed: Geolocator.openAppSettings, child: Text(l.openSettings)),
          if (kDebugMode && onTestFile != null) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: Colors.white),
              icon: const Icon(Icons.bug_report_outlined),
              label: Text(l.debugTestFile),
              onPressed: onTestFile,
            ),
          ],
        ]),
      ),
    );
  }
}

// Debug-only placeholders (a simulator has no camera). Never offered in release builds.
const _jpeg1x1 =
    '/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAgGBgcGBQgHBwcJCQgKDBQNDAsLDBkSEw8UHRofHh0aHBwgJC4nICIsIxwcKDcpLDAxNDQ0Hyc5PTgyPC4zNDL/wAALCAABAAEBAREA/8QAFAABAAAAAAAAAAAAAAAAAAAACf/EABQQAQAAAAAAAAAAAAAAAAAAAAD/2gAIAQEAAD8AKp//2Q==';

Future<XFile> debugTestFile({required bool video}) async {
  final dir = await getTemporaryDirectory();
  final path = p.join(dir.path, 'debug_${newId()}.${video ? 'mp4' : 'jpg'}');
  final bytes = video
      ? <int>[0, 0, 0, 0x18, ...ascii.encode('ftypmp42'), ...List.filled(12, 0)]
      : base64Decode(_jpeg1x1);
  await File(path).writeAsBytes(bytes);
  return XFile(path);
}
