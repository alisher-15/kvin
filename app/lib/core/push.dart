import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'supa.dart';

/// Registers this device for push notifications (D-14, C-7).
///
/// Works once the Firebase project files are added (see docs/STORE_RELEASE.md):
///   android/app/google-services.json + Gradle plugin, ios/Runner/GoogleService-Info.plist.
/// Until then the call is a no-op and notifications are still delivered in-app via Realtime.
/// On the web push is not used (FCM web would load Google scripts that are blocked in Iran).
abstract final class Push {
  static bool _started = false;
  static StreamSubscription<String>? _refresh;

  static Future<void> register() async {
    if (kIsWeb || _started) return;
    _started = true;
    try {
      if (Firebase.apps.isEmpty) await Firebase.initializeApp();
      final fm = FirebaseMessaging.instance;
      await fm.requestPermission();
      // FCM v17 API: tokens (initial and refreshed) arrive on onRegistered after register().
      _refresh = fm.onRegistered.listen(_save);
      await fm.register();
    } catch (e) {
      _started = false;
      debugPrint('Push disabled: $e');
    }
  }

  static Future<void> unregister() async {
    await _refresh?.cancel();
    _refresh = null;
    _started = false;
  }

  static Future<void> _save(String token) async {
    final platform = defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';
    await rpc('register_device_token', {'p_token': token, 'p_platform': platform});
  }
}
