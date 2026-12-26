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

/// A plain white or plain black app, with green for what matters.
ThemeData _theme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  Color grey(int light, int black) {
    final v = dark ? black : light;
    return Color.fromARGB(255, v, v, v);
  }

  final colors =
      ColorScheme.fromSeed(
        seedColor: const Color(0xFF0B6E4F),
        brightness: brightness,
      ).copyWith(
        surface: grey(255, 0),
        onSurface: grey(17, 242),
        onSurfaceVariant: grey(82, 184),
        surfaceContainerLowest: grey(255, 0),
        surfaceContainerLow: grey(246, 20),
        surfaceContainer: grey(243, 18),
        surfaceContainerHigh: grey(238, 30),
        surfaceContainerHighest: grey(226, 46),
        outlineVariant: grey(200, 74),
      );
  return ThemeData(
    colorScheme: colors,
    // Bundled, so the web app doesn't fetch fonts from the internet.
    fontFamily: 'Roboto',
    // Roboto has no taka sign, so name a font that does.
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
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
