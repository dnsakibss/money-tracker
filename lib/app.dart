import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'screens/home_shell.dart';
import 'screens/manual_screen.dart';
import 'screens/welcome.dart';
import 'state/providers.dart';

class MoneyTrackerApp extends ConsumerWidget {
  const MoneyTrackerApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp(
    title: 'Money Tracker',
    debugShowCheckedModeBanner: false,
    theme: _theme(Brightness.light),
    darkTheme: _theme(Brightness.dark),
    themeMode: ref.watch(themeModeProvider),
    themeAnimationDuration: const Duration(milliseconds: 400),
    themeAnimationCurve: Curves.easeInOut,
    home: const Welcome(child: ManualFirst(child: HomeShell())),
  );
}

/// Black ink on white, or white ink on black. Colour is left to the ribbon,
/// the bars that belong to it, and warnings.
ThemeData _theme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  Color grey(int light, int black) {
    final v = dark ? black : light;
    return Color.fromARGB(255, v, v, v);
  }

  final ink = grey(14, 245);
  final paper = grey(255, 0);
  final colors =
      ColorScheme.fromSeed(
        seedColor: const Color(0xFF0B6E4F),
        brightness: brightness,
      ).copyWith(
        primary: ink,
        onPrimary: paper,
        primaryContainer: grey(238, 30),
        onPrimaryContainer: ink,
        secondary: ink,
        onSecondary: paper,
        secondaryContainer: ink,
        onSecondaryContainer: paper,
        tertiary: ink,
        surface: paper,
        onSurface: ink,
        onSurfaceVariant: grey(90, 168),
        surfaceTint: Colors.transparent,
        surfaceContainerLowest: paper,
        surfaceContainerLow: grey(255, 12),
        surfaceContainer: grey(255, 0),
        surfaceContainerHigh: grey(244, 24),
        surfaceContainerHighest: grey(226, 44),
        inverseSurface: grey(32, 232),
        onInverseSurface: grey(255, 14),
        inversePrimary: grey(255, 14),
        outline: grey(140, 116),
        outlineVariant: grey(218, 46),
      );
  final corner = BorderRadius.circular(12);
  final button = ButtonStyle(
    shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: corner)),
    minimumSize: const WidgetStatePropertyAll(Size(64, 44)),
    textStyle: const WidgetStatePropertyAll(
      TextStyle(fontFamily: 'Geist', fontSize: 15, fontWeight: FontWeight.w500),
    ),
  );
  final theme = ThemeData(
    colorScheme: colors,
    // Bundled, so the web app doesn't fetch fonts from the internet.
    fontFamily: 'Geist',
    // Geist has no taka sign, so name a font that does.
    fontFamilyFallback: const ['Noto Sans Bengali'],
    scaffoldBackgroundColor: colors.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: colors.surface,
      scrolledUnderElevation: 0,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.outlineVariant),
      ),
    ),
    dividerTheme: DividerThemeData(color: colors.outlineVariant, space: 1),
    filledButtonTheme: FilledButtonThemeData(style: button),
    outlinedButtonTheme: OutlinedButtonThemeData(style: button),
    textButtonTheme: TextButtonThemeData(style: button),
    segmentedButtonTheme: SegmentedButtonThemeData(style: button),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      side: BorderSide(color: colors.outlineVariant),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: corner),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: grey(255, 18),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: colors.outlineVariant),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: grey(255, 14),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: colors.surface,
      height: 72,
      indicatorColor: ink,
      indicatorShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: ink,
      foregroundColor: paper,
      elevation: 0,
      highlightElevation: 0,
      hoverElevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: corner),
    ),
  );
  TextStyle? tight(TextStyle? style, double spacing) =>
      style?.copyWith(fontWeight: FontWeight.w500, letterSpacing: spacing);
  final text = theme.textTheme;
  return theme.copyWith(
    textTheme: text.copyWith(
      headlineMedium: tight(text.headlineMedium, -1),
      headlineSmall: tight(text.headlineSmall, -0.6),
      titleLarge: tight(text.titleLarge, -0.4),
      titleMedium: tight(text.titleMedium, -0.2),
      bodyLarge: text.bodyLarge?.copyWith(letterSpacing: 0),
      bodyMedium: text.bodyMedium?.copyWith(letterSpacing: 0),
      bodySmall: text.bodySmall?.copyWith(letterSpacing: 0),
    ),
  );
}
