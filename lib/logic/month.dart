import 'package:intl/intl.dart';

/// Drops the time of day.
DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// A calendar month, such as December 2026.
class Month implements Comparable<Month> {
  Month(int year, int month) : first = DateTime(year, month);

  factory Month.of(DateTime date) => Month(date.year, date.month);

  final DateTime first;

  int get year => first.year;
  int get month => first.month;
  int get days => DateTime(year, month + 1, 0).day;
  DateTime get last => DateTime(year, month, days);

  /// The month [n] months later, or earlier when [n] is negative.
  Month plus(int n) => Month(year, month + n);

  bool contains(DateTime d) => d.year == year && d.month == month;

  /// Sortable form used in the database, such as `2026-12`.
  String get key => '$year-${month.toString().padLeft(2, '0')}';

  String get label => DateFormat('MMMM y').format(first);
  String get name => DateFormat('MMMM').format(first);
  String get shortLabel => DateFormat('MMM').format(first);

  @override
  int compareTo(Month other) => first.compareTo(other.first);

  @override
  bool operator ==(Object other) => other is Month && other.first == first;

  @override
  int get hashCode => first.hashCode;

  @override
  String toString() => key;
}
