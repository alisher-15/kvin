import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/push.dart';
import 'core/router.dart';
import 'core/session.dart';
import 'l10n/gen/app_localizations.dart';

const _seed = Color(0xFF0B5CAD);

ThemeData _theme(Brightness b, String lang) {
  final scheme = ColorScheme.fromSeed(seedColor: _seed, brightness: b);
  // Vazirmatn renders Persian; Noto Sans covers Latin + Cyrillic (incl. Kazakh letters).
  final family = lang == 'fa' ? 'Vazirmatn' : 'NotoSans';
  final fallback = lang == 'fa' ? const ['NotoSans'] : const ['Vazirmatn'];
  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    fontFamily: family,
    fontFamilyFallback: fallback,
    inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
    cardTheme: const CardThemeData(elevation: 0.5),
    visualDensity: VisualDensity.standard,
  );
}

class AvtovozApp extends ConsumerWidget {
  const AvtovozApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final locale = ref.watch(localeProvider);
    // Register the device for push once a profile is loaded; forget it on sign-out.
    ref.listen(profileProvider, (_, next) {
      if (next.value != null) {
        Push.register();
      } else if (!next.isLoading) {
        Push.unregister();
      }
    });
    return MaterialApp.router(
      title: 'Avtovoz',
      debugShowCheckedModeBanner: false,
      routerConfig: router,
      locale: locale,
      supportedLocales: L.supportedLocales,
      localizationsDelegates: const [L.delegate, ...GlobalMaterialLocalizations.delegates],
      theme: _theme(Brightness.light, locale.languageCode),
      darkTheme: _theme(Brightness.dark, locale.languageCode),
    );
  }
}
