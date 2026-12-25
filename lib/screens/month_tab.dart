import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/money.dart';
import '../logic/summary.dart';
import '../logic/tips.dart';
import '../widgets/common.dart';
import '../widgets/tip_card.dart';

/// Space so that the last item can scroll clear of the Add button.
const tabPadding = EdgeInsets.fromLTRB(16, 8, 16, 96);

class MonthTab extends StatelessWidget {
  const MonthTab({required this.summary, required this.tips, super.key});

  final MonthSummary summary;
  final List<Tip> tips;

  @override
  Widget build(BuildContext context) {
    final hasTrend = summary.trend.where((t) => t.spent > 0).length > 1;
    return ListView(
      padding: tabPadding,
      children: [
        _LeftCard(summary),
        if (summary.isEmpty)
          EmptyState(
            icon: Icons.add_card,
            title: 'Nothing added for ${summary.month.name}',
            body: 'Tap Add to put in your income or something you bought.',
          ),
        if (tips.isNotEmpty) ...[
          const SizedBox(height: 12),
          TipCard(tips.first),
        ],
        if (summary.byCategory.isNotEmpty) ...[
          const SectionTitle('Where it went'),
          _CategoryBars(summary),
        ],
        if (hasTrend) ...[
          const SectionTitle('Spending by month'),
          _TrendChart(summary),
        ],
      ],
    );
  }
}

class _LeftCard extends StatelessWidget {
  const _LeftCard(this.summary);

  final MonthSummary summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final on = colors.onPrimaryContainer;
    final over = summary.left < 0;

    Widget part(String label, int amount) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.bodyMedium?.copyWith(color: on)),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              formatMoney(amount),
              style: theme.textTheme.titleMedium?.copyWith(color: on),
            ),
          ),
        ],
      ),
    );

    return Card(
      color: colors.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              over ? 'Overspent' : 'Left',
              style: theme.textTheme.titleSmall?.copyWith(color: on),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                formatMoney(summary.left.abs()),
                style: theme.textTheme.displaySmall?.copyWith(
                  color: on,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                part('Income', summary.income),
                const SizedBox(width: 16),
                part('Spent', summary.spent),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Categories ranked by spending. Bar length is the amount relative to the
/// largest category; budget warnings carry an icon and words.
class _CategoryBars extends StatelessWidget {
  const _CategoryBars(this.summary);

  final MonthSummary summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final largest = summary.byCategory.first.amount;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(
          children: [
            for (final c in summary.byCategory)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: [
                    CategoryAvatar(c.category.icon),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  c.category.name,
                                  style: theme.textTheme.bodyLarge,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                formatMoney(c.amount),
                                style: theme.textTheme.bodyLarge?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              SizedBox(
                                width: 44,
                                child: Text(
                                  _share(c.amount, summary.spent),
                                  textAlign: TextAlign.end,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          AmountBar(value: c.amount / largest),
                          if (c.state != null && c.state != BudgetState.fine)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: BudgetLabel(c.amount, c.budget!),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  static String _share(int part, int total) {
    final percent = part * 100 / total;
    return percent < 1 ? '<1%' : '${percent.round()}%';
  }
}

class BudgetLabel extends StatelessWidget {
  const BudgetLabel(this.spent, this.limit, {super.key});

  final int spent;
  final int limit;

  @override
  Widget build(BuildContext context) {
    final look = budgetLook(context, spent, limit);
    return Row(
      children: [
        Icon(look.icon, size: 16, color: look.color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            '${look.label}, budget ${formatMoney(limit, whole: true)}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}

class _TrendChart extends StatelessWidget {
  const _TrendChart(this.summary);

  final MonthSummary summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final trend = summary.trend;
    final top = trend.map((t) => t.spent).reduce((a, b) => a > b ? a : b);
    const none = AxisTitles();

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
        child: Semantics(
          label: [
            for (final t in trend) '${t.month.name} ${formatMoney(t.spent)}',
          ].join(', '),
          child: ExcludeSemantics(
            child: SizedBox(
              height: 170,
              child: BarChart(
                BarChartData(
                  maxY: top * 1.2,
                  alignment: BarChartAlignment.spaceAround,
                  gridData: const FlGridData(show: false),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    leftTitles: none,
                    rightTitles: none,
                    topTitles: none,
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 28,
                        getTitlesWidget: (value, _) => Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            trend[value.toInt()].month.shortLabel,
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                      ),
                    ),
                  ),
                  barTouchData: BarTouchData(
                    touchTooltipData: BarTouchTooltipData(
                      fitInsideHorizontally: true,
                      fitInsideVertically: true,
                      getTooltipColor: (_) => colors.inverseSurface,
                      getTooltipItem: (group, _, _, _) => BarTooltipItem(
                        '${trend[group.x].month.label}\n${formatMoney(trend[group.x].spent)}',
                        theme.textTheme.bodySmall!.copyWith(
                          color: colors.onInverseSurface,
                        ),
                      ),
                    ),
                  ),
                  barGroups: [
                    for (final (i, t) in trend.indexed)
                      BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: t.spent.toDouble(),
                            width: 24,
                            // The month on screen stands out from the rest.
                            color: i == trend.length - 1
                                ? colors.primary
                                : colors.outlineVariant,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(4),
                            ),
                            label: BarChartRodLabel(
                              show: t.spent > 0,
                              text: _short(t.spent),
                              style: theme.textTheme.labelSmall,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// A label short enough to sit on a bar, such as `৳24.5k`.
  static String _short(int paisa) {
    final taka = paisa / paisaPerTaka;
    String trim(double v) =>
        v.toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '');
    if (taka >= 99950) return '৳${trim(taka / 100000)} lakh';
    if (taka >= 1000) return '৳${trim(taka / 1000)}k';
    return '৳${taka.round()}';
  }
}
