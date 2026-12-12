import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// KVIN design tokens: black, gold and silver from the company badge.
///
/// The product is dark-only (customer requirement). Every colour used in the
/// UI comes from here — never write `Color(0x…)` or `Colors.*` in a screen.
abstract final class Kvin {
  // Surfaces, from the page up. Depth is shown by lighter surfaces and hairline
  // borders, not by shadows (shadows are invisible on black).
  static const black = Color(0xFF0A0A0B);
  static const surface = Color(0xFF121214);
  static const surfaceHigh = Color(0xFF18181B);
  static const surfaceHighest = Color(0xFF202024);
  static const hairline = Color(0xFF26262B);
  static const hairlineStrong = Color(0xFF34343A);

  // Text.
  static const text = Color(0xFFF2F0EA); // warm white, 16:1 on surface
  static const textSecondary = Color(0xFFA7A49C); // 7.5:1
  static const textMuted = Color(0xFF8A877F); // 5:1, hints and metadata only

  // Brand metals.
  static const gold = Color(0xFFD4A63E);
  static const goldLight = Color(0xFFF0CF6A);
  static const goldDeep = Color(0xFF9C7524);
  static const onGold = Color(0xFF1A1407);
  static const silver = Color(0xFFC9CDD3);

  // Semantic status tones. All ≥ 6:1 on [surface] (WCAG AA for small text).
  static const success = Color(0xFF5DD39E);
  static const warning = Color(0xFFFF9F43);
  static const danger = Color(0xFFFF6B6B);
  static const info = Color(0xFF7AB2FF);
  static const neutral = Color(0xFFA1A1AA);
  static const money = Color(0xFFB79CFF); // deposits, manual distribution
  static const teal = Color(0xFF4FD1C5); // refunds

  // Shape and spacing scale.
  static const radiusS = 8.0;
  static const radius = 12.0;
  static const radiusL = 16.0;
  static const space = [0.0, 4.0, 8.0, 12.0, 16.0, 24.0, 32.0];

  // Motion (emil-design-eng: strong ease-out for UI, < 300 ms).
  static const easeOut = Cubic(0.23, 1, 0.32, 1);
  static const easeInOut = Cubic(0.77, 0, 0.175, 1);
  static const fast = Duration(milliseconds: 160);
  static const medium = Duration(milliseconds: 220);

  /// Thin gold→silver border used on hero surfaces (login card, focus states).
  static const metalGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [goldLight, gold, silver],
    stops: [0, 0.45, 1],
  );

  /// Numbers that tick (timers, money, counts) keep their width.
  static const tabular = [FontFeature.tabularFigures()];
}

/// G-6: brighter secondary and muted text for drivers in the sun. Off by default; the driver
/// turns it on in the profile and [HighContrast] carries it down the driver's screens.
class HighContrast extends InheritedWidget {
  const HighContrast({super.key, required this.enabled, required super.child});
  final bool enabled;

  static const secondary = Color(0xFFDAD7CF); // 12:1 on surface
  static const muted = Color(0xFFC2BEB5); // 9:1

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<HighContrast>()?.enabled ?? false;

  @override
  bool updateShouldNotify(HighContrast old) => old.enabled != enabled;
}

/// Secondary text colour, brighter under [HighContrast].
Color secondaryText(BuildContext context) => HighContrast.of(context) ? HighContrast.secondary : Kvin.textSecondary;

/// Muted (metadata) text colour, brighter under [HighContrast].
Color mutedText(BuildContext context) => HighContrast.of(context) ? HighContrast.muted : Kvin.textMuted;

/// The theme with brighter secondary text (G-6), for the driver's screens.
ThemeData highContrastTheme(ThemeData t) => t.copyWith(
      colorScheme: t.colorScheme.copyWith(onSurfaceVariant: HighContrast.secondary, outline: Kvin.silver),
      textTheme: t.textTheme.copyWith(
        bodySmall: t.textTheme.bodySmall?.copyWith(color: HighContrast.secondary),
        labelMedium: t.textTheme.labelMedium?.copyWith(color: HighContrast.secondary),
      ),
      listTileTheme: t.listTileTheme.copyWith(
        iconColor: HighContrast.secondary,
        subtitleTextStyle: const TextStyle(color: HighContrast.secondary),
      ),
      iconTheme: t.iconTheme.copyWith(color: HighContrast.secondary),
      dividerTheme: t.dividerTheme.copyWith(color: Kvin.hairlineStrong),
      inputDecorationTheme: t.inputDecorationTheme.copyWith(
        labelStyle: const TextStyle(color: HighContrast.secondary),
        hintStyle: const TextStyle(color: HighContrast.muted),
      ),
    );

