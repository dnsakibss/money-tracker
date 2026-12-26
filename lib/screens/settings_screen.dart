import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import 'account_section.dart';
import 'data_section.dart';
import 'manual_screen.dart';

const _reminderKey = 'reminder';
const _defaultTime = TimeOfDay(hour: 21, minute: 0);

/// Reads a stored reminder such as `21:00`. Null means it is off.
TimeOfDay? _parseTime(String? value) {
  if (value == null || value.isEmpty) return null;
  final parts = value.split(':').map(int.parse).toList();
  return TimeOfDay(hour: parts[0], minute: parts[1]);
}

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _setReminder(
    BuildContext context,
    WidgetRef ref,
    TimeOfDay? time,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final db = ref.read(databaseProvider);
    final reminders = ref.read(remindersProvider);
    void say(String text) => messenger
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(text)));
    try {
      if (time == null) {
        await reminders.disable();
        await db.setSetting(_reminderKey, '');
      } else if (await reminders.enable(time.hour, time.minute)) {
        await db.setSetting(_reminderKey, '${time.hour}:${time.minute}');
      } else {
        say('Allow notifications for Money Tracker in your phone settings.');
      }
    } catch (_) {
      say('The reminder could not be changed.');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider).value ?? const {};
    final time = _parseTime(settings[_reminderKey]);
    final categories = ref.watch(categoriesProvider).value ?? <Category>[];

    List<Widget> section(String title, EntryKind kind) => [
      SectionTitle(title),
      for (final c in categories.where((c) => c.kind == kind))
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          leading: CategoryAvatar(c.icon),
          title: Text(c.name),
          subtitle: c.archived ? const Text('Hidden') : null,
          onTap: () => _editCategory(context, c.kind, c),
        ),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          icon: const Icon(Icons.add),
          label: const Text('Add category'),
          onPressed: () => _editCategory(context, kind, null),
        ),
      ),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            leading: const Icon(Icons.menu_book_outlined),
            title: const Text('User manual'),
            subtitle: const Text('How the app works'),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (context) =>
                    ManualScreen(onDone: () => Navigator.pop(context)),
              ),
            ),
          ),
          // Browsers can't show a reminder at a set time while closed.
          if (!kIsWeb)
            SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              title: const Text('Daily reminder'),
              subtitle: const Text('A nudge to add what you spent today'),
              value: time != null,
              onChanged: (on) =>
                  _setReminder(context, ref, on ? _defaultTime : null),
            ),
          if (time != null)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              title: const Text('Reminder time'),
              trailing: Text(
                time.format(context),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              onTap: () async {
                final picked = await showTimePicker(
                  context: context,
                  initialTime: time,
                );
                if (picked != null && context.mounted) {
                  await _setReminder(context, ref, picked);
                }
              },
            ),
          const AccountSection(),
          const DataSection(),
          ...section('Spending categories', EntryKind.expense),
          ...section('Income categories', EntryKind.income),
          const MadeBy(),
        ],
      ),
    );
  }
}

Future<void> _editCategory(
  BuildContext context,
  EntryKind kind,
  Category? category,
) => showDialog<void>(
  context: context,
  builder: (_) => _CategoryDialog(kind: kind, category: category),
);

class _CategoryDialog extends ConsumerStatefulWidget {
  const _CategoryDialog({required this.kind, this.category});

  final EntryKind kind;
  final Category? category;

  @override
  ConsumerState<_CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends ConsumerState<_CategoryDialog> {
  late final _name = TextEditingController(text: widget.category?.name);
  late String _icon = widget.category?.icon ?? 'other';
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final others = ref.read(categoriesProvider).value ?? <Category>[];
    final taken = others.any(
      (c) =>
          c.id != widget.category?.id &&
          c.kind == widget.kind &&
          c.name.toLowerCase() == name.toLowerCase(),
    );
    if (name.isEmpty || taken) {
      setState(
        () => _error = taken ? 'You already have this one' : 'Enter a name',
      );
      return;
    }
    final db = ref.read(databaseProvider);
    final navigator = Navigator.of(context);
    if (widget.category case final c?) {
      await db.updateCategory(c.id, name: name, icon: _icon);
    } else {
      await db.addCategory(name, _icon, widget.kind);
    }
    navigator.pop();
  }

  Future<void> _toggleArchived() async {
    final c = widget.category!;
    final navigator = Navigator.of(context);
    await ref.read(databaseProvider).setArchived(c.id, !c.archived);
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final category = widget.category;
    return AlertDialog(
      title: Text(category == null ? 'New category' : 'Edit category'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _name,
              autofocus: category == null,
              maxLength: 40,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Name',
                counterText: '',
                errorText: _error,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              children: [
                for (final MapEntry(:key, :value) in categoryIcons.entries)
                  IconButton(
                    tooltip: key,
                    isSelected: key == _icon,
                    style: key == _icon
                        ? IconButton.styleFrom(
                            backgroundColor: Theme.of(context)
                                .colorScheme
                                .primary,
                            foregroundColor: Theme.of(context)
                                .colorScheme
                                .onPrimary,
                          )
                        : null,
                    icon: Icon(value),
                    onPressed: () => setState(() => _icon = key),
                  ),
              ],
            ),
            if (category != null && !category.archived)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text(
                  'Hiding a category removes its budget. Past entries stay.',
                ),
              ),
          ],
        ),
      ),
      actions: [
        if (category != null)
          TextButton(
            onPressed: _toggleArchived,
            child: Text(category.archived ? 'Show again' : 'Hide'),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
