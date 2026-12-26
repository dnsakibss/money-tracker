import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_tracker/app.dart';
import 'package:money_tracker/data/database.dart';
import 'package:money_tracker/logic/language.dart';
import 'package:money_tracker/services/reminders.dart';
import 'package:money_tracker/services/user_files.dart';
import 'package:money_tracker/state/providers.dart';

final testToday = DateTime(2026, 12, 22);

class _FixedToday extends Today {
  @override
  DateTime build() => testToday;
  @override
  void refresh() {}
}

class FakeReminders extends Reminders {
  bool allowed = true;
  (int, int)? scheduled;

  @override
  Future<bool> enable(int hour, int minute) async {
    if (allowed) scheduled = (hour, minute);
    return allowed;
  }

  @override
  Future<void> disable() async => scheduled = null;
}

class FakeFiles extends UserFiles {
  final saved = <String, Uint8List>{};
  Uint8List? toOpen;

  @override
  Future<bool> save(String name, String mimeType, Uint8List bytes) async {
    saved[name] = bytes;
    return true;
  }

  @override
  Future<Uint8List?> open() async => toOpen;
}

/// Starts the app on a phone-sized screen with an empty in-memory database.
Future<AppDatabase> startApp(
  WidgetTester tester, {
  FakeReminders? reminders,
  FakeFiles? files,
  bool settle = true,
  bool newUser = false,
  bool askLanguage = false,
  Future<void> Function(AppDatabase db)? before,
}) async {
  tester.view.physicalSize = const Size(1080, 2280);
  tester.view.devicePixelRatio = 2.75;
  addTearDown(tester.view.reset);
  // Each test opens its own in-memory database.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final db = AppDatabase(NativeDatabase.memory());
  await before?.call(db);
  language = Language.english;
  if (askLanguage == false) await db.setSetting(languageKey, 'english');
  if (!newUser) await db.setSetting(manualSeenKey, 'yes');
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        todayProvider.overrideWith(_FixedToday.new),
        remindersProvider.overrideWithValue(reminders ?? FakeReminders()),
        userFilesProvider.overrideWithValue(files ?? FakeFiles()),
      ],
      child: const MoneyTrackerApp(),
    ),
  );
  if (settle) await tester.pumpAndSettle();
  return db;
}

/// Lets database streams close before the test ends.
Future<void> stopApp(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
  await db.close();
  await tester.pump(const Duration(seconds: 1));
}
