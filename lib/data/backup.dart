import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/drift.dart';

import '../logic/language.dart';
import '../logic/money.dart';
import 'database.dart';

/// Thrown when a file is not a backup this version can read.
class BackupException implements Exception {
  const BackupException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Everything the user entered. The reminder is left out, because it belongs
/// to one phone.
class Backup {
  const Backup({
    required this.createdAt,
    required this.categories,
    required this.entries,
    required this.budgets,
    required this.goals,
  });

  static const _app = 'money_tracker';
  static const _version = 2;
  static const _day = DayConverter();

  final DateTime createdAt;
  final List<Category> categories;
  final List<Entry> entries;
  final List<Budget> budgets;
  final List<SavingsGoal> goals;

  static Future<Backup> read(AppDatabase db, DateTime now) => db.transaction(
    () async => Backup(
      createdAt: now,
      categories: await db.select(db.categories).get(),
      entries: await db.select(db.entries).get(),
      budgets: await db.select(db.budgets).get(),
      goals: await db.select(db.savingsGoals).get(),
    ),
  );

  Uint8List toBytes() => utf8.encode(
    const JsonEncoder.withIndent(' ').convert({
      'app': _app,
      'version': _version,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'categories': [
        for (final c in categories)
          {
            'id': c.id,
            'uid': c.uid,
            'name': c.name,
            'icon': c.icon,
            'kind': c.kind.name,
            'archived': c.archived,
          },
      ],
      'entries': [
        for (final e in entries)
          {
            'id': e.id,
            'uid': e.uid,
            'paisa': e.amount,
            'category': e.categoryId,
            'day': _day.toSql(e.day),
            'note': e.note,
          },
      ],
      'budgets': [
        for (final b in budgets) {'category': b.categoryId, 'paisa': b.amount},
      ],
      'goals': [
        for (final g in goals) {'month': g.month, 'paisa': g.amount},
      ],
    }),
  );

  /// Reads a backup file and checks all of it, so that a damaged file is
  /// refused before anything on the phone changes.
  factory Backup.parse(Uint8List bytes) {
    final damaged = BackupException(
      tr(
        'This is not a Money Tracker backup, or the file is damaged.',
        'এটি খরচের খাতার ব্যাকআপ নয়, অথবা ফাইলটি নষ্ট।',
      ),
    );
    final Object? json;
    try {
      json = jsonDecode(utf8.decode(bytes));
    } on FormatException {
      throw damaged;
    }
    if (json is! Map<String, Object?> || json['app'] != _app) throw damaged;
    final version = json['version'];
    if (version is! int) throw damaged;
    if (version > _version) {
      throw BackupException(
        tr(
          'This backup is from a newer version of the app. Update the app first.',
          'এই ব্যাকআপ অ্যাপের নতুন সংস্করণের। আগে অ্যাপ আপডেট করুন।',
        ),
      );
    }

    try {
      final backup = Backup(
        createdAt: DateTime.parse(json['createdAt']! as String).toLocal(),
        categories: [
          for (final c in _rows(json, 'categories'))
            Category(
              id: c['id']! as int,
              // Version 1 had no uid, and its built-in categories were 1 to 16.
              uid: version >= 2
                  ? c['uid']! as String
                  : (c['id']! as int) <= 16
                  ? 'default-${c['id']}'
                  : newUid(),
              name: c['name']! as String,
              icon: c['icon']! as String,
              kind: EntryKind.values.byName(c['kind']! as String),
              archived: c['archived']! as bool,
            ),
        ],
        entries: [
          for (final e in _rows(json, 'entries'))
            Entry(
              id: e['id']! as int,
              uid: version >= 2 ? e['uid']! as String : newUid(),
              amount: _amount(e['paisa'], min: 1),
              categoryId: e['category']! as int,
              day: _parseDay(e['day']! as String),
              note: e['note']! as String,
            ),
        ],
        budgets: [
          for (final b in _rows(json, 'budgets'))
            Budget(
              categoryId: b['category']! as int,
              amount: _amount(b['paisa'], min: 1),
            ),
        ],
        goals: [
          for (final g in _rows(json, 'goals'))
            SavingsGoal(
              month: _parseMonth(g['month']! as String),
              amount: _amount(g['paisa'], min: 0),
            ),
        ],
      );
      backup._checkLinks();
      return backup;
      // A missing or wrongly typed field surfaces as a TypeError.
      // ignore: avoid_catching_errors
    } on TypeError {
      throw damaged;
      // Unknown category kinds surface as an ArgumentError.
      // ignore: avoid_catching_errors
    } on ArgumentError {
      throw damaged;
    } on FormatException {
      throw damaged;
    }
  }

