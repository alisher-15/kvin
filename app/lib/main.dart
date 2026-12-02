import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/config.dart';
import 'core/notification_text.dart';
import 'core/session.dart';
import 'features/driver/sync_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: Config.supabaseUrl, publishableKey: Config.supabaseAnonKey);
  final prefs = await SharedPreferences.getInstance();
  await NotificationTexts.load();
  if (Config.screenshotMode) TripSync.instance.tracking.value = true;
  if (!kIsWeb) {
    // Resume GPS tracking and the offline queue after an app restart.
    await TripSync.instance.init();
  }
  runApp(ProviderScope(
    overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
    child: const AvtovozApp(),
  ));
}
