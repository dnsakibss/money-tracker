import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../logic/language.dart';
import '../logic/money.dart';
import '../logic/summary.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';
import 'entry_sheet.dart';
import 'month_tab.dart' show BudgetLabel;

/// Shows what was bought in one category this month. Tapping an entry closes
/// the list and opens the entry.
Future<void> showCategorySheet(
  BuildContext context,
  MonthSummary summary,
  CategorySpend spend,
) async {
  final picked = await showModalBottomSheet<EntryItem>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _CategorySheet(summary, spend),
  );
  if (picked != null && context.mounted) {
    await showEntrySheet(context, item: picked);
  }
}

class _CategorySheet extends StatelessWidget {
  const _CategorySheet(this.summary, this.spend);

  final MonthSummary summary;
  final CategorySpend spend;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entries = [
      for (final e in summary.entries)
        if (e.category.id == spend.category.id) e,
    ];
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.75,
      ),
      child: SmoothScroll(
        builder: (context, controller) => ListView(
          controller: controller,
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            Row(
              children: [
                CategoryAvatar(spend.category.icon),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    tr(
                      '${spend.category.label} in ${summary.month.name}',
                      '${summary.month.name} মাসে ${spend.category.label}',
                    ),
                    style: theme.textTheme.titleLarge,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              formatMoney(spend.amount),
              style: theme.textTheme.headlineMedium?.figures.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              spend.count == 1
                  ? tr('1 purchase', '১টি খরচ')
                  : tr(
                      '${spend.count} purchases, about '
                          '${formatMoney(spend.amount ~/ spend.count, whole: true)} each',
                      '${localDigits(spend.count)}টি খরচ, গড়ে ${formatMoney(spend.amount ~/ spend.count, whole: true)}',
                    ),
            ),
            if (spend.budget != null) ...[
              const SizedBox(height: 12),
              AmountBar(
                value: spend.amount / spend.budget!,
                color: budgetLook(context, spend.amount, spend.budget!).color,
              ),
              const SizedBox(height: 8),
              BudgetLabel(spend.amount, spend.budget!),
            ],
            const Divider(height: 32),
            for (final e in entries)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  e.entry.note.isEmpty ? spend.category.label : e.entry.note,
                ),
                subtitle: Text(weekdayDate(e.day)),
                trailing: Text(
                  formatMoney(e.amount),
                  style: theme.textTheme.titleMedium?.figures,
                ),
                onTap: () => Navigator.pop(context, e),
              ),
          ],
        ),
      ),
    );
  }
}
