import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../logic/language.dart';
import '../logic/money.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';
import 'entry_sheet.dart';
import 'month_tab.dart' show tabPadding;

class EntriesTab extends ConsumerWidget {
  const EntriesTab({required this.entries, super.key});

  /// Newest first.
  final List<EntryItem> entries;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (entries.isEmpty) {
      return SingleChildScrollView(
        child: EmptyState(
          icon: Icons.list_alt,
          title: tr('No entries this month', 'এ মাসে কোনো এন্ট্রি নেই'),
          body: tr(
            'Everything you add shows up here, day by day.',
            'যা যোগ করবেন, দিন অনুযায়ী এখানে দেখাবে।',
          ),
        ),
      );
    }
    final today = ref.watch(todayProvider);
    return SmoothScroll(
      builder: (context, controller) => ListView.builder(
        controller: controller,
        padding: tabPadding,
        itemCount: entries.length,
        itemBuilder: (context, i) {
          final item = entries[i];
          final startsDay = i == 0 || entries[i - 1].day != item.day;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (startsDay) SectionTitle(dayLabel(item.day, today)),
              _EntryTile(item),
            ],
          );
        },
      ),
    );
  }
}

String dayLabel(DateTime day, DateTime today) {
  if (day == today) return tr('Today', 'আজ');
  if (day == DateTime(today.year, today.month, today.day - 1)) {
    return tr('Yesterday', 'গতকাল');
  }
  return weekdayDate(day);
}

class _EntryTile extends ConsumerWidget {
  const _EntryTile(this.item);

  final EntryItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final note = item.entry.note;
    return Dismissible(
      key: ValueKey(item.entry.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: theme.colorScheme.errorContainer,
        child: Icon(Icons.delete, color: theme.colorScheme.onErrorContainer),
      ),
      onDismissed: (_) => deleteWithUndo(
        ScaffoldMessenger.of(context),
        ref.read(databaseProvider),
        item.entry,
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 4),
        leading: CategoryAvatar(item.category.icon),
        title: Text(item.category.label),
        subtitle: note.isEmpty ? null : Text(note),
        trailing: Text(
          '${item.isExpense ? '' : '+'}${formatMoney(item.amount)}',
          style: theme.textTheme.titleMedium?.figures.copyWith(
            fontWeight: item.isExpense ? FontWeight.w400 : FontWeight.w600,
          ),
        ),
        onTap: () => showEntrySheet(context, item: item),
      ),
    );
  }
}

Future<void> deleteWithUndo(
  ScaffoldMessengerState messenger,
  AppDatabase db,
  Entry entry,
) async {
  await db.deleteEntry(entry.id);
  messenger
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: Text(tr('Entry deleted', 'এন্ট্রি মুছে ফেলা হয়েছে')),
        persist: false,
        action: SnackBarAction(
          label: tr('Undo', 'ফিরিয়ে আনুন'),
          onPressed: () => db.restoreEntry(entry),
        ),
      ),
    );
}
