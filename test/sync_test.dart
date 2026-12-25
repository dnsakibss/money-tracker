import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_tracker/cloud/auth.dart';
import 'package:money_tracker/cloud/record.dart';
import 'package:money_tracker/cloud/store.dart';
import 'package:money_tracker/cloud/sync.dart';
import 'package:money_tracker/data/database.dart';
import 'package:money_tracker/logic/month.dart';

const _account = Account(userId: 'u1', email: 'a@b.c', refreshToken: 'r');
final _dec = Month(2026, 12);
final _day = DateTime(2026, 12, 5);

/// Behaves like Firestore with firestore.rules.
class FakeStore implements CloudStore {
  final _log = <CloudRecord>[];
  final records = <String, CloudRecord>{};
  var pageSize = 300;

  /// Runs once, just before the next upload arrives.
  Future<void> Function()? beforeUpload;

  @override
  Future<({List<CloudRecord> records, String? cursor, bool more})> changes(
    Account account,
    String? cursor,
  ) async {
    final from = int.parse(cursor ?? '0');
    final page = _log.skip(from).take(pageSize).toList();
    return (
      records: page,
      cursor: '${from + page.length}',
      more: page.length == pageSize,
    );
  }

  @override
  Future<void> upload(Account account, List<CloudRecord> changes) async {
    final before = beforeUpload;
    beforeUpload = null;
    await before?.call();
    for (final r in changes) {
      if ((records[r.id]?.updatedAt ?? 0) > r.updatedAt) {
        throw const NewerOnline();
      }
    }
    for (final r in changes) {
      records[r.id] = r;
      _log.add(r);
    }
  }

  @override
  Future<void> deleteAll(Account account) async => records.clear();
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late FakeStore store;
  late AppDatabase a, b;

  setUp(() {
    store = FakeStore();
    a = AppDatabase(NativeDatabase.memory());
    b = AppDatabase(NativeDatabase.memory());
  });
  tearDown(() async {
    await a.close();
    await b.close();
  });

  Future<void> sync(AppDatabase db) => Sync(db, store).run(_account);
  Future<List<EntryItem>> read(AppDatabase db) =>
      db.watchEntries(_dec, _dec).first;
  Future<List<String>> names(AppDatabase db) async => [
    for (final c in await db.watchCategories().first) c.name,
  ];

  test('entries, categories, budgets and goals reach another phone', () async {
    final coffee = await a.addCategory('Coffee', 'food', EntryKind.expense);
    await a.addEntry(amount: 5000, categoryId: coffee, day: _day, note: 'ক');
    await a.setBudget(coffee, 90000);
    await a.setGoal(_dec, 100000);
    await sync(a);
    await sync(b);

    final item = (await read(b)).single;
    expect((item.amount, item.entry.note), (5000, 'ক'));
    expect((item.day, item.category.name), (_day, 'Coffee'));
    expect(await b.watchBudgets().first, {item.category.id: 90000});
    expect(await b.watchGoal(_dec).first, 100000);
    expect(await b.pendingChanges(10), isEmpty);
  });

  test('changes and deletions go both ways', () async {
    await a.addEntry(amount: 100, categoryId: 1, day: _day);
    await a.addEntry(amount: 200, categoryId: 2, day: _day);
    await sync(a);
    await sync(b);
    final onB = await read(b);
    await b.updateEntry(
      onB.firstWhere((e) => e.amount == 100).entry.copyWith(amount: 150),
    );
    await b.deleteEntry(onB.firstWhere((e) => e.amount == 200).entry.id);
    await sync(b);
    await sync(a);
    expect((await read(a)).map((e) => e.amount), [150]);
  });

  test('the newest change to the same entry wins on both phones', () async {
    await a.addEntry(amount: 100, categoryId: 1, day: _day);
    await sync(a);
    await sync(b);
    await a.updateEntry((await read(a)).single.entry.copyWith(amount: 111));
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await b.updateEntry((await read(b)).single.entry.copyWith(amount: 222));
    await sync(b);
    await sync(a);
    await sync(b);
    expect((await read(a)).single.amount, 222);
    expect((await read(b)).single.amount, 222);
  });

  test('a newer upload from another phone during a sync is kept', () async {
    await a.addEntry(amount: 100, categoryId: 1, day: _day);
    await sync(a);
    await sync(b);
    await a.updateEntry((await read(a)).single.entry.copyWith(amount: 111));
    await Future<void>.delayed(const Duration(milliseconds: 5));
    store.beforeUpload = () async {
      await b.updateEntry((await read(b)).single.entry.copyWith(amount: 222));
      await sync(b);
    };
    await sync(a);
    expect((await read(a)).single.amount, 222);
    expect(await a.pendingChanges(10), isEmpty);
  });

