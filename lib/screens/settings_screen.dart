import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../logic/language.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';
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
        say(
          tr(
            'Allow notifications for Money Tracker in your phone settings.',
            'ফোনের সেটিংসে গিয়ে এই অ্যাপের নোটিফিকেশন চালু করুন।',
          ),
        );
      }
    } catch (_) {
      say(
        tr('The reminder could not be changed.', 'রিমাইন্ডার বদলানো যায়নি।'),
      );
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
          title: Text(c.label),
          subtitle: c.archived ? Text(tr('Hidden', 'লুকানো')) : null,
          onTap: () => _editCategory(context, c.kind, c),
        ),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          icon: const Icon(Icons.add),
          label: Text(tr('Add category', 'খাত যোগ করুন')),
          onPressed: () => _editCategory(context, kind, null),
        ),
      ),
    ];

    return Scaffold(
      appBar: AppBar(title: Text(tr('Settings', 'সেটিংস'))),
      body: SmoothScroll(
        builder: (context, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              leading: const Icon(Icons.menu_book_outlined),
              title: Text(tr('User manual', 'ব্যবহার নির্দেশিকা')),
              subtitle: Text(tr('How the app works', 'অ্যাপ যেভাবে কাজ করে')),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (context) =>
                      ManualScreen(onDone: () => Navigator.pop(context)),
                ),
              ),
            ),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              leading: const Icon(Icons.translate),
              title: Text(tr('Language', 'ভাষা')),
              trailing: SegmentedButton<Language>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: Language.bangla, label: Text('বাংলা')),
                  ButtonSegment(
                    value: Language.english,
                    label: Text('English'),
                  ),
                ],
                selected: {language},
                onSelectionChanged: (picked) async {
                  await setLanguage(ref, picked.first);
                  // The reminder that is waiting has its text already.
                  if (time != null && context.mounted) {
                    await _setReminder(context, ref, time);
                  }
                },
              ),
            ),
            // Browsers can't show a reminder at a set time while closed.
            if (!kIsWeb)
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                title: Text(tr('Daily reminder', 'প্রতিদিনের রিমাইন্ডার')),
                subtitle: Text(
                  tr(
                    'A nudge to add what you spent today',
                    'আজকের খরচ লেখার কথা মনে করিয়ে দেবে',
                  ),
                ),
                value: time != null,
                onChanged: (on) =>
                    _setReminder(context, ref, on ? _defaultTime : null),
              ),
            if (time != null)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                title: Text(tr('Reminder time', 'রিমাইন্ডারের সময়')),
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
            ...section(
              tr('Spending categories', 'খরচের খাত'),
              EntryKind.expense,
            ),
            ...section(tr('Income categories', 'আয়ের খাত'), EntryKind.income),
            const Copyright(),
          ],
        ),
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
  late final _name = TextEditingController(text: widget.category?.label);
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
          (c.name.toLowerCase() == name.toLowerCase() ||
              c.label.toLowerCase() == name.toLowerCase()),
    );
    if (name.isEmpty || taken) {
      setState(
        () => _error = taken
            ? tr('You already have this one', 'এটি আগে থেকেই আছে')
            : tr('Enter a name', 'একটি নাম লিখুন'),
      );
      return;
    }
    final db = ref.read(databaseProvider);
    final navigator = Navigator.of(context);
    if (widget.category case final c?) {
      await db.updateCategory(
        c.id,
        // A translated built-in name that wasn't changed stays built in.
        name: name == c.label ? c.name : name,
        icon: _icon,
      );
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
      title: Text(
        category == null
            ? tr('New category', 'নতুন খাত')
            : tr('Edit category', 'খাত বদলান'),
      ),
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
                labelText: tr('Name', 'নাম'),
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
              Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text(
                  tr(
                    'Hiding a category removes its budget. Past entries stay.',
                    'খাত লুকালে তার বাজেট মুছে যাবে। আগের এন্ট্রি থাকবে।',
                  ),
                ),
              ),
          ],
        ),
      ),
      actions: [
        if (category != null)
          TextButton(
            onPressed: _toggleArchived,
            child: Text(
              category.archived
                  ? tr('Show again', 'আবার দেখান')
                  : tr('Hide', 'লুকান'),
            ),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(tr('Cancel', 'বাতিল')),
        ),
        FilledButton(onPressed: _save, child: Text(tr('Save', 'সেভ করুন'))),
      ],
    );
  }
}
