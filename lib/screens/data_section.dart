import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../data/backup.dart';
import '../data/database.dart';
import '../logic/language.dart';
import '../state/cloud.dart';
import '../state/providers.dart';
import '../widgets/common.dart';

const _lastBackupKey = 'last_backup';

/// Backup, restore and spreadsheet export, shown in Settings.
class DataSection extends ConsumerStatefulWidget {
  const DataSection({super.key});

  @override
  ConsumerState<DataSection> createState() => _DataSectionState();
}

class _DataSectionState extends ConsumerState<DataSection> {
  bool _busy = false;

  AppDatabase get _db => ref.read(databaseProvider);

  /// Runs [action] one at a time and shows the message it returns, if any.
  Future<void> _run(String onError, Future<String?> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    String? message;
    try {
      message = await action();
    } on BackupException catch (e) {
      message = e.message;
    } catch (_) {
      message = onError;
    }
    if (mounted) setState(() => _busy = false);
    if (message != null) {
      messenger
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _backUp() => _run(
    tr(
      'The backup could not be saved. Try another place.',
      'ব্যাকআপ সেভ হয়নি। অন্য জায়গায় চেষ্টা করুন।',
    ),
    () async {
      final now = DateTime.now();
      final backup = await Backup.read(_db, now);
      final day = DateFormat('yyyy-MM-dd').format(now);
      final saved = await ref
          .read(userFilesProvider)
          .save(
            'money-tracker-backup-$day.json',
            'application/json',
            backup.toBytes(),
          );
      if (!saved) return null;
      await _db.setSetting(_lastBackupKey, now.toIso8601String());
      return tr('Backup saved', 'ব্যাকআপ সেভ হয়েছে');
    },
  );

  Future<void> _export() => _run(
    tr(
      'The spreadsheet could not be saved. Try another place.',
      'স্প্রেডশিট সেভ হয়নি। অন্য জায়গায় চেষ্টা করুন।',
    ),
    () async {
      final now = DateTime.now();
      final data = await Backup.read(_db, now);
      if (data.entries.isEmpty) {
        return tr(
          'There are no entries to export yet.',
          'এক্সপোর্ট করার মতো কোনো এন্ট্রি নেই।',
        );
      }
      final day = DateFormat('yyyy-MM-dd').format(now);
      final saved = await ref
          .read(userFilesProvider)
          .save('money-tracker-$day.csv', 'text/csv', data.toCsv());
      return saved ? tr('Spreadsheet saved', 'স্প্রেডশিট সেভ হয়েছে') : null;
    },
  );

  Future<void> _restore() => _run(
    tr(
      'The backup could not be restored. Your entries have not changed.',
      'ব্যাকআপ ফেরানো যায়নি। আপনার এন্ট্রি আগের মতোই আছে।',
    ),
    () async {
      final bytes = await ref.read(userFilesProvider).open();
      if (bytes == null) return null;
      final backup = Backup.parse(bytes);
      final current = (await Backup.read(_db, DateTime.now())).entries.length;
      if (!mounted) return null;
      final date = fullDate(backup.createdAt);
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(tr('Restore this backup?', 'এই ব্যাকআপ ফেরাবেন?')),
          content: Text(
            _restoreText(date, _entries(backup.entries.length), current),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(tr('Cancel', 'বাতিল')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(tr('Restore', 'ফেরান')),
            ),
          ],
        ),
      );
      if (confirmed != true) return null;
      await backup.restoreTo(_db);
      return tr(
        'Restored ${_entries(backup.entries.length)}',
        '${_entries(backup.entries.length)} ফেরানো হয়েছে',
      );
    },
  );

  static String _restoreText(String date, String entries, int current) =>
      current == 0
      ? tr(
          'The backup from $date has $entries. It also replaces your '
              'categories, budgets and savings goals.',
          '$date তারিখের ব্যাকআপে $entries আছে। আপনার খাত, বাজেট ও সঞ্চয়ের '
              'লক্ষ্যও এতে বদলে যাবে।',
        )
      : tr(
          'The backup from $date has $entries. It replaces the '
              '${_entries(current)} on this phone, and your categories, '
              'budgets and savings goals.',
          '$date তারিখের ব্যাকআপে $entries আছে। এই ফোনের '
              '${_entries(current)}, আপনার খাত, বাজেট ও সঞ্চয়ের লক্ষ্যের '
              'জায়গায় এগুলো বসবে।',
        );

  static String _entries(int n) => n == 1
      ? tr('1 entry', '১টি এন্ট্রি')
      : tr('$n entries', '${localDigits(n)}টি এন্ট্রি');

  @override
  Widget build(BuildContext context) {
    final last = DateTime.tryParse(
      ref.watch(settingsProvider).value?[_lastBackupKey] ?? '',
    );
    Widget tile(
      IconData icon,
      String title,
      String subtitle,
      VoidCallback onTap,
    ) => ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(subtitle),
      enabled: !_busy,
      onTap: onTap,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(tr('Your data', 'আপনার তথ্য')),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            ref.watch(cloudProvider).account == null
                ? tr(
                    'Entries are kept only on this phone. Save a backup somewhere '
                        'else, such as Google Drive, in case you lose it.',
                    'এন্ট্রি শুধু এই ফোনে আছে। ফোন হারালে যাতে সমস্যা না হয়, Google Drive-এর মতো অন্য কোথাও ব্যাকআপ রাখুন।',
                  )
                : tr(
                    'Your entries are also in your account. A backup file is an '
                        'extra copy that you keep yourself.',
                    'এন্ট্রি আপনার অ্যাকাউন্টেও আছে। ব্যাকআপ ফাইল হলো নিজের কাছে রাখা বাড়তি কপি।',
                  ),
          ),
        ),
        tile(
          Icons.save_alt,
          tr('Back up', 'ব্যাকআপ নিন'),
          last == null
              ? tr('No backup yet', 'এখনো ব্যাকআপ নেই')
              : tr(
                  'Last backup: ${fullDate(last)}',
                  'শেষ ব্যাকআপ: ${fullDate(last)}',
                ),
          _backUp,
        ),
        tile(
          Icons.settings_backup_restore,
          tr('Restore a backup', 'ব্যাকআপ ফেরান'),
          tr(
            'Replaces what is on this phone',
            'এই ফোনে যা আছে তার জায়গায় বসবে',
          ),
          _restore,
        ),
        tile(
          Icons.table_chart_outlined,
          tr('Export a spreadsheet', 'স্প্রেডশিট নিন'),
          tr(
            'All entries, for Excel or Google Sheets',
            'সব এন্ট্রি, Excel বা Google Sheets-এর জন্য',
          ),
          _export,
        ),
      ],
    );
  }
}
