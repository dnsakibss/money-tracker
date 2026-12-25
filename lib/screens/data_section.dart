import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../data/backup.dart';
import '../data/database.dart';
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

  Future<void> _backUp() =>
      _run('The backup could not be saved. Try another place.', () async {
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
        return 'Backup saved';
      });

  Future<void> _export() =>
      _run('The spreadsheet could not be saved. Try another place.', () async {
        final now = DateTime.now();
        final data = await Backup.read(_db, now);
        if (data.entries.isEmpty) return 'There are no entries to export yet.';
        final day = DateFormat('yyyy-MM-dd').format(now);
        final saved = await ref
            .read(userFilesProvider)
            .save('money-tracker-$day.csv', 'text/csv', data.toCsv());
        return saved ? 'Spreadsheet saved' : null;
      });

  Future<void> _restore() => _run('The backup could not be restored. Your entries have not changed.', () async {
    final bytes = await ref.read(userFilesProvider).open();
    if (bytes == null) return null;
    final backup = Backup.parse(bytes);
    final current = (await Backup.read(_db, DateTime.now())).entries.length;
    if (!mounted) return null;
    final date = DateFormat('d MMMM y').format(backup.createdAt);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Restore this backup?'),
        content: Text(
          'The backup from $date has ${_entries(backup.entries.length)}. '
          '${current == 0 ? 'It also replaces your categories, budgets and savings goals.' : 'It replaces the ${_entries(current)} on this phone, and your categories, budgets and savings goals.'}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Restore'),
          ),
        ],
      ),
    );
    if (confirmed != true) return null;
    await backup.restoreTo(_db);
    return 'Restored ${_entries(backup.entries.length)}';
  });

  static String _entries(int n) => n == 1 ? '1 entry' : '$n entries';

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
        const SectionTitle('Your data'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            ref.watch(cloudProvider).account == null
                ? 'Entries are kept only on this phone. Save a backup somewhere '
                      'else, such as Google Drive, in case you lose it.'
                : 'Your entries are also in your account. A backup file is an '
                      'extra copy that you keep yourself.',
          ),
        ),
        tile(
          Icons.save_alt,
          'Back up',
          last == null
              ? 'No backup yet'
              : 'Last backup: ${DateFormat('d MMMM y').format(last)}',
          _backUp,
        ),
        tile(
          Icons.settings_backup_restore,
          'Restore a backup',
          'Replaces what is on this phone',
          _restore,
        ),
        tile(
          Icons.table_chart_outlined,
          'Export a spreadsheet',
          'All entries, for Excel or Google Sheets',
          _export,
        ),
      ],
    );
  }
}
