import 'dart:io';

import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets.dart';

/// BR-26 (rev.): 1..[max] photos of the waybill / CMR with the in-app camera (no gallery).
/// Returns the photos; they go to the same offline queue as the video.
class WaybillCaptureScreen extends StatefulWidget {
  const WaybillCaptureScreen({super.key, required this.title, this.max = 4});
  final String title;
  final int max;

  @override
  State<WaybillCaptureScreen> createState() => _WaybillCaptureScreenState();
}

class _WaybillCaptureScreenState extends State<WaybillCaptureScreen> {
  CameraController? _camera;
  final _photos = <XFile>[];
  Object? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _initCamera();
  }

  Future<void> _initCamera() async {
    try {
      final cams = await availableCameras();
      final back = cams.firstWhere((c) => c.lensDirection == CameraLensDirection.back, orElse: () => cams.first);
      final c = CameraController(back, ResolutionPreset.high, enableAudio: false, imageFormatGroup: ImageFormatGroup.jpeg);
      await c.initialize();
      if (!mounted) return;
      setState(() => _camera = c);
    } catch (e) {
      setState(() => _error = e);
    }
  }

  Future<void> _shoot() async {
    if (_busy || _photos.length >= widget.max) return;
    setState(() => _busy = true);
    try {
      final x = await _camera!.takePicture();
      setState(() => _photos.add(x));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _camera?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final full = _photos.length >= widget.max;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(title: Text(widget.title)),
      body: _error != null
          ? Center(child: Text(l.errorGeneric, style: const TextStyle(color: Colors.white)))
          : _camera == null
              ? const Center(child: CircularProgressIndicator())
              : Column(children: [
                  Expanded(child: Center(child: CameraPreview(_camera!))),
                  Container(
                    color: Colors.black,
                    padding: const EdgeInsets.all(12),
                    child: SafeArea(
                      top: false,
                      child: Column(children: [
                        Text(l.waybillHint('${widget.max}'),
                            style: const TextStyle(color: Colors.white), textAlign: TextAlign.center),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 72,
                          child: ListView(scrollDirection: Axis.horizontal, children: [
                            for (var i = 0; i < _photos.length; i++)
                              Padding(
                                padding: const EdgeInsetsDirectional.only(end: 8),
                                child: Stack(children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(6),
                                    child: Image.file(File(_photos[i].path), width: 72, height: 72, fit: BoxFit.cover),
                                  ),
                                  PositionedDirectional(
                                    top: 0,
                                    end: 0,
                                    child: InkWell(
                                      onTap: () => setState(() => _photos.removeAt(i)),
                                      child: const CircleAvatar(
                                          radius: 11, backgroundColor: Colors.black54, child: Icon(Icons.close, size: 14)),
                                    ),
                                  ),
                                ]),
                              ),
                          ]),
                        ),
                        const SizedBox(height: 8),
                        Row(children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(foregroundColor: Colors.white),
                              icon: const Icon(Icons.photo_camera),
                              label: Text('${l.takePhoto} (${_photos.length}/${widget.max})'),
                              onPressed: full || _busy ? null : _shoot,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: FilledButton(
                              onPressed: _photos.isEmpty ? null : () => Navigator.pop(context, List<XFile>.of(_photos)),
                              child: Text(l.photosDone),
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
