import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/session.dart';
import '../../core/theme.dart';

/// G-6: large text and high contrast for the driver (cab, sun glare). Stored on the device,
/// both off by default; the theme stays dark.
class DisplayPrefs {
  const DisplayPrefs({this.bigFont = false, this.highContrast = false});
  final bool bigFont, highContrast;
}

class DisplayPrefsController extends Notifier<DisplayPrefs> {
  static const _font = 'driver_big_font';
  static const _contrast = 'driver_high_contrast';

  @override
  DisplayPrefs build() {
    final p = ref.read(sharedPrefsProvider);
    return DisplayPrefs(bigFont: p.getBool(_font) ?? false, highContrast: p.getBool(_contrast) ?? false);
  }

  Future<void> setBigFont(bool v) async {
    state = DisplayPrefs(bigFont: v, highContrast: state.highContrast);
    await ref.read(sharedPrefsProvider).setBool(_font, v);
  }

  Future<void> setHighContrast(bool v) async {
    state = DisplayPrefs(bigFont: state.bigFont, highContrast: v);
    await ref.read(sharedPrefsProvider).setBool(_contrast, v);
  }
}

final displayPrefsProvider = NotifierProvider<DisplayPrefsController, DisplayPrefs>(DisplayPrefsController.new);

/// Wraps a driver screen: text 1.2× larger and brighter secondary text when switched on.
class DriverDisplay extends ConsumerWidget {
  const DriverDisplay({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(displayPrefsProvider);
    var w = child;
    if (prefs.highContrast) {
      w = Theme(data: highContrastTheme(Theme.of(context)), child: HighContrast(enabled: true, child: w));
    }
    if (prefs.bigFont) {
      final mq = MediaQuery.of(context);
      final base = mq.textScaler.scale(100) / 100;
      w = MediaQuery(data: mq.copyWith(textScaler: TextScaler.linear((base * 1.2).clamp(1.0, 2.4))), child: w);
    }
    return w;
  }
}
