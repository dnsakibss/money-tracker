import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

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

@DriftDatabase(tables: [Categories, Entries, Budgets, SavingsGoals, Settings])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _open());

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await batch((b) {
        b.insertAll(categories, [
          for (final (name, icon, kind) in _defaultCategories)
            CategoriesCompanion.insert(name: name, icon: icon, kind: kind),
        ]);
      });
    },
    beforeOpen: (_) => customStatement('PRAGMA foreign_keys = ON'),
  );

  // Categories

  Stream<List<Category>> watchCategories() => (select(
    categories,
  )..orderBy([(c) => OrderingTerm(expression: c.id)])).watch();

  Future<int> addCategory(String name, String icon, EntryKind kind) => into(
    categories,
  ).insert(CategoriesCompanion.insert(name: name, icon: icon, kind: kind));

  Future<void> updateCategory(int id, {String? name, String? icon}) =>
      (update(categories)..where((c) => c.id.equals(id))).write(
        CategoriesCompanion(
          name: Value.absentIfNull(name),
          icon: Value.absentIfNull(icon),
        ),
      );

  /// Hides a category from the pickers. Its budget goes with it.
  Future<void> setArchived(int id, bool archived) => transaction(() async {
    await (update(categories)..where((c) => c.id.equals(id))).write(
      CategoriesCompanion(archived: Value(archived)),
    );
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
  }) => into(entries).insert(
    EntriesCompanion.insert(
      amount: amount,
      categoryId: categoryId,
      day: day,
      note: Value(note),
    ),
  );

  Future<void> updateEntry(Entry entry) => update(entries).replace(entry);

  Future<void> deleteEntry(int id) =>
      (delete(entries)..where((e) => e.id.equals(id))).go();

  /// Puts back a deleted entry with its old id.
  Future<void> restoreEntry(Entry entry) => into(entries).insert(entry);

  // Budgets

  /// Limits by category id.
  Stream<Map<int, int>> watchBudgets() =>
      select(budgets)
          .watch()
          .map((rows) => {for (final b in rows) b.categoryId: b.amount});

  /// Sets the limit for a category. Null removes it.
  Future<void> setBudget(int categoryId, int? amount) async {
    if (amount == null) {
      await (delete(
        budgets,
      )..where((b) => b.categoryId.equals(categoryId))).go();
    } else {
      await into(budgets).insertOnConflictUpdate(
        BudgetsCompanion.insert(categoryId: Value(categoryId), amount: amount),
      );
    }
  }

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

  Future<void> setGoal(Month month, int amount) => into(savingsGoals)
      .insertOnConflictUpdate(
        SavingsGoalsCompanion.insert(month: month.key, amount: amount),
      );

  // Settings

  Stream<Map<String, String>> watchSettings() =>
      select(settings)
          .watch()
          .map((rows) => {for (final s in rows) s.key: s.value});

  Future<void> setSetting(String key, String value) => into(settings)
      .insertOnConflictUpdate(SettingsCompanion.insert(key: key, value: value));
}
