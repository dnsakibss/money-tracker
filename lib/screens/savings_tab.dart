import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/money.dart';
import '../logic/summary.dart';
import '../logic/tips.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';
import '../widgets/tip_card.dart';
import 'month_tab.dart' show tabPadding;

class SavingsTab extends ConsumerWidget {
  const SavingsTab({required this.summary, required this.tips, super.key});

  final MonthSummary summary;
  final List<Tip> tips;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Future<void> edit() async {
      final answer = await askAmount(
        context,
        title: 'Savings goal',
        help:
            'How much you want to keep each month, from '
            '${summary.month.label} on.',
        current: summary.goal == 0 ? null : summary.goal,
      );
      if (answer != null) {
        await ref
            .read(databaseProvider)
            .setGoal(summary.month, answer.amount ?? 0);
      }
    }

    return ListView(
      primary: false,
      padding: tabPadding,
      children: [
        Lively(child: _GoalCard(summary, onEdit: edit)),
        const SectionTitle('Tips from your spending'),
        if (tips.isEmpty)
          const EmptyState(
            icon: Icons.lightbulb_outline,
            title: 'No tips yet',
            body: 'Tips appear as you add income and spending.',
          ),
        for (final tip in tips)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Lively(child: TipCard(tip)),
          ),
      ],
    );
  }
}

class _GoalCard extends StatelessWidget {
  const _GoalCard(this.summary, {required this.onEdit});

  final MonthSummary summary;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final goal = summary.goal;
    if (goal == 0) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'How much do you want to save?',
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 6),
              const Text(
                'Set a monthly goal and the app works out what you can spend each day.',
              ),
              const SizedBox(height: 16),
              FilledButton(onPressed: onEdit, child: const Text('Set a goal')),
            ],
          ),
        ),
      );
    }

    final kept = summary.left < 0 ? 0 : summary.left;
    final running = summary.daysLeft > 0;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Goal: save ${formatMoney(goal)}',
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: 'Change goal',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: onEdit,
                ),
              ],
            ),
            const SizedBox(height: 8),
            AmountBar(value: kept / goal),
            const SizedBox(height: 8),
            Text(
              '${formatMoney(kept)} of your income is '
              '${running ? 'still unspent' : 'what you kept'}.',
            ),
            if (running && summary.income > 0) ...[
              const Divider(height: 32),
              Text(
                'You can still spend',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              Text(
                '${formatMoney(summary.safePerDay, whole: true)} a day',
                style: theme.textTheme.headlineSmall?.figures,
              ),
              Text(
                '${formatMoney(summary.safeToSpend < 0 ? 0 : summary.safeToSpend, whole: true)}'
                ' in total, with ${summary.daysLeft} '
                '${summary.daysLeft == 1 ? 'day' : 'days'} to go',
              ),
            ],
          ],
        ),
      ),
    );
  }
}
