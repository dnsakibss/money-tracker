import '../data/database.dart';

enum Language { english, bangla }

/// The language everything is shown in. Set by `languageProvider`, which also
/// makes every screen build again.
Language language = Language.english;

bool get isBangla => language == Language.bangla;

/// Picks the text for the chosen language. The two always stand side by side
/// in the code, so neither is forgotten when a text changes.
String tr(String english, String bangla) => isBangla ? bangla : english;

String get appName => tr('Money Tracker', 'খরচের খাতা');

const _banglaDigits = '০১২৩৪৫৬৭৮৯';

/// Writes the digits in [text] the way the chosen language does.
String localDigits(Object text) => isBangla
    ? '$text'.replaceAllMapped(
        RegExp('[0-9]'),
        (m) => _banglaDigits[int.parse(m[0]!)],
      )
    : '$text';

const _months = [
  ('January', 'জানুয়ারি'),
  ('February', 'ফেব্রুয়ারি'),
  ('March', 'মার্চ'),
  ('April', 'এপ্রিল'),
  ('May', 'মে'),
  ('June', 'জুন'),
  ('July', 'জুলাই'),
  ('August', 'আগস্ট'),
  ('September', 'সেপ্টেম্বর'),
  ('October', 'অক্টোবর'),
  ('November', 'নভেম্বর'),
  ('December', 'ডিসেম্বর'),
];
const _shortMonths = [
  'জানু',
  'ফেব',
  'মার্চ',
  'এপ্রি',
  'মে',
  'জুন',
  'জুলা',
  'আগ',
  'সেপ',
  'অক্টো',
  'নভে',
  'ডিসে',
];
const _weekdays = [
  ('Monday', 'সোমবার'),
  ('Tuesday', 'মঙ্গলবার'),
  ('Wednesday', 'বুধবার'),
  ('Thursday', 'বৃহস্পতিবার'),
  ('Friday', 'শুক্রবার'),
  ('Saturday', 'শনিবার'),
  ('Sunday', 'রবিবার'),
];

String monthName(int month) => tr(_months[month - 1].$1, _months[month - 1].$2);

String shortMonthName(int month) =>
    tr(_months[month - 1].$1.substring(0, 3), _shortMonths[month - 1]);

/// Such as `25 December 2026`.
String fullDate(DateTime d) =>
    localDigits('${d.day} ${monthName(d.month)} ${d.year}');

/// Such as `Friday, 25 December`.
String weekdayDate(DateTime d) {
  final weekday = _weekdays[d.weekday - 1];
  return localDigits(
    '${tr(weekday.$1, weekday.$2)}, ${d.day} ${monthName(d.month)}',
  );
}

/// The built-in categories in Bangla, by their id on every phone.
const _banglaCategories = {
  'default-1': ('Food', 'খাবার'),
  'default-2': ('Groceries', 'বাজার'),
  'default-3': ('Transport', 'যাতায়াত'),
  'default-4': ('Rent', 'বাসা ভাড়া'),
  'default-5': ('Bills', 'বিল'),
  'default-6': ('Mobile and internet', 'মোবাইল ও ইন্টারনেট'),
  'default-7': ('Health', 'স্বাস্থ্য'),
  'default-8': ('Education', 'পড়াশোনা'),
  'default-9': ('Shopping', 'কেনাকাটা'),
  'default-10': ('Family', 'পরিবার'),
  'default-11': ('Fun', 'বিনোদন'),
  'default-12': ('Other', 'অন্যান্য'),
  'default-13': ('Salary', 'বেতন'),
  'default-14': ('Business', 'ব্যবসা'),
  'default-15': ('Gift', 'উপহার'),
  'default-16': ('Other income', 'অন্যান্য আয়'),
};

extension CategoryLabel on Category {
  /// The name to show. A built-in name is translated, unless the user has
  /// changed it. Names the user typed stay as they are.
  String get label {
    final builtIn = isBangla ? _banglaCategories[uid] : null;
    return builtIn != null && builtIn.$1 == name ? builtIn.$2 : name;
  }
}
