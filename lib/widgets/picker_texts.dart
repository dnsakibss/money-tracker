import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:material_ui/material_ui.dart';

import '../logic/language.dart';

/// The texts inside Flutter's own date and time pickers, in Bangla.
///
/// Flutter has these for every language, but only all together, which would
/// make the web app slower to open.
class PickerTexts extends DefaultMaterialLocalizations {
  const PickerTexts();

  static LocalizationsDelegate<MaterialLocalizations> delegate(
    Language language,
  ) => _Delegate(language);

  static const _narrowDays = ['র', 'সো', 'ম', 'বু', 'বৃ', 'শু', 'শ'];

  @override
  List<String> get narrowWeekdays => _narrowDays;

  @override
  String formatDecimal(int number) => localDigits(number);

  @override
  String formatYear(DateTime date) => localDigits(date.year);

  @override
  String formatMonthYear(DateTime date) =>
      '${monthName(date.month)} ${localDigits(date.year)}';

  @override
  String formatMediumDate(DateTime date) => weekdayDate(date);

  @override
  String formatFullDate(DateTime date) =>
      '${weekdayDate(date)}, ${localDigits(date.year)}';

  @override
  String formatShortDate(DateTime date) => fullDate(date);

  @override
  String formatHour(
    TimeOfDay timeOfDay, {
    bool alwaysUse24HourFormat = false,
  }) => localDigits(
    super.formatHour(timeOfDay, alwaysUse24HourFormat: alwaysUse24HourFormat),
  );

  @override
  String formatMinute(TimeOfDay timeOfDay) =>
      localDigits(super.formatMinute(timeOfDay));

  @override
  String formatTimeOfDay(
    TimeOfDay timeOfDay, {
    bool alwaysUse24HourFormat = false,
  }) {
    final time =
        '${formatHour(timeOfDay, alwaysUse24HourFormat: alwaysUse24HourFormat)}'
        ':${formatMinute(timeOfDay)}';
    return alwaysUse24HourFormat ? time : '${_partOfDay(timeOfDay.hour)} $time';
  }

  static String _partOfDay(int hour) => switch (hour) {
    >= 4 && < 6 => 'ভোর',
    >= 6 && < 12 => 'সকাল',
    >= 12 && < 15 => 'দুপুর',
    >= 15 && < 18 => 'বিকাল',
    >= 18 && < 20 => 'সন্ধ্যা',
    _ => 'রাত',
  };

  @override
  String get okButtonLabel => 'ঠিক আছে';
  @override
  String get cancelButtonLabel => 'বাতিল';
  @override
  String get datePickerHelpText => 'তারিখ বেছে নিন';
  @override
  String get timePickerDialHelpText => 'সময় বেছে নিন';
  @override
  String get timePickerInputHelpText => 'সময় লিখুন';
  @override
  String get timePickerHourLabel => 'ঘণ্টা';
  @override
  String get timePickerMinuteLabel => 'মিনিট';
  @override
  String get dateInputLabel => 'তারিখ লিখুন';
  @override
  String get invalidDateFormatLabel => 'তারিখটি ঠিক নয়।';
  @override
  String get dateOutOfRangeLabel => 'এই তারিখ বেছে নেওয়া যাবে না।';
  @override
  String get backButtonTooltip => 'পেছনে';
  @override
  String get previousMonthTooltip => 'আগের মাস';
  @override
  String get nextMonthTooltip => 'পরের মাস';
  @override
  String get copyButtonLabel => 'কপি';
  @override
  String get cutButtonLabel => 'কাট';
  @override
  String get pasteButtonLabel => 'পেস্ট';
  @override
  String get selectAllButtonLabel => 'সব বাছাই';
}

class _Delegate extends LocalizationsDelegate<MaterialLocalizations> {
  const _Delegate(this.language);

  final Language language;

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      language == Language.bangla
      ? SynchronousFuture(const PickerTexts())
      : DefaultMaterialLocalizations.load(locale);

  @override
  bool shouldReload(_Delegate old) => old.language != language;
}
