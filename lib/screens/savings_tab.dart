import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/language.dart';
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
        title: tr('Savings goal', 'সঞ্চয়ের লক্ষ্য'),
        help: tr(
          'How much you want to keep each month, from '
              '${summary.month.label} on.',
          '${summary.month.label} থেকে প্রতি মাসে কত টাকা জমাতে চান।',
        ),
        current: summary.goal == 0 ? null : summary.goal,
      );
      if (answer != null) {
        await ref
            .read(databaseProvider)
            .setGoal(summary.month, answer.amount ?? 0);
      }
    }

    return SmoothScroll(
      builder: (context, controller) => ListView(
        controller: controller,
        padding: tabPadding,
        children: [
          Lively(child: _GoalCard(summary, onEdit: edit)),
          SectionTitle(tr('Tips from your spending', 'আপনার খরচ থেকে পরামর্শ')),
          if (tips.isEmpty)
            EmptyState(
              icon: Icons.lightbulb_outline,
              title: tr('No tips yet', 'এখনো কোনো পরামর্শ নেই'),
              body: tr(
                'Tips appear as you add income and spending.',
                'আয় ও খরচ যোগ করলে পরামর্শ দেখাবে।',
              ),
            ),
          for (final tip in tips)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Lively(child: TipCard(tip)),
            ),
        ],
      ),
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
                tr('How much do you want to save?', 'কত টাকা জমাতে চান?'),
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 6),
              Text(
                tr(
                  'Set a monthly goal and the app works out what you can spend each day.',
                  'মাসিক লক্ষ্য ঠিক করুন। দিনে কত খরচ করা যাবে, অ্যাপ হিসাব করে দেবে।',
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: onEdit,
                child: Text(tr('Set a goal', 'লক্ষ্য ঠিক করুন')),
              ),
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
                    tr(
                      'Goal: save ${formatMoney(goal)}',
                      'লক্ষ্য: ${formatMoney(goal)} জমানো',
                    ),
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: tr('Change goal', 'লক্ষ্য বদলান'),
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: onEdit,
                ),
              ],
            ),
            const SizedBox(height: 8),
            AmountBar(value: kept / goal),
            const SizedBox(height: 8),
            Text(
              running
                  ? tr(
                      '${formatMoney(kept)} of your income is still unspent.',
                      'আয়ের ${formatMoney(kept)} এখনো খরচ হয়নি।',
                    )
                  : tr(
                      '${formatMoney(kept)} of your income is what you kept.',
                      'আয়ের ${formatMoney(kept)} আপনি জমিয়েছেন।',
                    ),
            ),
            if (running && summary.income > 0) ...[
              const Divider(height: 32),
              Text(
                tr('You can still spend', 'আরও খরচ করতে পারেন'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              Text(
                tr(
                  '${formatMoney(summary.safePerDay, whole: true)} a day',
                  'দিনে ${formatMoney(summary.safePerDay, whole: true)}',
                ),
                style: theme.textTheme.headlineSmall?.figures,
              ),
              Text(
                _toGo(
                  formatMoney(
                    summary.safeToSpend < 0 ? 0 : summary.safeToSpend,
                    whole: true,
                  ),
                  summary.daysLeft,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _toGo(String amount, int days) => tr(
    '$amount in total, with $days ${days == 1 ? 'day' : 'days'} to go',
    'মোট $amount, আর ${localDigits(days)} দিন বাকি',
  );
}
