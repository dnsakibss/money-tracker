import 'dart:math';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../cloud/record.dart';
import '../logic/money.dart';
import '../logic/month.dart';

part 'database.g.dart';

enum EntryKind { expense, income }

/// Stores a calendar day as `2026-12-25`, so an entry never moves to another
/// day or month when the phone changes time zone.
class DayConverter extends TypeConverter<DateTime, String> {
  const DayConverter();

  @override
  DateTime fromSql(String fromDb) => DateTime.parse(fromDb);

  @override
  String toSql(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';
}

@DataClassName('Category')
class Categories extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// The same on every phone. The built-in ones are `default-1` and so on.
  TextColumn get uid => text().unique().clientDefault(newUid)();
  TextColumn get name => text().withLength(min: 1, max: 40)();
  TextColumn get icon => text()();
  IntColumn get kind => intEnum<EntryKind>()();

  /// Archived categories keep their past entries but can't be picked.
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
}

@DataClassName('Entry')
@TableIndex(name: 'entries_day', columns: {#day})
class Entries extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uid => text().unique().clientDefault(newUid)();
  // ignore: recursive_getters
  IntColumn get amount => integer().check(amount.isBiggerThanValue(0))();
  IntColumn get categoryId => integer().references(Categories, #id)();
  TextColumn get day => text().map(const DayConverter())();
  TextColumn get note => text().withDefault(const Constant(''))();
}

/// A monthly spending limit. It applies to every month until it is changed.
class Budgets extends Table {
  IntColumn get categoryId => integer().references(Categories, #id)();
  IntColumn get amount => integer()();

  @override
  Set<Column> get primaryKey => {categoryId};
}

/// A savings goal applies from its month until a later month sets a new one.
/// An amount of 0 means there is no goal from that month on.
class SavingsGoals extends Table {
  TextColumn get month => text()();
  IntColumn get amount => integer()();

  @override
  Set<Column> get primaryKey => {month};
}

class Settings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

/// When each record last changed, and whether that change is online yet.
/// Deleted records stay here, so that other phones learn about the deletion.
/// Built-in categories have no row until the user changes them.
class SyncStates extends Table {
  /// See [CloudRecord.id].
  TextColumn get id => text()();
  IntColumn get updatedAt => integer()();
  BoolColumn get dirty => boolean()();
  BoolColumn get deleted => boolean()();

  @override
  Set<Column> get primaryKey => {id};
}

/// A random id that no other phone will pick.
String newUid() {
  final random = Random.secure();
  return [
    for (var i = 0; i < 16; i++)
      random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();
}

/// An entry together with its category.
class EntryItem {
  const EntryItem(this.entry, this.category);

  final Entry entry;
  final Category category;

  int get amount => entry.amount;
  DateTime get day => entry.day;
  bool get isExpense => category.kind == EntryKind.expense;
}

const _defaultCategories = [
  ('Food', 'food', EntryKind.expense),
  ('Groceries', 'groceries', EntryKind.expense),
  ('Transport', 'transport', EntryKind.expense),
  ('Rent', 'home', EntryKind.expense),
  ('Bills', 'bills', EntryKind.expense),
  ('Mobile and internet', 'phone', EntryKind.expense),
  ('Health', 'health', EntryKind.expense),
  ('Education', 'education', EntryKind.expense),
  ('Shopping', 'shopping', EntryKind.expense),
  ('Family', 'family', EntryKind.expense),
  ('Fun', 'fun', EntryKind.expense),
  ('Other', 'other', EntryKind.expense),
  ('Salary', 'salary', EntryKind.income),
  ('Business', 'business', EntryKind.income),
  ('Gift', 'gift', EntryKind.income),
  ('Other income', 'other', EntryKind.income),
];

QueryExecutor _open() => driftDatabase(
  name: 'money_tracker',
  web: DriftWebOptions(
    sqlite3Wasm: Uri.parse('sqlite3.wasm'),
    driftWorker: Uri.parse('drift_worker.js'),
    onResult: (result) {
      // Better to stop than to take entries that vanish when the tab closes.
      if (result.chosenImplementation == WasmStorageImplementation.inMemory) {
        throw StateError(
          'This browser cannot save entries. '
          'Private browsing may be on, or the browser may be too old.',
        );
      }
    },
  ),
);

@DriftDatabase(
  tables: [Categories, Entries, Budgets, SavingsGoals, Settings, SyncStates],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _open());

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await _addDefaultCategories();
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) await _addSync(m);
    },
    beforeOpen: (_) => customStatement('PRAGMA foreign_keys = ON'),
  );

  Future<void> _addDefaultCategories() => batch((b) {
    b.insertAll(categories, [
      for (final (i, (name, icon, kind)) in _defaultCategories.indexed)
        CategoriesCompanion.insert(
          uid: Value('default-${i + 1}'),
          name: name,
          icon: icon,
          kind: kind,
        ),
    ]);
  });

  /// Version 2 gives everything an id that is the same on every phone.
  /// In version 1 the built-in categories always had the ids 1 to 16.
  Future<void> _addSync(Migrator m) => transaction(() async {
    const random = 'lower(hex(randomblob(16)))';
    await m.alterTable(
      TableMigration(
        categories,
        newColumns: [categories.uid],
        columnTransformer: {
          categories.uid: CustomExpression<String>(
            "CASE WHEN id <= ${_defaultCategories.length} "
            "THEN 'default-' || id ELSE $random END",
          ),
        },
      ),
    );
    await m.alterTable(
      TableMigration(
        entries,
        newColumns: [entries.uid],
        columnTransformer: {
          entries.uid: const CustomExpression<String>(random),
        },
      ),
    );
    await m.createTable(syncStates);
    await _touch(await _liveIds());
  });

  // What has changed

  static int _now() => DateTime.now().millisecondsSinceEpoch;

  /// Notes that the user has just changed or deleted [ids].
  Future<void> _touch(Iterable<String> ids, {bool deleted = false}) async {
    final now = _now();
    await batch((b) {
      for (final id in ids) {
        b.insert(
          syncStates,
          SyncStatesCompanion.insert(
            id: id,
            updatedAt: now,
            dirty: true,
            deleted: deleted,
          ),
          onConflict: DoUpdate<$SyncStatesTable, SyncState>(
            (old) => SyncStatesCompanion.custom(
              // Later than the change it replaces, even if a clock is wrong.
              updatedAt: FunctionCallExpression<int>('max', [
                Constant(now),
                old.updatedAt + const Constant(1),
              ]),
              dirty: const Constant(true),
              deleted: Constant(deleted),
            ),
          ),
        );
      }
    });
  }

  /// The ids of everything the user has entered or changed.
  Future<Set<String>> _liveIds() async {
    final byId = {for (final c in await select(categories).get()) c.id: c};
    return {
      for (final c in byId.values)
        if (!_isUntouchedDefault(c)) 'c:${c.uid}',
      for (final e in await select(entries).get()) 'e:${e.uid}',
      for (final b in await select(budgets).get())
        'b:${byId[b.categoryId]!.uid}',
      for (final g in await select(savingsGoals).get()) 'g:${g.month}',
    };
  }

  static bool _isUntouchedDefault(Category c) {
    final n = c.uid.startsWith('default-')
        ? int.tryParse(c.uid.substring(8))
        : null;
    return n != null &&
        n >= 1 &&
        n <= _defaultCategories.length &&
        !c.archived &&
        (c.name, c.icon, c.kind) == _defaultCategories[n - 1];
  }

  Future<String> _categoryUid(int id) async => (await (select(
    categories,
  )..where((c) => c.id.equals(id))).getSingle()).uid;

  // Categories

  Stream<List<Category>> watchCategories() => (select(
    categories,
  )..orderBy([(c) => OrderingTerm(expression: c.id)])).watch();

  Future<int> addCategory(String name, String icon, EntryKind kind) =>
      transaction(() async {
        final category = await into(categories).insertReturning(
          CategoriesCompanion.insert(name: name, icon: icon, kind: kind),
        );
        await _touch(['c:${category.uid}']);
        return category.id;
      });

  Future<void> updateCategory(int id, {String? name, String? icon}) =>
      _writeCategory(
        id,
        CategoriesCompanion(
          name: Value.absentIfNull(name),
          icon: Value.absentIfNull(icon),
        ),
      );

  Future<void> _writeCategory(int id, CategoriesCompanion values) =>
      transaction(() async {
        await (update(categories)..where((c) => c.id.equals(id))).write(values);
        await _touch(['c:${await _categoryUid(id)}']);
      });

  /// Hides a category from the pickers. Its budget goes with it.
  Future<void> setArchived(int id, bool archived) => transaction(() async {
    await _writeCategory(id, CategoriesCompanion(archived: Value(archived)));
    if (archived) await setBudget(id, null);
  });

  // Entries

  /// Entries from the first day of [from] to the last day of [to], newest first.
  Stream<List<EntryItem>> watchEntries(Month from, Month to) {
    const day = DayConverter();
    final query =
        select(entries).join([
            innerJoin(categories, categories.id.equalsExp(entries.categoryId)),
          ])
          ..where(
            entries.day.isBetweenValues(
              day.toSql(from.first),
              day.toSql(to.last),
            ),
          )
          ..orderBy([
            OrderingTerm.desc(entries.day),
            OrderingTerm.desc(entries.id),
          ]);
    return query.watch().map(
      (rows) => [
        for (final row in rows)
          EntryItem(row.readTable(entries), row.readTable(categories)),
      ],
    );
  }

  Future<int> addEntry({
    required int amount,
    required int categoryId,
    required DateTime day,
    String note = '',
  }) => transaction(() async {
    final entry = await into(entries).insertReturning(
      EntriesCompanion.insert(
        amount: amount,
        categoryId: categoryId,
        day: day,
        note: Value(note),
      ),
    );
    await _touch(['e:${entry.uid}']);
    return entry.id;
  });

  Future<bool> hasEntries() async =>
      await (select(entries)..limit(1)).getSingleOrNull() != null;

  Future<void> updateEntry(Entry entry) => transaction(() async {
    await update(entries).replace(entry);
    await _touch(['e:${entry.uid}']);
  });

  Future<void> deleteEntry(int id) => transaction(() async {
    final entry = await (select(
      entries,
    )..where((e) => e.id.equals(id))).getSingleOrNull();
    if (entry == null) return;
    await delete(entries).delete(entry);
    await _touch(['e:${entry.uid}'], deleted: true);
  });

  /// Puts back a deleted entry with its old id.
  Future<void> restoreEntry(Entry entry) => transaction(() async {
    await into(entries).insert(entry);
    await _touch(['e:${entry.uid}']);
  });

  // Budgets

  /// Limits by category id.
  Stream<Map<int, int>> watchBudgets() =>
      select(budgets)
          .watch()
          .map((rows) => {for (final b in rows) b.categoryId: b.amount});

  /// Sets the limit for a category. Null removes it.
  Future<void> setBudget(int categoryId, int? amount) => transaction(() async {
    final id = 'b:${await _categoryUid(categoryId)}';
    if (amount == null) {
      final removed = await (delete(
        budgets,
      )..where((b) => b.categoryId.equals(categoryId))).go();
      if (removed > 0) await _touch([id], deleted: true);
    } else {
      await into(budgets).insertOnConflictUpdate(
        BudgetsCompanion.insert(categoryId: Value(categoryId), amount: amount),
      );
      await _touch([id]);
    }
  });

  /// The limit for a category and what [month] has used of it, or null when
  /// the category has no limit.
  Future<({int limit, int spent})?> budgetUse(
    int categoryId,
    Month month,
  ) async {
    final budget = await (select(
      budgets,
    )..where((b) => b.categoryId.equals(categoryId))).getSingleOrNull();
    if (budget == null) return null;
    const day = DayConverter();
    final total = entries.amount.sum();
    final row =
        await (selectOnly(entries)
              ..addColumns([total])
              ..where(
                entries.categoryId.equals(categoryId) &
                    entries.day.isBetweenValues(
                      day.toSql(month.first),
                      day.toSql(month.last),
                    ),
              ))
            .getSingle();
    return (limit: budget.amount, spent: row.read(total) ?? 0);
  }

  // Savings goals

  /// The goal in force in [month]: the latest one set in or before it.
  Stream<int> watchGoal(Month month) =>
      (select(savingsGoals)
            ..where((g) => g.month.isSmallerOrEqualValue(month.key))
            ..orderBy([(g) => OrderingTerm.desc(g.month)])
            ..limit(1))
          .watchSingleOrNull()
          .map((g) => g?.amount ?? 0);

  Future<void> setGoal(Month month, int amount) => transaction(() async {
    await into(savingsGoals).insertOnConflictUpdate(
      SavingsGoalsCompanion.insert(month: month.key, amount: amount),
    );
    await _touch(['g:${month.key}']);
  });

  // Settings

  Stream<Map<String, String>> watchSettings() =>
      select(settings)
          .watch()
          .map((rows) => {for (final s in rows) s.key: s.value});

  Future<void> setSetting(String key, String value) => into(settings)
      .insertOnConflictUpdate(SettingsCompanion.insert(key: key, value: value));

  Future<String?> getSetting(String key) async => (await (select(
    settings,
  )..where((s) => s.key.equals(key))).getSingleOrNull())?.value;

  Future<void> removeSetting(String key) =>
      (delete(settings)..where((s) => s.key.equals(key))).go();

  // Whole-database changes

  Future<void> _deleteEverything() async {
    await delete(entries).go();
    await delete(budgets).go();
    await delete(savingsGoals).go();
    await delete(categories).go();
  }

  /// Replaces everything the user entered. If any part fails, nothing changes.
  Future<void> replaceAll({
    required List<Category> newCategories,
    required List<Entry> newEntries,
    required List<Budget> newBudgets,
    required List<SavingsGoal> newGoals,
  }) => transaction(() async {
    final before = {
      ...await _liveIds(),
      for (final c in await select(categories).get()) 'c:${c.uid}',
    };
    await _deleteEverything();
    await batch((b) {
      b
        ..insertAll(categories, newCategories)
        ..insertAll(entries, newEntries)
        ..insertAll(budgets, newBudgets)
        ..insertAll(savingsGoals, newGoals);
    });
    final after = {
      ...await _liveIds(),
      for (final c in newCategories) 'c:${c.uid}',
    };
    await _touch(after);
    await _touch(before.difference(after), deleted: true);
  });

  /// Back to a new, empty app. Used after signing out. The theme and the
  /// reminder stay, because they belong to the phone.
  Future<void> clearForSignOut() => transaction(() async {
    await _deleteEverything();
    await delete(syncStates).go();
    await _addDefaultCategories();
  });

  // Syncing

  /// Fires when something was changed that isn't online yet.
  Stream<int> watchPendingCount() {
    final count = syncStates.id.count();
    return (selectOnly(syncStates)
          ..addColumns([count])
          ..where(syncStates.dirty.equals(true)))
        .watchSingle()
        .map((row) => row.read(count)!);
  }

  /// Up to [limit] changes that aren't online yet. Categories come first, so
  /// another phone never gets an entry before its category.
  Future<List<CloudRecord>> pendingChanges(int limit) => transaction(() async {
    final states =
        await (select(syncStates)
              ..where((s) => s.dirty.equals(true))
              ..orderBy([
                (s) => OrderingTerm.desc(s.id.like('c:%')),
                (s) => OrderingTerm(expression: s.id),
              ])
              ..limit(limit))
            .get();
    final byId = {for (final c in await select(categories).get()) c.id: c};
    final byUid = {for (final c in byId.values) c.uid: c};

    Future<Map<String, Object?>?> read(String id) async {
      final key = id.substring(2);
      switch (id.substring(0, 2)) {
        case 'c:':
          final c = byUid[key];
          return c == null
              ? null
              : {
                  'name': c.name,
                  'icon': c.icon,
                  'kind': c.kind.name,
                  'archived': c.archived,
                };
        case 'e:':
          final e = await (select(
            entries,
          )..where((e) => e.uid.equals(key))).getSingleOrNull();
          return e == null
              ? null
              : {
                  'paisa': e.amount,
                  'category': byId[e.categoryId]!.uid,
                  'day': const DayConverter().toSql(e.day),
                  'note': e.note,
                };
        case 'b:':
          final category = byUid[key];
          if (category == null) return null;
          final b = await (select(
            budgets,
          )..where((b) => b.categoryId.equals(category.id))).getSingleOrNull();
          return b == null ? null : {'paisa': b.amount};
        default:
          final g = await (select(
            savingsGoals,
          )..where((g) => g.month.equals(key))).getSingleOrNull();
          return g == null ? null : {'paisa': g.amount};
      }
    }

    final records = <CloudRecord>[];
    for (final s in states) {
      final data = s.deleted ? null : await read(s.id);
      records.add(
        CloudRecord(
          id: s.id,
          updatedAt: s.updatedAt,
          deleted: data == null,
          data: data ?? const {},
        ),
      );
    }
    return records;
  });

  /// Notes that [records] are online. Anything changed again in the meantime
  /// stays pending.
  Future<void> markUploaded(List<CloudRecord> records) => batch((b) {
    for (final r in records) {
      b.update(
        syncStates,
        const SyncStatesCompanion(dirty: Value(false)),
        where: (s) => s.id.equals(r.id) & s.updatedAt.equals(r.updatedAt),
      );
    }
  });

  /// Marks everything as not online, for a different or a new account.
  Future<void> markAllPending() =>
      update(syncStates).write(const SyncStatesCompanion(dirty: Value(true)));

  /// Takes over changes made on other phones, unless this phone has a newer
  /// change to the same record. Records it can't read are left out.
  ///
  /// On the [first] sync with an account, a category made on this phone is
  /// joined with one of the same name that is already online.
  Future<void> applyRemote(
    List<CloudRecord> records, {
    bool first = false,
  }) => transaction(() async {
    final states = {for (final s in await select(syncStates).get()) s.id: s};
    final newer = [
      for (final r in records)
        if (r.id.length > 2 && r.updatedAt > (states[r.id]?.updatedAt ?? -1)) r,
    ];
    // Categories go in before what uses them, and are deleted after it.
    int rank(CloudRecord r) => r.type != 'c:'
        ? 1
        : r.deleted
        ? 2
        : 0;
    newer.sort((a, b) => rank(a).compareTo(rank(b)));

    for (final r in newer) {
      final done = switch ((r.type, r.deleted)) {
        ('c:', false) => await _applyCategory(r, joinByName: first),
        ('c:', true) => await _removeCategory(r.key),
        ('e:', false) => await _applyEntry(r),
        ('e:', true) =>
          await (delete(entries)..where((e) => e.uid.equals(r.key))).go() >= 0,
        ('b:', _) => await _applyBudget(r),
        ('g:', _) => await _applyGoal(r),
        _ => false,
      };
      if (!done) continue;
      await into(syncStates).insertOnConflictUpdate(
        SyncStatesCompanion.insert(
          id: r.id,
          updatedAt: r.updatedAt,
          dirty: false,
          deleted: r.deleted,
        ),
      );
    }
  });

  Future<Category?> _categoryByUid(String uid) =>
      (select(categories)..where((c) => c.uid.equals(uid))).getSingleOrNull();

  Future<bool> _applyCategory(CloudRecord r, {required bool joinByName}) async {
    if (r.data
        case {
          'name': final String name,
          'icon': final String icon,
          'kind': final String kindName,
          'archived': final bool archived,
        }
        when name.isNotEmpty && name.length <= 40) {
      final kind = EntryKind.values.asNameMap()[kindName];
      if (kind == null) return false;
      var local = await _categoryByUid(r.key);
      if (local == null && joinByName) {
        local = (await select(categories).get())
            .where(
              (c) =>
                  !c.uid.startsWith('default-') &&
                  c.kind == kind &&
                  c.name.toLowerCase() == name.toLowerCase(),
            )
            .firstOrNull;
        if (local != null) await _renameUid(local.uid, r.key);
      }
      final values = CategoriesCompanion(
        uid: Value(r.key),
        name: Value(name),
        icon: Value(icon),
        kind: Value(kind),
        archived: Value(archived),
      );
      if (local == null) {
        await into(categories).insert(values);
      } else {
        await (update(
          categories,
        )..where((c) => c.id.equals(local!.id))).write(values);
      }
      return true;
    }
    return false;
  }

  Future<void> _renameUid(String from, String to) async {
    await (delete(syncStates)..where((s) => s.id.equals('c:$from'))).go();
    await (update(syncStates)..where((s) => s.id.equals('b:$from'))).write(
      SyncStatesCompanion(id: Value('b:$to')),
    );
  }

  /// A category that entries here still use is hidden instead.
  Future<bool> _removeCategory(String uid) async {
    final local = await _categoryByUid(uid);
    if (local == null) return true;
    final used =
        await (select(entries)
              ..where((e) => e.categoryId.equals(local.id))
              ..limit(1))
            .getSingleOrNull();
    await (delete(budgets)..where((b) => b.categoryId.equals(local.id))).go();
    if (used == null) {
      await delete(categories).delete(local);
    } else {
      await _writeCategory(
        local.id,
        const CategoriesCompanion(archived: Value(true)),
      );
      return false;
    }
    return true;
  }

  /// The category for an entry from another phone. One that was deleted here
  /// comes back hidden, so that the entry still counts.
  Future<Category> _categoryFor(String uid) async {
    final found = await _categoryByUid(uid);
    if (found != null) return found;
    final n = uid.startsWith('default-')
        ? int.tryParse(uid.substring(8))
        : null;
    final (
      name,
      icon,
      kind,
    ) = n != null && n >= 1 && n <= _defaultCategories.length
        ? _defaultCategories[n - 1]
        : ('Other', 'other', EntryKind.expense);
    return into(categories).insertReturning(
      CategoriesCompanion.insert(
        uid: Value(uid),
        name: name,
        icon: icon,
        kind: kind,
        archived: const Value(true),
      ),
    );
  }

  Future<bool> _applyEntry(CloudRecord r) async {
    if (r.data
        case {
          'paisa': final int amount,
          'category': final String categoryUid,
          'day': final String dayText,
          'note': final String note,
        }
        when amount > 0 && amount <= maxAmount) {
      final day = DateTime.tryParse(dayText);
      if (day == null) return false;
      final category = await _categoryFor(categoryUid);
      final values = EntriesCompanion(
        uid: Value(r.key),
        amount: Value(amount),
        categoryId: Value(category.id),
        day: Value(dateOnly(day)),
        note: Value(note),
      );
      final changed = await (update(
        entries,
      )..where((e) => e.uid.equals(r.key))).write(values);
      if (changed == 0) await into(entries).insert(values);
      return true;
    }
    return false;
  }

  Future<bool> _applyBudget(CloudRecord r) async {
    if (r.deleted) {
      final category = await _categoryByUid(r.key);
      if (category == null) return true;
      await (delete(
        budgets,
      )..where((b) => b.categoryId.equals(category.id))).go();
      return true;
    }
    if (r.data case {'paisa': final int amount}
        when amount > 0 && amount <= maxAmount) {
      final category = await _categoryFor(r.key);
      await into(budgets).insertOnConflictUpdate(
        BudgetsCompanion.insert(categoryId: Value(category.id), amount: amount),
      );
      return true;
    }
    return false;
  }

  Future<bool> _applyGoal(CloudRecord r) async {
    if (r.deleted) {
      await (delete(savingsGoals)..where((g) => g.month.equals(r.key))).go();
      return true;
    }
    if (r.data case {'paisa': final int amount}
        when amount >= 0 &&
            amount <= maxAmount &&
            RegExp(r'^\d{4}-(0[1-9]|1[0-2])$').hasMatch(r.key)) {
      await into(savingsGoals).insertOnConflictUpdate(
        SavingsGoalsCompanion.insert(month: r.key, amount: amount),
      );
      return true;
    }
    return false;
  }
}