ThemeData kvinTheme(String lang) {
  // Vazirmatn renders Persian; Noto Sans covers Latin + Cyrillic (incl. Kazakh letters).
  final family = lang == 'fa' ? 'Vazirmatn' : 'NotoSans';
  final fallback = lang == 'fa' ? const ['NotoSans'] : const ['Vazirmatn'];

  const scheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Kvin.gold,
    onPrimary: Kvin.onGold,
    primaryContainer: Color(0xFF2A2210),
    onPrimaryContainer: Kvin.goldLight,
    secondary: Kvin.silver,
    onSecondary: Kvin.black,
    secondaryContainer: Kvin.surfaceHighest,
    onSecondaryContainer: Kvin.text,
    tertiary: Kvin.info,
    onTertiary: Kvin.black,
    error: Kvin.danger,
    onError: Kvin.black,
    errorContainer: Color(0xFF3A1416),
    onErrorContainer: Color(0xFFFFB3B3),
    surface: Kvin.black,
    onSurface: Kvin.text,
    onSurfaceVariant: Kvin.textSecondary,
    surfaceContainerLowest: Kvin.black,
    surfaceContainerLow: Kvin.surface,
    surfaceContainer: Kvin.surface,
    surfaceContainerHigh: Kvin.surfaceHigh,
    surfaceContainerHighest: Kvin.surfaceHighest,
    outline: Kvin.hairlineStrong,
    outlineVariant: Kvin.hairline,
    inverseSurface: Kvin.text,
    onInverseSurface: Kvin.black,
    inversePrimary: Kvin.goldDeep,
    shadow: Colors.black,
    scrim: Colors.black,
    surfaceTint: Colors.transparent,
  );

  final base = ThemeData(colorScheme: scheme, useMaterial3: true, fontFamily: family, fontFamilyFallback: fallback);
  final t = base.textTheme;
  // Apple typography rule: tighter tracking as size grows, heavier headings, looser body.
  final text = t.copyWith(
    displaySmall: t.displaySmall?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.8, height: 1.1),
    headlineMedium: t.headlineMedium?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.6, height: 1.15),
    headlineSmall: t.headlineSmall?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.4, height: 1.2),
    titleLarge: t.titleLarge?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.3),
    titleMedium: t.titleMedium?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.1),
    titleSmall: t.titleSmall?.copyWith(fontWeight: FontWeight.w700),
    bodyLarge: t.bodyLarge?.copyWith(height: 1.45),
    bodyMedium: t.bodyMedium?.copyWith(height: 1.45),
    bodySmall: t.bodySmall?.copyWith(color: Kvin.textSecondary, height: 1.4),
    labelLarge: t.labelLarge?.copyWith(fontWeight: FontWeight.w700, letterSpacing: 0.2),
    labelMedium: t.labelMedium?.copyWith(fontWeight: FontWeight.w400, letterSpacing: 0.3),
    labelSmall: t.labelSmall?.copyWith(fontWeight: FontWeight.w600, letterSpacing: 0.6),
  ).apply(bodyColor: Kvin.text, displayColor: Kvin.text);

  final r = BorderRadius.circular(Kvin.radius);
  final shapeR = RoundedRectangleBorder(borderRadius: r);
  const buttonPadding = EdgeInsets.symmetric(horizontal: 20, vertical: 14);
  const minButton = Size(64, 48);

  return base.copyWith(
    textTheme: text,
    scaffoldBackgroundColor: Kvin.black,
    canvasColor: Kvin.black,
    splashFactory: InkSparkle.splashFactory,
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    // iOS keeps the platform builder (edge swipe-back); elsewhere a short KVIN fade-rise.
    pageTransitionsTheme: PageTransitionsTheme(builders: {
      for (final p in [TargetPlatform.android, TargetPlatform.macOS, TargetPlatform.windows, TargetPlatform.linux])
        p: const KvinPageTransitionsBuilder(),
    }),
    dividerTheme: const DividerThemeData(color: Kvin.hairline, thickness: 1, space: 1),
    appBarTheme: AppBarTheme(
      backgroundColor: Kvin.black,
      foregroundColor: Kvin.text,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: family,
        fontFamilyFallback: fallback,
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        color: Kvin.text,
      ),
      systemOverlayStyle: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      shape: const Border(bottom: BorderSide(color: Kvin.hairline)),
    ),
    cardTheme: CardThemeData(
      color: Kvin.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Kvin.radiusL),
        side: const BorderSide(color: Kvin.hairline),
      ),
    ),
    listTileTheme: const ListTileThemeData(
      iconColor: Kvin.textSecondary,
      textColor: Kvin.text,
      subtitleTextStyle: TextStyle(color: Kvin.textSecondary),
    ),
    iconTheme: const IconThemeData(color: Kvin.textSecondary),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Kvin.surfaceHigh,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(borderRadius: r, borderSide: const BorderSide(color: Kvin.hairline)),
      enabledBorder: OutlineInputBorder(borderRadius: r, borderSide: const BorderSide(color: Kvin.hairline)),
      disabledBorder: OutlineInputBorder(borderRadius: r, borderSide: BorderSide(color: Kvin.hairline.withValues(alpha: 0.5))),
      focusedBorder: OutlineInputBorder(borderRadius: r, borderSide: const BorderSide(color: Kvin.gold, width: 1.5)),
      errorBorder: OutlineInputBorder(borderRadius: r, borderSide: const BorderSide(color: Kvin.danger)),
      focusedErrorBorder: OutlineInputBorder(borderRadius: r, borderSide: const BorderSide(color: Kvin.danger, width: 1.5)),
      labelStyle: const TextStyle(color: Kvin.textSecondary),
      floatingLabelStyle: const TextStyle(color: Kvin.gold),
      hintStyle: const TextStyle(color: Kvin.textMuted),
      prefixIconColor: Kvin.textMuted,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Kvin.gold,
        foregroundColor: Kvin.onGold,
        disabledBackgroundColor: Kvin.surfaceHighest,
        disabledForegroundColor: Kvin.textMuted,
        minimumSize: minButton,
        padding: buttonPadding,
        shape: shapeR,
        textStyle: text.labelLarge?.copyWith(fontFamily: family, fontSize: 15),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: Kvin.surfaceHighest,
        foregroundColor: Kvin.text,
        elevation: 0,
        minimumSize: minButton,
        padding: buttonPadding,
        shape: shapeR,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Kvin.text,
        side: const BorderSide(color: Kvin.hairlineStrong),
        minimumSize: minButton,
        padding: buttonPadding,
        shape: shapeR,
        textStyle: text.labelLarge?.copyWith(fontFamily: family),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: Kvin.gold,
        shape: shapeR,
        textStyle: text.labelLarge?.copyWith(fontFamily: family),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: Kvin.textSecondary)),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: Kvin.gold,
      foregroundColor: Kvin.onGold,
      elevation: 0,
      focusElevation: 0,
      hoverElevation: 0,
      highlightElevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Kvin.radiusL)),
      extendedTextStyle: text.labelLarge?.copyWith(fontFamily: family, fontSize: 15),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: Kvin.goldLight,
      unselectedLabelColor: Kvin.textSecondary,
      indicatorColor: Kvin.gold,
      indicatorSize: TabBarIndicatorSize.label,
      labelPadding: const EdgeInsets.symmetric(horizontal: 8),
      dividerColor: Kvin.hairline,
      labelStyle: text.titleSmall?.copyWith(fontFamily: family),
      unselectedLabelStyle: text.titleSmall?.copyWith(fontFamily: family, fontWeight: FontWeight.w500),
      overlayColor: WidgetStatePropertyAll(Kvin.gold.withValues(alpha: 0.06)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Kvin.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: Kvin.gold.withValues(alpha: 0.16),
      height: 68,
      iconTheme: WidgetStateProperty.resolveWith((s) =>
          IconThemeData(color: s.contains(WidgetState.selected) ? Kvin.goldLight : Kvin.textSecondary)),
      labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
            fontFamily: family,
            fontSize: 12,
            fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w400,
            color: s.contains(WidgetState.selected) ? Kvin.goldLight : Kvin.textSecondary,
          )),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: Kvin.black,
      indicatorColor: Kvin.gold.withValues(alpha: 0.16),
      selectedIconTheme: const IconThemeData(color: Kvin.goldLight),
      unselectedIconTheme: const IconThemeData(color: Kvin.textSecondary),
      selectedLabelTextStyle: text.labelLarge?.copyWith(fontFamily: family, color: Kvin.goldLight),
      unselectedLabelTextStyle:
          text.labelLarge?.copyWith(fontFamily: family, color: Kvin.textSecondary, fontWeight: FontWeight.w500),
    ),
    navigationDrawerTheme: NavigationDrawerThemeData(
      backgroundColor: Kvin.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: Kvin.gold.withValues(alpha: 0.16),
      iconTheme: WidgetStateProperty.resolveWith((s) =>
          IconThemeData(color: s.contains(WidgetState.selected) ? Kvin.goldLight : Kvin.textSecondary)),
    ),
    drawerTheme: const DrawerThemeData(backgroundColor: Kvin.surface, surfaceTintColor: Colors.transparent),
    chipTheme: ChipThemeData(
      backgroundColor: Kvin.surfaceHigh,
      selectedColor: Kvin.gold.withValues(alpha: 0.18),
      checkmarkColor: Kvin.goldLight,
      side: const BorderSide(color: Kvin.hairline),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Kvin.radiusS)),
      labelStyle: text.labelLarge?.copyWith(fontFamily: family, color: Kvin.text, fontWeight: FontWeight.w600),
      secondaryLabelStyle: text.labelLarge?.copyWith(fontFamily: family, color: Kvin.goldLight),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        backgroundColor: Kvin.surface,
        foregroundColor: Kvin.textSecondary,
        selectedBackgroundColor: Kvin.gold.withValues(alpha: 0.18),
        selectedForegroundColor: Kvin.goldLight,
        side: const BorderSide(color: Kvin.hairline),
        shape: shapeR,
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Kvin.surfaceHigh,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Kvin.hairline),
      ),
      titleTextStyle: text.titleLarge?.copyWith(fontFamily: family),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Kvin.surfaceHigh,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: Kvin.hairlineStrong,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: Kvin.surfaceHighest,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Kvin.radius),
        side: const BorderSide(color: Kvin.hairline),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: Kvin.surfaceHighest,
      contentTextStyle: text.bodyMedium?.copyWith(fontFamily: family, color: Kvin.text),
      actionTextColor: Kvin.gold,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Kvin.radius),
        side: const BorderSide(color: Kvin.hairlineStrong),
      ),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: Kvin.gold,
      linearTrackColor: Kvin.surfaceHighest,
      circularTrackColor: Colors.transparent,
    ),
    badgeTheme: const BadgeThemeData(backgroundColor: Kvin.gold, textColor: Kvin.onGold),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: Kvin.surfaceHighest,
        borderRadius: BorderRadius.circular(Kvin.radiusS),
        border: Border.all(color: Kvin.hairlineStrong),
      ),
      textStyle: text.bodySmall?.copyWith(fontFamily: family, color: Kvin.text),
      waitDuration: const Duration(milliseconds: 400),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Kvin.gold : null),
      checkColor: const WidgetStatePropertyAll(Kvin.onGold),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Kvin.onGold : null),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Kvin.gold : null),
    ),
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Kvin.gold : null),
    ),
  );
}


/// Fade + 12px rise, 220ms strong ease-out; the page underneath dims slightly.
/// Short and directional, so frequent navigation in the dispatcher cabinet
/// never feels slow (emil: "under 300ms, ease-out for entering").
class KvinPageTransitionsBuilder extends PageTransitionsBuilder {
  const KvinPageTransitionsBuilder();

  @override
  Duration get transitionDuration => Kvin.medium;

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation,
      Animation<double> secondaryAnimation, Widget child) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return child;
    final enter = CurvedAnimation(parent: animation, curve: Kvin.easeOut, reverseCurve: Curves.easeIn);
    return FadeTransition(
      opacity: Tween<double>(begin: 1, end: 0.6).animate(secondaryAnimation),
      child: FadeTransition(
        opacity: enter,
        child: AnimatedBuilder(
          animation: enter,
          builder: (_, c) => Transform.translate(offset: Offset(0, 12 * (1 - enter.value)), child: c),
          child: child,
        ),
      ),
    );
  }
}
