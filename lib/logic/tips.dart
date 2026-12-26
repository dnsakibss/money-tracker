import '../data/database.dart';
import 'language.dart';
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
      yield Tip(
        TipTone.idea,
        tr('Add your income', 'আপনার আয় যোগ করুন'),
        tr(
          'With your income for the month, the app can show what is left and what you can save.',
          'মাসের আয় লিখলে কত বাকি আছে ও কত জমাতে পারবেন, অ্যাপ দেখাতে পারবে।',
        ),
      );
    }
    return;
  }
  if (s.left < 0) {
    yield Tip(
      TipTone.warning,
      tr('You spent more than you earned', 'আয়ের চেয়ে খরচ বেশি হয়েছে'),
      tr(
        'Spending is ${formatMoney(-s.left, whole: true)} above your income for ${s.month.name}.',
        '${s.month.name} মাসে আয়ের চেয়ে ${formatMoney(-s.left, whole: true)} বেশি খরচ হয়েছে।',
      ),
    );
    return;
  }
  if (s.goal == 0) {
    yield Tip(
      TipTone.idea,
      tr('Set a savings goal', 'সঞ্চয়ের লক্ষ্য ঠিক করুন'),
      tr(
        'Saving 10% of your income would put aside ${formatMoney(s.income ~/ 10, whole: true)} a month.',
        'আয়ের ১০% জমালে মাসে ${formatMoney(s.income ~/ 10, whole: true)} জমবে।',
      ),
    );
    return;
  }
  final goal = formatMoney(s.goal, whole: true);
  if (s.safeToSpend < 0) {
    yield Tip(
      TipTone.warning,
      tr('Short of your savings goal', 'সঞ্চয়ের লক্ষ্য থেকে পিছিয়ে'),
      tr(
        'You have ${formatMoney(s.left, whole: true)} left, which is '
            '${formatMoney(-s.safeToSpend, whole: true)} less than your $goal goal.',
        'আপনার ${formatMoney(s.left, whole: true)} বাকি আছে, যা $goal লক্ষ্যের চেয়ে ${formatMoney(-s.safeToSpend, whole: true)} কম।',
      ),
    );
  } else if (s.isCurrent) {
    yield Tip(
      TipTone.good,
      tr('On track to save $goal', '$goal জমানোর পথেই আছেন'),
      tr(
        'Spend up to ${formatMoney(s.safePerDay, whole: true)} a day until the end of the month and you will reach it.',
        'মাসের শেষ পর্যন্ত দিনে ${formatMoney(s.safePerDay, whole: true)} এর মধ্যে খরচ রাখলে লক্ষ্যে পৌঁছাবেন।',
      ),
    );
  } else {
    yield Tip(
      TipTone.good,
      tr('You reached your savings goal', 'সঞ্চয়ের লক্ষ্য পূরণ হয়েছে'),
      tr(
        'You kept ${formatMoney(s.left, whole: true)} in ${s.month.name}. The goal was $goal.',
        '${s.month.name} মাসে ${formatMoney(s.left, whole: true)} জমিয়েছেন। লক্ষ্য ছিল $goal।',
      ),
    );
  }
}

Iterable<Tip> _budgetTips(MonthSummary s) sync* {
  for (final c in s.byCategory) {
    final limit = c.budget;
    if (limit == null) continue;
    final name = c.category.label;
    switch (c.state!) {
      case BudgetState.over:
        yield Tip(
          TipTone.warning,
          tr('$name is over budget', '$name বাজেট ছাড়িয়ে গেছে'),
          tr(
            'You spent ${formatMoney(c.amount, whole: true)} of ${formatMoney(limit, whole: true)}.',
            '${formatMoney(limit, whole: true)} এর মধ্যে ${formatMoney(c.amount, whole: true)} খরচ হয়েছে।',
          ),
        );
      case BudgetState.close:
        if (!s.isCurrent) continue;
        yield Tip(
          TipTone.warning,
          tr('$name is close to its budget', '$name বাজেটের কাছাকাছি'),
          tr(
            '${formatMoney(limit - c.amount, whole: true)} left for ${_days(s.daysLeft)}.',
            '${_days(s.daysLeft)} ${formatMoney(limit - c.amount, whole: true)} বাকি।',
          ),
        );
      case BudgetState.fine:
        // One large payment, such as rent, says nothing about the pace.
        if (!s.isCurrent || s.today.day < 7 || c.count < 4) continue;
        final projected = c.amount * s.month.days ~/ s.today.day;
        if (projected <= limit) continue;
        yield Tip(
          TipTone.idea,
          tr('$name may go over budget', '$name বাজেট ছাড়াতে পারে'),
          tr(
            'At this pace it will reach about ${formatMoney(projected, whole: true)}. '
                'The limit is ${formatMoney(limit, whole: true)}.',
            'এভাবে চললে প্রায় ${formatMoney(projected, whole: true)} হবে। সীমা ${formatMoney(limit, whole: true)}।',
          ),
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
  final when = s.isCurrent
      ? tr('by this day in $lastMonth', '$lastMonth মাসের এই দিন পর্যন্ত')
      : tr('in $lastMonth', '$lastMonth মাসে');

  final changes =
      [
        for (final c in before.values)
          (
            name: c.category.label,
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
      tr(
        '${c.name} is up ${(c.diff * 100 / c.was).round()}%',
        '${c.name} ${localDigits((c.diff * 100 / c.was).round())}% বেড়েছে',
      ),
      tr(
        'You spent ${formatMoney(c.was + c.diff, whole: true)}, against '
            '${formatMoney(c.was, whole: true)} $when. '
            'Going back to that level would save ${formatMoney(c.diff, whole: true)}.',
        'এবার ${formatMoney(c.was + c.diff, whole: true)} খরচ হয়েছে, $when ছিল ${formatMoney(c.was, whole: true)}। আগের মতো রাখলে ${formatMoney(c.diff, whole: true)} বাঁচবে।',
      ),
    );
  }

  final downs = changes.where((c) => c.diff < 0).toList()
    ..sort((a, b) => a.diff.compareTo(b.diff));
  if (downs.isNotEmpty) {
    final c = downs.first;
    yield Tip(
      TipTone.good,
      tr(
        '${c.name} is down ${(-c.diff * 100 / c.was).round()}%',
        '${c.name} ${localDigits((-c.diff * 100 / c.was).round())}% কমেছে',
      ),
      tr(
        'That is ${formatMoney(-c.diff, whole: true)} less than $when.',
        '$when এর চেয়ে ${formatMoney(-c.diff, whole: true)} কম।',
      ),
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
    tr('Small purchases add up', 'ছোট ছোট খরচ মিলে অনেক হয়'),
    tr(
      '${small.length} purchases under ${formatMoney(_smallPurchase)} came to ${formatMoney(total, whole: true)} this month.',
      'এ মাসে ${formatMoney(_smallPurchase)} এর কম ${localDigits(small.length)}টি খরচ মিলে ${formatMoney(total, whole: true)} হয়েছে।',
    ),
  );
}

String _days(int n) => n == 1
    ? tr('the last day', 'শেষ দিনের জন্য')
    : tr('the next $n days', 'আগামী ${localDigits(n)} দিনের জন্য');
