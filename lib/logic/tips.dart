import '../data/database.dart';
import 'money.dart';
import 'summary.dart';

enum TipTone { warning, idea, good }

class Tip {
  const Tip(this.tone, this.title, this.body);

  final TipTone tone;
  final String title;
  final String body;
}

// A change smaller than this isn't worth a tip.
const _minChange = 200 * paisaPerTaka;
const _minChangePercent = 15;
const _smallPurchase = 200 * paisaPerTaka;
const _manySmallPurchases = 10;

/// Saving tips drawn only from the user's own entries, most urgent first.
///
/// While a month is still running it is compared with the same days of the
/// month before, so a half-finished month doesn't look like a saving.
List<Tip> buildTips(MonthSummary summary, List<EntryItem> previousMonth) {
  if (summary.month.first.isAfter(summary.today)) return const [];
  return [
    ..._goalTips(summary),
    ..._budgetTips(summary),
    ..._changeTips(summary, previousMonth),
    ..._smallPurchaseTips(summary),
  ];
}

Iterable<Tip> _goalTips(MonthSummary s) sync* {
  if (s.income == 0) {
    if (s.spent > 0) {
      yield const Tip(
        TipTone.idea,
        'Add your income',
        'With your income for the month, the app can show what is left and what you can save.',
      );
    }
    return;
  }
  if (s.left < 0) {
    yield Tip(
      TipTone.warning,
      'You spent more than you earned',
      'Spending is ${formatMoney(-s.left, whole: true)} above your income for ${s.month.name}.',
    );
    return;
  }
  if (s.goal == 0) {
    yield Tip(
      TipTone.idea,
      'Set a savings goal',
      'Saving 10% of your income would put aside ${formatMoney(s.income ~/ 10, whole: true)} a month.',
    );
    return;
  }
  final goal = formatMoney(s.goal, whole: true);
  if (s.safeToSpend < 0) {
    yield Tip(
      TipTone.warning,
      'Short of your savings goal',
      'You have ${formatMoney(s.left, whole: true)} left, which is '
          '${formatMoney(-s.safeToSpend, whole: true)} less than your $goal goal.',
    );
  } else if (s.isCurrent) {
    yield Tip(
      TipTone.good,
      'On track to save $goal',
      'Spend up to ${formatMoney(s.safePerDay, whole: true)} a day until the end of the month and you will reach it.',
    );
  } else {
    yield Tip(
      TipTone.good,
      'You reached your savings goal',
      'You kept ${formatMoney(s.left, whole: true)} in ${s.month.name}. The goal was $goal.',
    );
  }
}

Iterable<Tip> _budgetTips(MonthSummary s) sync* {
  for (final c in s.byCategory) {
    final limit = c.budget;
    if (limit == null) continue;
    final name = c.category.name;
    switch (c.state!) {
      case BudgetState.over:
        yield Tip(
          TipTone.warning,
          '$name is over budget',
          'You spent ${formatMoney(c.amount, whole: true)} of ${formatMoney(limit, whole: true)}.',
        );
      case BudgetState.close:
        if (!s.isCurrent) continue;
        yield Tip(
          TipTone.warning,
          '$name is close to its budget',
          '${formatMoney(limit - c.amount, whole: true)} left for ${_days(s.daysLeft)}.',
        );
      case BudgetState.fine:
        // One large payment, such as rent, says nothing about the pace.
        if (!s.isCurrent || s.today.day < 7 || c.count < 4) continue;
        final projected = c.amount * s.month.days ~/ s.today.day;
        if (projected <= limit) continue;
        yield Tip(
          TipTone.idea,
          '$name may go over budget',
          'At this pace it will reach about ${formatMoney(projected, whole: true)}. '
              'The limit is ${formatMoney(limit, whole: true)}.',
        );
    }
  }
}

Iterable<Tip> _changeTips(MonthSummary s, List<EntryItem> previousMonth) sync* {
  final comparable = s.isCurrent
      ? previousMonth.where((e) => e.day.day <= s.today.day)
      : previousMonth;
  final before = {
    for (final c in spendByCategory(comparable, const {})) c.category.id: c,
  };
  final now = {for (final c in s.byCategory) c.category.id: c.amount};
  final lastMonth = s.month.plus(-1).name;
  final when = s.isCurrent ? 'by this day in $lastMonth' : 'in $lastMonth';

  final changes =
      [
        for (final c in before.values)
          (
            name: c.category.name,
            was: c.amount,
            diff: (now[c.category.id] ?? 0) - c.amount,
          ),
      ].where(
        (c) =>
            c.diff.abs() >= _minChange &&
            c.diff.abs() * 100 >= c.was * _minChangePercent,
      );

  final ups = changes.where((c) => c.diff > 0).toList()
    ..sort((a, b) => b.diff.compareTo(a.diff));
  for (final c in ups.take(2)) {
    yield Tip(
      TipTone.idea,
      '${c.name} is up ${(c.diff * 100 / c.was).round()}%',
      'You spent ${formatMoney(c.was + c.diff, whole: true)}, against '
          '${formatMoney(c.was, whole: true)} $when. '
          'Going back to that level would save ${formatMoney(c.diff, whole: true)}.',
    );
  }

  final downs = changes.where((c) => c.diff < 0).toList()
    ..sort((a, b) => a.diff.compareTo(b.diff));
  if (downs.isNotEmpty) {
    final c = downs.first;
    yield Tip(
      TipTone.good,
      '${c.name} is down ${(-c.diff * 100 / c.was).round()}%',
      'That is ${formatMoney(-c.diff, whole: true)} less than $when.',
    );
  }
}

Iterable<Tip> _smallPurchaseTips(MonthSummary s) sync* {
  final small = s.entries
      .where((e) => e.isExpense && e.amount < _smallPurchase)
      .toList();
  if (small.length < _manySmallPurchases) return;
  final total = small.fold(0, (t, e) => t + e.amount);
  yield Tip(
    TipTone.idea,
    'Small purchases add up',
    '${small.length} purchases under ${formatMoney(_smallPurchase)} came to ${formatMoney(total, whole: true)} this month.',
  );
}

String _days(int n) => n == 1 ? 'the last day' : 'the next $n days';