  static Iterable<Map<String, Object?>> _rows(
    Map<String, Object?> json,
    String key,
  ) => (json[key]! as List<Object?>).cast<Map<String, Object?>>();

  static int _amount(Object? value, {required int min}) {
    final amount = value! as int;
    if (amount < min || amount > maxAmount) throw const FormatException();
    return amount;
  }

  /// Rejects days such as `2026-02-31`, which DateTime would roll over.
  static DateTime _parseDay(String text) {
    final day = DateTime.parse(text);
    if (_day.toSql(day) != text) throw const FormatException();
    return day;
  }

  static String _parseMonth(String text) {
    _parseDay('$text-01');
    return text;
  }

  void _checkLinks() {
    final ids = {for (final c in categories) c.id};
    final expenseIds = {
      for (final c in categories)
        if (c.kind == EntryKind.expense) c.id,
    };
    final ok =
        categories.isNotEmpty &&
        ids.length == categories.length &&
        {for (final c in categories) c.uid}.length == categories.length &&
        {for (final e in entries) e.uid}.length == entries.length &&
        categories.every((c) => c.name.isNotEmpty && c.name.length <= 40) &&
        {for (final e in entries) e.id}.length == entries.length &&
        entries.every((e) => ids.contains(e.categoryId)) &&
        {for (final b in budgets) b.categoryId}.length == budgets.length &&
        budgets.every((b) => expenseIds.contains(b.categoryId)) &&
        {for (final g in goals) g.month}.length == goals.length;
    if (!ok) throw const FormatException();
  }

  /// Replaces everything in [db] with this backup. If any part fails, nothing
  /// changes.
  Future<void> restoreTo(AppDatabase db) => db.replaceAll(
    newCategories: categories,
    newEntries: entries,
    newBudgets: budgets,
    newGoals: goals,
  );

  /// All entries as a table for Excel or Google Sheets, oldest first.
  Uint8List toCsv() {
    final names = {for (final c in categories) c.id: c};
    final sorted = [...entries]
      ..sort((a, b) {
        final byDay = a.day.compareTo(b.day);
        return byDay != 0 ? byDay : a.id.compareTo(b.id);
      });
    final lines = [
      tr(
        'Date,Type,Category,Amount (BDT),Note',
        'তারিখ,ধরন,খাত,পরিমাণ (টাকা),নোট',
      ),
      for (final e in sorted)
        [
          _day.toSql(e.day),
          names[e.categoryId]!.kind == EntryKind.expense
              ? tr('Spent', 'খরচ')
              : tr('Income', 'আয়'),
          _csvText(names[e.categoryId]!.label),
          moneyInputText(e.amount),
          _csvText(e.note),
        ].join(','),
    ];
    // Excel needs the byte order mark to read Bangla text correctly.
    return utf8.encode('\uFEFF${lines.join('\r\n')}\r\n');
  }

  static String _csvText(String text) {
    // A leading = + - or @ would make a spreadsheet run the text as a formula.
    final safe = text.startsWith(RegExp(r'[=+\-@\t\r]')) ? "'$text" : text;
    return safe.contains(RegExp('[",\r\n]'))
        ? '"${safe.replaceAll('"', '""')}"'
        : safe;
  }
}
