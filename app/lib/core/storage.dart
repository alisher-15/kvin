import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import 'supa.dart';

const _uuid = Uuid();

String newId() => _uuid.v4();

String mimeFor(String name) {
  final ext = name.split('.').last.toLowerCase();
  return switch (ext) {
    'jpg' || 'jpeg' => 'image/jpeg',
    'png' => 'image/png',
    'webp' => 'image/webp',
    'heic' => 'image/heic',
    'pdf' => 'application/pdf',
    'mp4' => 'video/mp4',
    'mov' => 'video/quicktime',
    'xlsx' => 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    _ => 'application/octet-stream',
  };
}

String extOf(String name) {
  final i = name.lastIndexOf('.');
  return i < 0 ? 'bin' : name.substring(i + 1).toLowerCase();
}

/// Uploads bytes to a private bucket and returns the storage path.
Future<String> uploadBytes(String bucket, String path, Uint8List bytes, {String? contentType}) async {
  await sb.storage.from(bucket).uploadBinary(
        path,
        bytes,
        // Files are immutable (B-1): every upload goes to a new unique path.
        fileOptions: FileOptions(contentType: contentType ?? mimeFor(path)),
      );
  return path;
}

final _signedCache = <String, (String, DateTime)>{};

/// Short-lived signed URL (TZ 9.5: TTL <= 1 h), cached for 50 minutes.
Future<String> signedUrl(String bucket, String path) async {
  final key = '$bucket/$path';
  final hit = _signedCache[key];
  if (hit != null && hit.$2.isAfter(DateTime.now())) return hit.$1;
  final url = await sb.storage.from(bucket).createSignedUrl(path, 3600);
  _signedCache[key] = (url, DateTime.now().add(const Duration(minutes: 50)));
  return url;
}

class LocalFile {
  LocalFile(this.name, this.bytes);
  final String name;
  final Uint8List bytes;
}

const docExtensions = ['jpg', 'jpeg', 'png', 'heic', 'webp', 'pdf'];

Future<List<LocalFile>> pickFiles({List<String> extensions = docExtensions, bool multiple = true}) async {
  final out = <LocalFile>[];
  if (multiple) {
    final files = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: extensions);
    for (final f in files) {
      out.add(LocalFile(f.name, await f.readAsBytes()));
    }
  } else {
    final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: extensions);
    if (f != null) out.add(LocalFile(f.name, await f.readAsBytes()));
  }
  return out;
}

/// Saves a generated file (Excel/PDF): browser download on web, save dialog on mobile.
Future<void> saveBytes(String fileName, Uint8List bytes, String mimeType) async {
  await FilePicker.saveFile(fileName: fileName, bytes: bytes, mimeType: mimeType);
}
