import 'package:flutter_test/flutter_test.dart';
import 'package:money_tracker/data/database.dart';
import 'package:money_tracker/logic/money.dart';
import 'package:money_tracker/logic/month.dart';
import 'package:money_tracker/logic/summary.dart';
import 'package:money_tracker/logic/tips.dart';

const food = Category(
  id: 1,
  uid: 'food',
  name: 'Food',
  icon: 'food',
  kind: EntryKind.expense,
  archived: false,
);
const rent = Category(
  id: 2,
  uid: 'rent',
  name: 'Rent',
  icon: 'home',
  kind: EntryKind.expense,
  archived: false,
);
const salary = Category(
  id: 3,
  uid: 'salary',
  name: 'Salary',
  icon: 'salary',
  kind: EntryKind.income,
  archived: false,
);

int _id = 0;
EntryItem item(Category c, num taka, DateTime day) => EntryItem(
  Entry(
    id: _id++,
    uid: '$_id',
    amount: (taka * 100).round(),
    categoryId: c.id,
    day: day,
    note: '',
  ),
  c,
);

void main() {
  group('money', () {
    test('formats with lakh grouping', () {
      expect(formatMoney(12500000), '৳1,25,000');
      expect(formatMoney(1234567890), '৳1,23,45,678.90');
      expect(formatMoney(5), '৳0.05');
      expect(formatMoney(-250000), '-৳2,500');
      expect(formatMoney(12550, whole: true), '৳126');
      expect(formatMoney(-20, whole: true), '৳0');
    });

    test('reads typed amounts', () {
      expect(parseMoney('250'), 25000);
      expect(parseMoney('1,250.5'), 125050);
      expect(parseMoney('৳ ১২৫'), 12500);
      expect(parseMoney('.5'), 50);
      expect(parseMoney('12.'), 1200);
      expect(parseMoney('999999999'), maxAmount);
    });

    test('rejects what is not an amount above zero', () {
      for (final bad in ['', '0', '0.00', '.', '1.234', '1.2.3', '-5', 'abc']) {
        expect(parseMoney(bad), isNull, reason: bad);
      }
      expect(parseMoney('9999999999'), isNull);
    });

    test('field text reads back as the same amount', () {
      for (final amount in [1, 100, 125050, maxAmount]) {
        expect(parseMoney(moneyInputText(amount)), amount);
      }
    });
  });

  test('months cross year ends and know their length', () {
    expect(Month(2026, 12).plus(1), Month(2027, 1));
    expect(Month(2026, 1).plus(-1), Month(2025, 12));
    expect(Month(2028, 2).days, 29);
    expect(Month(2026, 3).key, '2026-03');
  });

  group('summary', () {
    final dec = Month(2026, 12);
    MonthSummary build(
      List<EntryItem> window, {
      DateTime? today,
      Map<int, int> budgets = const {},
      int goal = 0,
    }) => MonthSummary.from(
      month: dec,
      today: today ?? DateTime(2026, 12, 22),
      window: window,
      budgets: budgets,
      goal: goal,
    );

    test('adds up the month and ignores other months', () {
      final s = build([
        item(salary, 50000, DateTime(2026, 12, 1)),
        item(rent, 15000, DateTime(2026, 12, 2)),
        item(food, 5000, DateTime(2026, 12, 31)),
        item(food, 999, DateTime(2026, 11, 30)),
      ], goal: 1000000);
      expect(s.income, 5000000);
      expect(s.spent, 2000000);
      expect(s.byCategory.map((c) => c.category.name), ['Rent', 'Food']);
      expect(s.trend.length, 6);
      expect(s.trend[4].spent, 99900);
      expect(s.trend.last.spent, 2000000);
      expect(s.safeToSpend, 2000000);
      // 22 to 31 December, counting today.
      expect(s.daysLeft, 10);
      expect(s.safePerDay, 200000);
    });

    test('days left on the last day, past months and future months', () {
      expect(build([], today: DateTime(2026, 12, 31)).daysLeft, 1);
      expect(build([], today: DateTime(2027, 1, 1)).daysLeft, 0);
      expect(build([], today: DateTime(2026, 11, 30)).daysLeft, 31);
    });

    test('budget states change at 80% and above 100%', () {
      expect(budgetState(7999, 10000), BudgetState.fine);
      expect(budgetState(8000, 10000), BudgetState.close);
      expect(budgetState(10000, 10000), BudgetState.close);
      expect(budgetState(10001, 10000), BudgetState.over);
    });

    List<String> titles(MonthSummary s, [List<EntryItem> before = const []]) =>
        [for (final t in buildTips(s, before)) t.title];

    test('compares a running month with the same days last month', () {
      final before = [
        item(food, 5000, DateTime(2026, 11, 10)),
        item(food, 9000, DateTime(2026, 11, 28)),
      ];
      final now = [item(food, 6000, DateTime(2026, 12, 10))];
      expect(titles(build(now), before), contains('Food is up 20%'));
      // Once the month is over, the whole of November counts.
      expect(
        titles(build(now, today: DateTime(2027, 1, 5)), before),
        contains('Food is down 57%'),
      );
    });

    test('stays quiet about small changes', () {
      final before = [item(food, 500, DateTime(2026, 11, 10))];
      final now = [item(food, 650, DateTime(2026, 12, 10))];
      expect(
        titles(build(now), before).where((t) => t.startsWith('Food')),
        isEmpty,
      );
    });

    test('warns about pace, but not for one large payment', () {
      final daily = [
        for (var d = 1; d <= 10; d++) item(food, 300, DateTime(2026, 12, d)),
      ];
      final once = [item(rent, 7000, DateTime(2026, 12, 1))];
      final s = build(
        [...daily, ...once],
        today: DateTime(2026, 12, 10),
        budgets: {food.id: 800000, rent.id: 1000000},
      );
      expect(titles(s), contains('Food may go over budget'));
      expect(titles(s), isNot(contains('Rent may go over budget')));
    });

    test('goal tips match the numbers', () {
      final income = item(salary, 10000, DateTime(2026, 12, 1));
      final spent = item(rent, 8000, DateTime(2026, 12, 2));
      expect(titles(build([spent])).first, 'Add your income');
      expect(titles(build([income, spent])).first, 'Set a savings goal');
      expect(
        titles(build([income, spent], goal: 300000)).first,
        'Short of your savings goal',
      );
      expect(
        titles(build([income, spent], goal: 100000)).first,
        'On track to save ৳1,000',
      );
      expect(
        titles(build([income, spent, spent])).first,
        'You spent more than you earned',
      );
    });

    test('has no tips for an empty or future month', () {
      expect(titles(build([])), isEmpty);
      expect(
        titles(
          build([
            item(rent, 100, DateTime(2026, 12, 1)),
          ], today: DateTime(2026, 11, 1)),
        ),
        isEmpty,
      );
    });
  });
}
