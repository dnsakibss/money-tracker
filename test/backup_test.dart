import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_tracker/data/backup.dart';
import 'package:money_tracker/data/database.dart';
import 'package:money_tracker/logic/month.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late AppDatabase db;
  final now = DateTime(2026, 12, 25, 23, 30);

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    final cats = await db.addCategory(
      'চা, নাস্তা',
      'coffee',
      EntryKind.expense,
    );
    await db.addEntry(
      amount: 125050,
      categoryId: 1,
      day: DateTime(2026, 12, 5),
      note: 'Dinner, "Star" kabab',
    );
    await db.addEntry(
      amount: 1500,
      categoryId: cats,
      day: DateTime(2026, 11, 30),
    );
    await db.addEntry(
      amount: 5000000,
      categoryId: 13,
      day: DateTime(2026, 12, 1),
      note: '=1+1',
    );
    await db.setBudget(1, 900000);
    await db.setGoal(Month(2026, 12), 1000000);
    await db.setArchived(2, true);
    await db.setSetting('reminder', '21:0');
  });
  tearDown(() => db.close());

  test('restores everything on a new phone, but not the reminder', () async {
    final backup = Backup.parse((await Backup.read(db, now)).toBytes());
    expect(backup.createdAt, now);

    final phone = AppDatabase(NativeDatabase.memory());
    addTearDown(phone.close);
    await phone.addEntry(amount: 1, categoryId: 3, day: now);
    await backup.restoreTo(phone);

    final before = await Backup.read(db, now);
    final after = await Backup.read(phone, now);
    expect(after.categories, before.categories);
    expect(after.entries, before.entries);
    expect(after.budgets, before.budgets);
    expect(after.goals, before.goals);
    expect(await phone.watchSettings().first, isEmpty);
    // New entries still get a free id.
    await phone.addEntry(amount: 100, categoryId: 1, day: now);
  });

  test('refuses files that are damaged or not a backup', () async {
    final good = (await Backup.read(db, now)).toBytes();
    Uint8List changed(void Function(Map<String, dynamic>) change) {
      final json = jsonDecode(utf8.decode(good)) as Map<String, dynamic>;
      change(json);
      return utf8.encode(jsonEncode(json));
    }

    final bad = <String, Uint8List>{
      'empty': Uint8List(0),
      'binary': Uint8List.fromList([0xff, 0xd8, 0xff]),
      'cut short': good.sublist(0, good.length ~/ 2),
      'other JSON': utf8.encode('{"app":"other"}'),
      'a list': utf8.encode('[]'),
      'missing part': changed((j) => j.remove('entries')),
      'text amount': changed((j) => j['entries'][0]['paisa'] = '5'),
      'negative amount': changed((j) => j['entries'][0]['paisa'] = -5),
      'impossible day': changed((j) => j['entries'][0]['day'] = '2026-02-31'),
      'unknown category': changed((j) => j['entries'][0]['category'] = 999),
      'unknown kind': changed((j) => j['categories'][0]['kind'] = 'x'),
      'same entry twice': changed(
        (j) => (j['entries'] as List).add(j['entries'][0]),
      ),
      'newer version': changed((j) => j['version'] = 2),
    };
    for (final MapEntry(:key, :value) in bad.entries) {
      expect(
        () => Backup.parse(value),
        throwsA(isA<BackupException>()),
        reason: key,
      );
    }
  });

  test('a restore that fails part way changes nothing', () async {
    final before = await Backup.read(db, now);
    final broken = Backup(
      createdAt: now,
      categories: before.categories,
      entries: [before.entries.first, before.entries.first],
      budgets: const [],
      goals: const [],
    );
    await expectLater(broken.restoreTo(db), throwsA(anything));
    final after = await Backup.read(db, now);
    expect(after.entries, before.entries);
    expect(after.budgets, before.budgets);
  });

  test('exports a spreadsheet, oldest first', () async {
    final bytes = (await Backup.read(db, now)).toCsv();
    expect(bytes.take(3), [0xef, 0xbb, 0xbf]);
    expect(const LineSplitter().convert(utf8.decode(bytes.sublist(3))), [
      'Date,Type,Category,Amount (BDT),Note',
      '2026-11-30,Spent,"চা, নাস্তা",15,',
      "2026-12-01,Income,Salary,50000,'=1+1",
      '2026-12-05,Spent,Food,1250.50,"Dinner, ""Star"" kabab"',
    ]);
  });
}
