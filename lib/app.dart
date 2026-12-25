import 'package:material_ui/material_ui.dart';

import 'screens/home_shell.dart';

class MoneyTrackerApp extends StatelessWidget {
  const MoneyTrackerApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Money Tracker',
    debugShowCheckedModeBanner: false,
    theme: _theme(Brightness.light),
    darkTheme: _theme(Brightness.dark),
    home: const HomeShell(),
  );
}

ThemeData _theme(Brightness brightness) {
  final colors = ColorScheme.fromSeed(
    seedColor: const Color(0xFF0B6E4F),
    brightness: brightness,
  );
  return ThemeData(
    colorScheme: colors,
    // Bundled, so the web app doesn't fetch fonts from the internet.
    fontFamily: 'Roboto',
    // Roboto has no taka sign, so name a font that does.
    fontFamilyFallback: const ['Noto Sans Bengali'],
    scaffoldBackgroundColor: colors.surface,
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