  test('a change made during the upload is not forgotten', () async {
    await a.addEntry(amount: 100, categoryId: 1, day: _day);
    store.beforeUpload = () async =>
        a.updateEntry((await read(a)).single.entry.copyWith(amount: 333));
    await sync(a);
    await sync(b);
    expect((await read(b)).single.amount, 333);
  });

  test('both phones keep what they had before signing in', () async {
    for (final (db, amount) in [(a, 100), (b, 200)]) {
      final id = await db.addCategory('Coffee', 'food', EntryKind.expense);
      await db.addEntry(amount: amount, categoryId: id, day: _day);
      await db.setBudget(id, amount * 10);
    }
    await sync(a);
    await sync(b);
    await sync(a);
    for (final db in [a, b]) {
      expect(
        (await read(db)).map((e) => e.amount),
        unorderedEquals([100, 200]),
      );
      expect((await names(db)).where((n) => n == 'Coffee'), hasLength(1));
      expect(await db.watchBudgets().first, hasLength(1));
    }
  });

  test('many entries arrive over several pages', () async {
    store.pageSize = 7;
    final coffee = await a.addCategory('Coffee', 'food', EntryKind.expense);
    await a.setBudget(coffee, 90000);
    for (var i = 1; i <= 250; i++) {
      await a.addEntry(amount: i, categoryId: coffee, day: _day);
    }
    await sync(a);
    // The category is now newer than its entries and its budget.
    await a.updateCategory(coffee, name: 'Tea');
    await sync(a);
    await sync(b);
    final items = await read(b);
    expect(items, hasLength(250));
    expect(items.map((e) => e.category.name).toSet(), {'Tea'});
    expect((await b.watchBudgets().first).values, [90000]);
  });

  test('a new account gets everything, and signing out empties', () async {
    await a.addEntry(amount: 100, categoryId: 1, day: _day);
    await sync(a);
    await Sync.startOver(a);
    final other = FakeStore();
    await Sync(a, other).run(_account);
    expect(other.records.keys.single, startsWith('e:'));

    await a.clearForSignOut();
    await Sync.startOver(a);
    expect(await read(a), isEmpty);
    expect(await names(a), hasLength(16));
    // Nothing is deleted online by signing out.
    await sync(a);
    expect((await read(a)).single.amount, 100);
  });

  test('records it cannot read are left out', () async {
    await b.applyRemote([
      for (final (i, data) in <Map<String, Object?>>[
        {},
        {'paisa': -5, 'category': 'default-1', 'day': '2026-12-05', 'note': ''},
        {'paisa': 5, 'category': 'default-1', 'day': 'soon', 'note': ''},
        {
          'paisa': 5,
          'category': 'default-1',
          'day': '2026-12-05',
          'note': 'ok',
        },
      ].indexed)
        CloudRecord(id: 'e:$i', updatedAt: 1, data: data),
      const CloudRecord(id: 'x:1', updatedAt: 1),
      const CloudRecord(id: 'g:2026-99', updatedAt: 1, data: {'paisa': 5}),
    ]);
    expect((await read(b)).single.entry.note, 'ok');
  });

  test('data from version 1 of the app is kept and can be synced', () async {
    final old = AppDatabase(
      NativeDatabase.memory(
        setup: (raw) =>
            raw.execute(File('test/fixtures/version_1.sql').readAsStringSync()),
      ),
    );
    addTearDown(old.close);
    await old.addEntry(amount: 100, categoryId: 17, day: _day, note: 'New');
    await sync(old);
    await sync(b);
    for (final db in [old, b]) {
      final food = (await read(db)).singleWhere((e) => e.entry.note == 'Lunch');
      expect((food.amount, food.category.name), (45050, 'Food'));
      expect(
        (await read(db))
            .singleWhere((e) => e.entry.note == 'New')
            .category
            .name,
        'Coffee',
      );
      expect(await names(db), containsAll(['Bus', 'Coffee']));
      expect(await names(db), hasLength(17));
      expect((await db.watchBudgets().first).values, [900000]);
      expect(await db.watchGoal(_dec).first, 1000000);
    }
    expect(await old.getSetting('theme'), 'dark');
    expect(await old.customSelect('PRAGMA foreign_key_check').get(), isEmpty);
  });
}
