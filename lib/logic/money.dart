import 'package:intl/intl.dart';

import 'language.dart';

/// Amounts are whole numbers of paisa (100 paisa = 1 taka), so sums are exact.
const paisaPerTaka = 100;

/// The largest amount one entry can hold: 99,99,99,999 taka.
const maxAmount = 999999999 * paisaPerTaka;

final _taka = NumberFormat('#,##,##0', 'en_US');
const _banglaDigits = '০১২৩৪৫৬৭৮৯';

/// Formats paisa as taka with lakh grouping, such as `৳1,25,000`.
/// Paisa are shown only when there are any, unless [whole] rounds them away.
String formatMoney(int paisa, {bool whole = false}) {
  final sign = paisa < 0 ? '-' : '';
  var abs = paisa.abs();
  if (whole) abs = (abs / paisaPerTaka).round() * paisaPerTaka;
  final rest = abs % paisaPerTaka;
  final decimals = rest == 0 ? '' : '.${rest.toString().padLeft(2, '0')}';
  return localDigits(
    '${abs == 0 ? '' : sign}৳${_taka.format(abs ~/ paisaPerTaka)}$decimals',
  );
}

/// Plain text for an amount field, such as `1250` or `1250.50`.
String moneyInputText(int paisa) {
  final rest = paisa % paisaPerTaka;
  final decimals = rest == 0 ? '' : '.${rest.toString().padLeft(2, '0')}';
  return '${paisa ~/ paisaPerTaka}$decimals';
}

/// Reads an amount typed by hand. Accepts commas, ৳ and Bangla digits.
/// Returns null unless it is an amount above zero and within [maxAmount].
int? parseMoney(String input) {
  final buffer = StringBuffer();
  for (final ch in input.split('')) {
    final bangla = _banglaDigits.indexOf(ch);
    buffer.write(bangla >= 0 ? bangla : ch);
  }
  final text = buffer.toString().replaceAll(RegExp(r'[,\s৳]'), '');
  final match = RegExp(r'^(\d{0,9})(?:\.(\d{0,2}))?$').firstMatch(text);
  if (match == null) return null;
  final whole = match[1]!;
  final fraction = match[2] ?? '';
  if (whole.isEmpty && fraction.isEmpty) return null;
  final paisa =
      (whole.isEmpty ? 0 : int.parse(whole)) * paisaPerTaka +
      int.parse(fraction.padRight(2, '0'));
  return paisa > 0 ? paisa : null;
}
