import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/language.dart';
import '../logic/money.dart';
import '../logic/month.dart';
import '../logic/summary.dart';
import '../logic/tips.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';
import '../widgets/ribbon.dart';
import '../widgets/tip_card.dart';
import 'category_sheet.dart';

/// Space so that the last item can scroll clear of the Add button.
const tabPadding = EdgeInsets.fromLTRB(16, 8, 16, 96);

class MonthTab extends ConsumerWidget {
  const MonthTab({required this.summary, required this.tips, super.key});

  final MonthSummary summary;
  final List<Tip> tips;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasTrend = summary.trend.where((t) => t.spent > 0).length > 1;
    return SmoothScroll(
      builder: (context, controller) => ListView(
        controller: controller,
        padding: tabPadding,
        children: [
          Lively(child: _LeftCard(summary)),
          if (summary.isEmpty)
            EmptyState(
              icon: Icons.add_card,
              title: tr(
                'Nothing added for ${summary.month.name}',
                '${summary.month.name} মাসে কিছু যোগ করা হয়নি',
              ),
              body: tr(
                'Tap Add to put in your income or something you bought.',
                'আয় বা কোনো খরচ লিখতে "যোগ করুন" চাপুন।',
              ),
            ),
          if (tips.isNotEmpty) ...[
            const SizedBox(height: 12),
            TipCard(tips.first),
          ],
          if (summary.byCategory.isNotEmpty) ...[
            SectionTitle(tr('Where it went', 'কোথায় খরচ হলো')),
            _CategoryBars(summary),
          ],
          if (hasTrend) ...[
            SectionTitle(tr('Spending by month', 'মাস অনুযায়ী খরচ')),
            _TrendChart(
              summary,
              onMonth: ref.read(selectedMonthProvider.notifier).select,
            ),
          ],
          const Copyright(),
        ],
      ),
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
    final over = summary.left < 0;

    Widget part(String label, int amount) => Expanded(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 12, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                formatMoney(amount),
                style: theme.textTheme.titleMedium?.figures,
              ),
            ),
          ],
        ),
      ),
    );

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DotGrid(
            child: SizedBox(
              height: 152,
              width: double.infinity,
              child: ExcludeSemantics(
                child: Ribbon(
                  slices: spendingSlices(summary),
                  spentShare: spentShare(summary),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  over ? tr('Overspent', 'বেশি খরচ') : tr('Left', 'বাকি আছে'),
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: over ? colors.error : colors.onSurfaceVariant,
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Grow(
                    value: summary.left.abs().toDouble(),
                    builder: (context, shown) => Text(
                      // Counts in whole taka and ends on the exact amount.
                      formatMoney(
                        shown.round(),
                        whole: shown.round() != summary.left.abs(),
                      ),
                      semanticsLabel: formatMoney(summary.left.abs()),
                      style: theme.textTheme.displayMedium?.figures.copyWith(
                        fontWeight: FontWeight.w600,
                        letterSpacing: isBangla ? 0 : -3,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(),
          IntrinsicHeight(
            child: Row(
              children: [
                part(tr('Income', 'আয়'), summary.income),
                const VerticalDivider(width: 1),
                part(tr('Spent', 'খরচ'), summary.spent),
              ],
            ),
          ),
        ],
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
    final slices = spendingSlices(summary);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            for (final (i, c) in summary.byCategory.indexed)
              InkWell(
                onTap: () => showCategorySheet(context, summary, c),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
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
                                    c.category.label,
                                    style: theme.textTheme.bodyLarge,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  formatMoney(c.amount),
                                  style: theme.textTheme.bodyLarge?.figures,
                                ),
                                SizedBox(
                                  width: 44,
                                  child: Text(
                                    _share(c.amount, summary.spent),
                                    textAlign: TextAlign.end,
                                    style: theme.textTheme.bodySmall?.figures
                                        .copyWith(
                                          color: theme
                                              .colorScheme
                                              .onSurfaceVariant,
                                        ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            AmountBar(
                              value: c.amount / largest,
                              slice: slices[i],
                            ),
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
              ),
          ],
        ),
      ),
    );
  }

  static String _share(int part, int total) {
    final percent = part * 100 / total;
    return localDigits(percent < 1 ? '<1%' : '${percent.round()}%');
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
            tr(
              '${look.label}, budget ${formatMoney(limit, whole: true)}',
              '${look.label}, বাজেট ${formatMoney(limit, whole: true)}',
            ),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}

/// Spending over six months. Tapping a bar opens that month.
class _TrendChart extends StatelessWidget {
  const _TrendChart(this.summary, {required this.onMonth});

  final MonthSummary summary;
  final ValueChanged<Month> onMonth;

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
              child: Grow(
                value: 1,
                builder: (context, grown) => BarChart(
                  duration: Duration.zero,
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
                      mouseCursorResolver: (_, response) =>
                          response?.spot == null
                          ? MouseCursor.defer
                          : SystemMouseCursors.click,
                      touchCallback: (event, response) {
                        final bar = response?.spot?.touchedBarGroupIndex;
                        if (event is FlTapUpEvent &&
                            bar != null &&
                            bar != trend.length - 1) {
                          onMonth(trend[bar].month);
                        }
                      },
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
                              toY: t.spent * grown,
                              width: 28,
                              // The month on screen stands out from the rest.
                              color: colors.surfaceContainerHighest,
                              gradient: i == trend.length - 1
                                  ? LinearGradient(
                                      begin: Alignment.bottomCenter,
                                      end: Alignment.topCenter,
                                      colors: [
                                        for (var c = 0; c < 6; c++)
                                          spectrum(context, 1 - c / 5),
                                      ],
                                    )
                                  : null,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(4),
                              ),
                              label: BarChartRodLabel(
                                show: t.spent > 0 && grown == 1,
                                text: _short(t.spent),
                                style: theme.textTheme.labelSmall?.figures,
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
      ),
    );
  }

  /// A label short enough to sit on a bar, such as `৳24.5k`.
  static String _short(int paisa) {
    final taka = paisa / paisaPerTaka;
    String trim(double v) =>
        v.toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '');
    return localDigits(
      taka >= 99950
          ? '৳${trim(taka / 100000)} ${tr('lakh', 'লাখ')}'
          : taka >= 1000
          ? '৳${trim(taka / 1000)}${tr('k', ' হা')}'
          : '৳${taka.round()}',
    );
  }
}
