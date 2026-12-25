import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_tracker/data/database.dart';
import 'package:money_tracker/logic/month.dart';

void main() {
  late AppDatabase db;
  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  test('starts with spending and income categories', () async {
    final all = await db.watchCategories().first;
    expect(all.where((c) => c.kind == EntryKind.expense), hasLength(12));
    expect(all.where((c) => c.kind == EntryKind.income), hasLength(4));
  });

  test('returns whole months, newest first', () async {
    for (final day in [
      DateTime(2026, 11, 30),
      DateTime(2026, 12, 1),
      DateTime(2026, 12, 31),
      DateTime(2027, 1, 1),
    ]) {
      await db.addEntry(amount: 100, categoryId: 1, day: day);
    }
    final dec = Month(2026, 12);
    final items = await db.watchEntries(dec, dec).first;
    expect(items.map((e) => e.day), [
      DateTime(2026, 12, 31),
      DateTime(2026, 12, 1),
    ]);
  });

  test('edits, deletes and restores an entry', () async {
    final month = Month(2026, 12);
    Future<List<EntryItem>> read() => db.watchEntries(month, month).first;

    await db.addEntry(
      amount: 100,
      categoryId: 1,
      day: DateTime(2026, 12, 5),
      note: 'Tea',
    );
    final entry = (await read()).single.entry;
    await db.updateEntry(entry.copyWith(amount: 250));
    expect((await read()).single.amount, 250);

    await db.deleteEntry(entry.id);
    expect(await read(), isEmpty);
    await db.restoreEntry(entry);
    expect((await read()).single.entry, entry);
  });

  test('refuses a zero amount and an unknown category', () async {
    final day = DateTime(2026, 12, 5);
    await expectLater(
      db.addEntry(amount: 0, categoryId: 1, day: day),
      throwsA(anything),
    );
    await expectLater(
      db.addEntry(amount: 100, categoryId: 999, day: day),
      throwsA(anything),
    );
  });

  test('budget use counts one category in one month', () async {
    final dec = Month(2026, 12);
    expect(await db.budgetUse(1, dec), isNull);
    await db.setBudget(1, 5000);
    expect(await db.budgetUse(1, dec), (limit: 5000, spent: 0));
    await db.addEntry(amount: 700, categoryId: 1, day: DateTime(2026, 12, 31));
    await db.addEntry(amount: 800, categoryId: 2, day: DateTime(2026, 12, 5));
    await db.addEntry(amount: 900, categoryId: 1, day: DateTime(2026, 11, 30));
    expect(await db.budgetUse(1, dec), (limit: 5000, spent: 700));
  });

  test('a goal lasts until a later month changes it', () async {
    await db.setGoal(Month(2026, 10), 500);
    await db.setGoal(Month(2026, 12), 900);
    Future<int> goal(int year, int month) =>
        db.watchGoal(Month(year, month)).first;
    expect(await goal(2026, 9), 0);
    expect(await goal(2026, 11), 500);
    expect(await goal(2027, 1), 900);
    await db.setGoal(Month(2027, 2), 0);
    expect(await goal(2027, 3), 0);
  });

  test('hiding a category removes its budget and keeps its entries', () async {
    await db.addEntry(amount: 100, categoryId: 1, day: DateTime(2026, 12, 5));
    await db.setBudget(1, 5000);
    await db.setBudget(1, 6000);
    expect(await db.watchBudgets().first, {1: 6000});
    await db.setArchived(1, true);
    expect(await db.watchBudgets().first, isEmpty);
    final dec = Month(2026, 12);
    expect(await db.watchEntries(dec, dec).first, hasLength(1));
  });
}
