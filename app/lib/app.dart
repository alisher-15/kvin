import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/push.dart';
import 'core/router.dart';
import 'core/session.dart';
import 'core/theme.dart';
import 'l10n/gen/app_localizations.dart';

class AvtovozApp extends ConsumerWidget {
  const AvtovozApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final locale = ref.watch(localeProvider);
    // Register the device for push once a profile is loaded; forget it on sign-out.
    ref.listen(profileProvider, (_, next) {
      final profile = next.value;
      if (profile != null) {
        // A tap on a push opens what it is about (a new order for the driver who can take it first).
        Push.register(onOpen: (data) {
          final target = notificationTarget(profile.role, data);
          if (target != null) router.push(target);
        });
      } else if (!next.isLoading) {
        Push.unregister();
      }
    });
    return MaterialApp.router(
      title: 'KVIN',
      debugShowCheckedModeBanner: false,
      routerConfig: router,
      locale: locale,
      supportedLocales: L.supportedLocales,
      localizationsDelegates: const [L.delegate, ...GlobalMaterialLocalizations.delegates],
      // KVIN is dark-only by design (black, gold, silver).
      theme: kvinTheme(locale.languageCode),
      darkTheme: kvinTheme(locale.languageCode),
      themeMode: ThemeMode.dark,
    );
  }
}
