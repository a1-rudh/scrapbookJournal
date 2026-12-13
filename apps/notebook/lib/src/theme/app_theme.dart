import 'package:material_ui/material_ui.dart';

/// The lemon green that the other colours are worked out from.
const _seed = Color.fromARGB(255, 154, 179, 43);

/// A warm, paper-like look (PN-UI-012): cream by day, dark brown by night.
ThemeData appTheme(Brightness brightness) {
  final isLight = brightness == Brightness.light;
  final colors = ColorScheme.fromSeed(seedColor: _seed, brightness: brightness)
      .copyWith(
        // The desk, and the sheets of paper lying on it.
        surface: isLight ? const Color(0xFFF3EBDB) : const Color(0xFF1F1B16),
        surfaceContainerLowest: isLight
            ? const Color(0xFFFFFCF4)
            : const Color(0xFF2A251E),
        surfaceContainer: isLight
            ? const Color(0xFFEADFCA)
            : const Color(0xFF29241D),
        onSurface: isLight ? const Color(0xFF332B20) : const Color(0xFFEDE3D3),
        onSurfaceVariant: isLight
            ? const Color(0xFF5E5240)
            : const Color(0xFFCFC2AD),
        // Amber, for notices.
        tertiaryContainer: isLight
            ? const Color(0xFFFFE2A6)
            : const Color(0xFF51390F),
        onTertiaryContainer: isLight
            ? const Color(0xFF442F05)
            : const Color(0xFFFFDFA3),
        outlineVariant: isLight
            ? const Color(0xFFD5C7AD)
            : const Color(0xFF4B4337),
      );

  final base = ThemeData(colorScheme: colors);
  final text = base.textTheme;
  return base.copyWith(
    scaffoldBackgroundColor: colors.surface,
    textTheme: text.copyWith(
      headlineMedium: _serif(text.headlineMedium),
      headlineSmall: _serif(text.headlineSmall),
      titleLarge: _serif(text.titleLarge),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: colors.surface,
      titleTextStyle: _serif(text.titleLarge)
          ?.copyWith(color: colors.onSurface, fontWeight: FontWeight.w600),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: colors.surface,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: colors.surfaceContainer,
    ),
  );
}

/// Headings use a serif font that is already on the device: Georgia on
/// Windows, and the system's own serif font on Android and Linux.
TextStyle? _serif(TextStyle? style) => style?.copyWith(
  fontFamily: 'Georgia',
  fontFamilyFallback: const ['Noto Serif', 'serif'],
);

/// Sticky-note yellow, darker at night.
Color postItColor(Brightness brightness) => brightness == Brightness.light
    ? const Color(0xFFFFF1A8)
    : const Color(0xFF453B14);
