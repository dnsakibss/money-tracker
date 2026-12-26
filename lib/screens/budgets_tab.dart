import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../logic/language.dart';
import '../logic/money.dart';
import '../logic/summary.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';
import 'month_tab.dart' show BudgetLabel, tabPadding;

class BudgetsTab extends ConsumerWidget {
  const BudgetsTab({required this.summary, super.key});

  final MonthSummary summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final budgets = ref.watch(budgetsProvider).value ?? const {};
    final categories = [
      for (final c in ref.watch(categoriesProvider).value ?? <Category>[])
        if (c.kind == EntryKind.expense && !c.archived) c,
    ];
    final spent = {for (final c in summary.byCategory) c.category.id: c.amount};
    final withLimit = categories.where((c) => budgets.containsKey(c.id));
    final without = categories.where((c) => !budgets.containsKey(c.id));

    Future<void> edit(Category c) async {
      final answer = await askAmount(
        context,
        title: tr('${c.label} budget', '${c.label} বাজেট'),
        help: tr(
          'The most you want to spend on this each month.',
          'প্রতি মাসে এতে সর্বোচ্চ কত খরচ করতে চান।',
        ),
        current: budgets[c.id],
      );
      if (answer != null) {
        await ref.read(databaseProvider).setBudget(c.id, answer.amount);
      }
    }

    return SmoothScroll(
      builder: (context, controller) => ListView(
        controller: controller,
        padding: tabPadding,
        children: [
          if (withLimit.isEmpty)
            EmptyState(
              icon: Icons.speed,
              title: tr('No budgets yet', 'এখনো কোনো বাজেট নেই'),
              body: tr(
                'Set a monthly limit for a category below. '
                    'The app warns you when you have used 80% of it.',
                'নিচের কোনো খাতে মাসিক সীমা ঠিক করুন। ৮০% খরচ হলে অ্যাপ সতর্ক করবে।',
              ),
            ),
          for (final c in withLimit)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _BudgetCard(
                category: c,
                spent: spent[c.id] ?? 0,
                limit: budgets[c.id]!,
                onTap: () => edit(c),
              ),
            ),
          if (without.isNotEmpty)
            SectionTitle(tr('No limit set', 'সীমা ঠিক করা নেই')),
          for (final c in without)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              leading: CategoryAvatar(c.icon),
              title: Text(c.label),
              subtitle: Text(
                tr(
                  '${formatMoney(spent[c.id] ?? 0)} spent',
                  '${formatMoney(spent[c.id] ?? 0)} খরচ',
                ),
              ),
              trailing: TextButton(
                onPressed: () => edit(c),
                child: Text(tr('Set limit', 'সীমা দিন')),
              ),
              onTap: () => edit(c),
            ),
        ],
      ),
    );
  }
}

class _BudgetCard extends StatelessWidget {
  const _BudgetCard({
    required this.category,
    required this.spent,
    required this.limit,
    required this.onTap,
  });

  final Category category;
  final int spent;
  final int limit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Lively(
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                CategoryAvatar(category.icon),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              category.label,
                              style: theme.textTheme.titleMedium,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            formatMoney(spent),
                            style: theme.textTheme.titleMedium?.figures,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      AmountBar(
                        value: spent / limit,
                        color: budgetLook(context, spent, limit).color,
                      ),
                      const SizedBox(height: 8),
                      BudgetLabel(spent, limit),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
