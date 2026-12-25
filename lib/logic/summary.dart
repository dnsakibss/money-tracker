import 'dart:math';

import '../data/database.dart';
import 'month.dart';

enum BudgetState { fine, close, over }

/// The share of a budget at which the app starts to warn.
const budgetWarnAt = 0.8;

BudgetState budgetState(int spent, int limit) {
  if (spent > limit) return BudgetState.over;
  if (spent >= limit * budgetWarnAt) return BudgetState.close;
  return BudgetState.fine;
}

class CategorySpend {
  const CategorySpend(this.category, this.amount, this.count, this.budget);

  final Category category;
  final int amount;
  final int count;

  /// The monthly limit, or null when there is none.
  final int? budget;

  BudgetState? get state =>
      budget == null ? null : budgetState(amount, budget!);
}

/// Everything the screens show about one month.
class MonthSummary {
  MonthSummary._({
    required this.month,
    required this.today,
    required this.entries,
    required this.income,
    required this.spent,
    required this.byCategory,
    required this.goal,
    required this.trend,
  });

  /// [window] holds the entries of [month] and of the months before it that
  /// [trend] covers.
  factory MonthSummary.from({
    required Month month,
    required DateTime today,
    required List<EntryItem> window,
    required Map<int, int> budgets,
    required int goal,
    int trendMonths = 6,
  }) {
    final entries = window.where((e) => month.contains(e.day)).toList();
    return MonthSummary._(
      month: month,
      today: dateOnly(today),
      entries: entries,
      income: _sum(entries.where((e) => !e.isExpense)),
      spent: _sum(entries.where((e) => e.isExpense)),
      byCategory: spendByCategory(entries, budgets),
      goal: goal,
      trend: [
        for (var i = trendMonths - 1; i >= 0; i--)
          (
            month: month.plus(-i),
            spent: _sum(
              window.where(
                (e) => e.isExpense && month.plus(-i).contains(e.day),
              ),
            ),
          ),
      ],
    );
  }

  final Month month;
  final DateTime today;
  final List<EntryItem> entries;
  final int income;
  final int spent;

  /// Expense categories with spending this month, largest first.
  final List<CategorySpend> byCategory;

  /// The savings goal, or 0 when there is none.
  final int goal;

  /// Spending per month, oldest first, ending with [month].
  final List<({Month month, int spent})> trend;

  int get left => income - spent;
  bool get isCurrent => month.contains(today);
  bool get isEmpty => entries.isEmpty;

  /// Days left in the month, counting today. 0 when the month is over.
  int get daysLeft {
    if (isCurrent) return month.days - today.day + 1;
    return month.last.isBefore(today) ? 0 : month.days;
  }

  /// What can be spent for the rest of the month while still meeting the goal.
  int get safeToSpend => left - goal;

  int get safePerDay => daysLeft == 0 ? 0 : max(0, safeToSpend) ~/ daysLeft;
}

int _sum(Iterable<EntryItem> items) => items.fold(0, (t, e) => t + e.amount);

List<CategorySpend> spendByCategory(
  Iterable<EntryItem> entries,
  Map<int, int> budgets,
) {
  final groups = <int, List<EntryItem>>{};
  for (final e in entries.where((e) => e.isExpense)) {
    groups.putIfAbsent(e.category.id, () => []).add(e);
  }
  return [
    for (final group in groups.values)
      CategorySpend(
        group.first.category,
        _sum(group),
        group.length,
        budgets[group.first.category.id],
      ),
  ]..sort((a, b) => b.amount.compareTo(a.amount));
}
