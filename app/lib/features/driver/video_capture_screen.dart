import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../core/config.dart';
import '../../core/widgets.dart';
import 'camera_fallback.dart';

class RecordedVideo {
  RecordedVideo(this.file, this.seconds);
  final XFile file;
  final double seconds;
}

/// BR-26: in-app camera only (no gallery), auto-stop at 15 seconds, preview + retake.
class VideoCaptureScreen extends StatefulWidget {
  const VideoCaptureScreen({super.key, required this.title});
  final String title;

  @override
  State<VideoCaptureScreen> createState() => _VideoCaptureScreenState();
}

class _VideoCaptureScreenState extends State<VideoCaptureScreen> {
  CameraController? _camera;
  VideoPlayerController? _player;
  XFile? _result;
  Timer? _ticker;
  DateTime? _startedAt;
  double _seconds = 0;
  CameraIssue? _issue;

  @override
  void initState() {
    super.initState();
    _initCamera();
  }

  Future<void> _initCamera() async {
    final (c, issue) = await openBackCamera(audio: true);
    if (!mounted) {
      await releaseCamera(c);
      return;
    }
    setState(() {
      _camera = c;
      _issue = issue;
    });
  }

  Future<void> _start() async {
    await _camera!.startVideoRecording();
    _startedAt = DateTime.now();
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) {
      final s = DateTime.now().difference(_startedAt!).inMilliseconds / 1000;
      setState(() => _seconds = s);
      if (s >= Config.maxVideoSeconds) _stop();
    });
    setState(() {});
  }

  Future<void> _stop() async {
    _ticker?.cancel();
    if (!(_camera?.value.isRecordingVideo ?? false)) return;
    final file = await _camera!.stopVideoRecording();
    _seconds = DateTime.now().difference(_startedAt!).inMilliseconds / 1000;
    final player = VideoPlayerController.file(File(file.path));
    await player.initialize();
    await player.setLooping(true);
    await player.play();
    setState(() {
      _result = file;
      _player = player;
    });
  }

  Future<void> _retake() async {
    await _player?.dispose();
    setState(() {
      _player = null;
      _result = null;
      _seconds = 0;
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    releaseCamera(_camera);
    _player?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final recording = _camera?.value.isRecordingVideo ?? false;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(title: Text(widget.title)),
      body: _issue != null
          ? CameraProblem(
              issue: _issue!,
              onTestFile: () async {
                final f = await debugTestFile(video: true);
                if (context.mounted) Navigator.pop(context, RecordedVideo(f, 3));
              })
          : _camera == null
              ? const Center(child: CircularProgressIndicator())
              : Column(children: [
                  Expanded(
                    child: Center(
                      child: _player != null
                          ? AspectRatio(aspectRatio: _player!.value.aspectRatio, child: VideoPlayer(_player!))
                          : CameraPreview(_camera!),
                    ),
                  ),
                  Container(
                    color: Colors.black,
                    padding: const EdgeInsets.all(16),
                    child: SafeArea(
                      top: false,
                      child: Column(children: [
                        Text(
                          recording ? l.recording(_seconds.toStringAsFixed(0)) : l.videoHint,
                          style: const TextStyle(color: Colors.white),
                          textAlign: TextAlign.center,
                        ),
                        if (recording)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: LinearProgressIndicator(value: _seconds / Config.maxVideoSeconds),
                          ),
                        const SizedBox(height: 12),
                        if (_result == null)
                          FilledButton.icon(
                            style: FilledButton.styleFrom(backgroundColor: recording ? Colors.red : null),
                            icon: Icon(recording ? Icons.stop : Icons.fiber_manual_record),
                            label: Text(recording ? l.stopRecording : l.startRecording),
                            onPressed: recording ? _stop : _start,
                          )
                        else
                          Row(children: [
                            Expanded(
                              child: OutlinedButton(
                                style: OutlinedButton.styleFrom(foregroundColor: Colors.white),
                                onPressed: _retake,
                                child: Text(l.retake),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: FilledButton(
                                onPressed: () {
                                  // Free the capture session now: the waybill camera opens right after this pop.
                                  final cam = _camera;
                                  _camera = null;
                                  unawaited(_player?.pause());
                                  releaseCamera(cam);
                                  Navigator.pop(context, RecordedVideo(_result!, _seconds));
                                },
                                child: Text(l.useVideo),
                              ),
                            ),
                          ]),
                      ]),
                    ),
                  ),
                ]),
    );
  }
}
