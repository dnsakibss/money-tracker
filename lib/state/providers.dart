import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;

import '../data/database.dart';
import '../logic/language.dart';
import '../logic/month.dart';
import '../logic/summary.dart';
import '../logic/tips.dart';
import '../services/browser.dart';
import '../services/reminders.dart';
import '../services/user_files.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final remindersProvider = Provider<Reminders>((ref) => Reminders());

final userFilesProvider = Provider<UserFiles>((ref) => UserFiles());

/// Today's date. The app refreshes it when it comes back to the front.
final todayProvider = NotifierProvider<Today, DateTime>(Today.new);

class Today extends Notifier<DateTime> {
  @override
  DateTime build() => dateOnly(DateTime.now());

  void refresh() => state = dateOnly(DateTime.now());
}

/// The month shown on every tab.
final selectedMonthProvider = NotifierProvider<SelectedMonth, Month>(
  SelectedMonth.new,
);

class SelectedMonth extends Notifier<Month> {
  @override
  Month build() => Month.of(ref.read(todayProvider));

  void move(int months) => state = state.plus(months);
  void select(Month month) => state = month;
}

final categoriesProvider = StreamProvider<List<Category>>(
  (ref) => ref.watch(databaseProvider).watchCategories(),
);

final budgetsProvider = StreamProvider<Map<int, int>>(
  (ref) => ref.watch(databaseProvider).watchBudgets(),
);

final settingsProvider = StreamProvider<Map<String, String>>(
  (ref) => ref.watch(databaseProvider).watchSettings(),
);

/// Set once the user manual was read or skipped, or someone signed in.
const manualSeenKey = 'manual_seen';

/// Whether this app was already in use when it opened. Such people don't need
/// the manual, also not after they delete their entries or sign out.
final usedBeforeProvider = FutureProvider<bool>((ref) async {
  final db = ref.watch(databaseProvider);
  if (await db.getSetting(manualSeenKey) != null) return true;
  if (await db.getSetting(accountKey) == null && !await db.hasEntries()) {
    return false;
  }
  await db.setSetting(manualSeenKey, 'yes');
  return true;
});

const accountKey = 'account';
const themeKey = 'theme';
const languageKey = 'language';

/// The chosen language, or null while the user has not been asked.
final languageProvider = Provider<Language?>((ref) {
  final saved =
      ref.watch(settingsProvider).value?[languageKey] ?? languageAtStart;
  final chosen = Language.values.asNameMap()[saved];
  language = chosen ?? Language.english;
  return chosen;
});

Future<void> setLanguage(WidgetRef ref, Language chosen) {
  language = chosen;
  saveLanguageForStart(chosen.name);
  return ref.read(databaseProvider).setSetting(languageKey, chosen.name);
}

/// The phone's own theme until the user picks one with the theme button.
final themeModeProvider = Provider<ThemeMode>((ref) {
  final saved = ref.watch(settingsProvider).value?[themeKey] ?? themeAtStart;
  return switch (saved) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };
});

final _goalProvider = StreamProvider.autoDispose.family<int, Month>(
  (ref, month) => ref.watch(databaseProvider).watchGoal(month),
);

/// The month's entries plus the five months before it, for the trend and tips.
final _windowProvider = StreamProvider.autoDispose
    .family<List<EntryItem>, Month>(
      (ref, month) =>
          ref.watch(databaseProvider).watchEntries(month.plus(-5), month),
    );

typedef MonthView = ({MonthSummary summary, List<Tip> tips});

final monthViewProvider = Provider.autoDispose<AsyncValue<MonthView>>((ref) {
  // The tips are written in it.
  ref.watch(languageProvider);
  final month = ref.watch(selectedMonthProvider);
  final window = ref.watch(_windowProvider(month));
  final goal = ref.watch(_goalProvider(month));
  final budgets = ref.watch(budgetsProvider);

  for (final part in [window, goal, budgets]) {
    if (part.hasError) return AsyncError(part.error!, part.stackTrace!);
    if (!part.hasValue) return const AsyncLoading();
  }
  final summary = MonthSummary.from(
    month: month,
    today: ref.watch(todayProvider),
    window: window.requireValue,
    budgets: budgets.requireValue,
    goal: goal.requireValue,
  );
  final previous = month.plus(-1);
  return AsyncData((
    summary: summary,
    tips: buildTips(
      summary,
      window.requireValue.where((e) => previous.contains(e.day)).toList(),
    ),
  ));
});
