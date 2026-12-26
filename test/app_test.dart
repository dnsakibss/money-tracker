import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:money_tracker/logic/language.dart';

import 'helpers.dart';

Future<void> settleDatabase(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  await tester.pumpAndSettle();
}

/// Taps Save and waits for the database write, then for the animations.
Future<void> save(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Save'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Save'));
  await settleDatabase(tester);
}

Future<void> add(
  WidgetTester tester,
  String amount,
  String category, {
  bool income = false,
}) async {
  await tester.tap(find.text('Add'));
  await tester.pumpAndSettle();
  if (income) {
    await tester.tap(find.text('Income').last);
    await tester.pumpAndSettle();
  }
  await tester.enterText(find.byKey(const Key('amount')), amount);
  await tester.tap(find.widgetWithText(ChoiceChip, category));
  await tester.pumpAndSettle();
  await save(tester);
}

Future<void> openTab(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label)),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('income and spending show what is left', (tester) async {
    final db = await startApp(tester);
    expect(find.text('Nothing added for December'), findsOneWidget);
    await add(tester, '50000', 'Salary', income: true);
    await add(tester, '1250.50', 'Food');
    expect(find.text('৳48,749.50'), findsOneWidget);
    expect(find.text('Food'), findsOneWidget);
    await stopApp(tester, db);
  });

  testWidgets('the form asks for what is missing', (tester) async {
    final db = await startApp(tester);
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    await save(tester);
    expect(find.text('Enter an amount above 0'), findsOneWidget);
    expect(find.text('Pick a category'), findsOneWidget);
    await stopApp(tester, db);
  });

  testWidgets('a budget warns when an entry gets close to it', (tester) async {
    final db = await startApp(tester);
    await openTab(tester, 'Budgets');
    await tester.tap(find.text('Set limit').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '1000');
    await save(tester);
    expect(find.textContaining('budget ৳1,000'), findsOneWidget);

    await add(tester, '850', 'Food');
    expect(
      find.text('Saved. Only ৳150 left in your Food budget.'),
      findsOneWidget,
    );
    await add(tester, '200', 'Food');
    expect(find.text('Saved. Food is ৳50 over budget.'), findsOneWidget);
    await stopApp(tester, db);
  });

  testWidgets('an entry can be edited, swiped away and restored', (
    tester,
  ) async {
    final db = await startApp(tester);
    await add(tester, '300', 'Transport');
    await openTab(tester, 'Entries');
    expect(find.text('Today'), findsOneWidget);

    await tester.tap(find.text('Transport'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('amount')), '450');
    await save(tester);
    expect(find.text('৳450'), findsOneWidget);

    await tester.drag(find.text('Transport'), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.text('৳450'), findsNothing);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('৳450'), findsOneWidget);
    await stopApp(tester, db);
  });

  testWidgets('a savings goal gives a daily amount', (tester) async {
    final db = await startApp(tester);
    await add(tester, '30000', 'Salary', income: true);
    await openTab(tester, 'Savings');
    await tester.tap(find.text('Set a goal'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '10000');
    await save(tester);
    // 20,000 over the 10 days from 22 to 31 December.
    expect(find.text('৳2,000 a day'), findsOneWidget);
    await stopApp(tester, db);
  });

  testWidgets('months are kept apart', (tester) async {
    final db = await startApp(tester);
    await add(tester, '300', 'Food');
    await tester.tap(find.byTooltip('Previous month'));
    await tester.pumpAndSettle();
    expect(find.text('Nothing added for November'), findsOneWidget);
    // Adding while looking at November puts the entry in November.
    await add(tester, '700', 'Rent');
    expect(find.text('Rent'), findsOneWidget);
    expect(find.text('৳700'), findsWidgets);
    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    expect(find.text('Rent'), findsNothing);
    await stopApp(tester, db);
  });

  testWidgets('the reminder turns on only with permission', (tester) async {
    final reminders = FakeReminders()..allowed = false;
    final db = await startApp(tester, reminders: reminders);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
    reminders.allowed = true;
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
    expect(reminders.scheduled, (21, 0));
    await stopApp(tester, db);
  });

  testWidgets('the theme button switches and remembers the choice', (
    tester,
  ) async {
    final db = await startApp(tester);
    Color background() =>
        Theme.of(tester.element(find.byType(NavigationBar)))
            .colorScheme
            .surface;
    expect(background(), const Color(0xFFFFFFFF));
    await tester.tap(find.byTooltip('Black theme'));
    await settleDatabase(tester);
    expect(background(), const Color(0xFF000000));
    await tester.tap(find.byTooltip('White theme'));
    await settleDatabase(tester);
    expect(background(), const Color(0xFFFFFFFF));
    await stopApp(tester, db);
  });

  testWidgets('the welcome message shows, and a tap skips it', (tester) async {
    final db = await startApp(tester, settle: false);
    await tester.pump(const Duration(milliseconds: 1000));
    expect(find.textContaining('welcome'), findsOneWidget);
    await tester.tapAt(const Offset(200, 400));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.textContaining('welcome'), findsNothing);
    await tester.pumpAndSettle();
    await stopApp(tester, db);
  });

  testWidgets('the manual opens once, and again from Settings', (tester) async {
    final db = await startApp(tester, newUser: true);
    expect(find.text('How Money Tracker works'), findsOneWidget);
    expect(find.text('Add'), findsNothing);
    while (find.text('Next').evaluate().isNotEmpty) {
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
    }
    expect(find.text('You are ready'), findsOneWidget);
    await tester.tap(find.text('Start'));
    await settleDatabase(tester);
    expect(find.text('Add'), findsOneWidget);
    expect(find.text('Made by Nazmus Sakib Sami'), findsOneWidget);
    expect(await db.getSetting('manual_seen'), isNotNull);

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('User manual'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Made by Nazmus Sakib Sami'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await stopApp(tester, db);
  });

  testWidgets('someone who has entries never sees the manual', (tester) async {
    final db = await startApp(
      tester,
      newUser: true,
      before: (db) => db.addEntry(amount: 100, categoryId: 1, day: testToday),
    );
    expect(find.text('Next'), findsNothing);
    expect(find.text('Add'), findsOneWidget);
    // Also not after everything is deleted.
    expect(await db.getSetting('manual_seen'), isNotNull);
    await stopApp(tester, db);
  });

  testWidgets('it asks for the language, and Settings changes it', (
    tester,
  ) async {
    final db = await startApp(tester, askLanguage: true);
    addTearDown(() => language = Language.english);
    expect(find.text('Which language do you want?'), findsOneWidget);
    await tester.tap(find.text('বাংলা'));
    await settleDatabase(tester);
    expect(find.text('খরচের খাতা'), findsOneWidget);
    expect(find.text('ডিসেম্বর ২০২৬'), findsOneWidget);

    await tester.tap(find.text('যোগ করুন'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('অন্য দিন'));
    await tester.pumpAndSettle();
    expect(find.text('তারিখ বেছে নিন'), findsOneWidget);
    expect(find.text('২২'), findsOneWidget);
    await tester.tap(find.text('বাতিল'));
    await tester.pumpAndSettle();
    // Both kinds of digits can be typed.
    await tester.enterText(find.byKey(const Key('amount')), '১২৫০');
    await tester.tap(find.widgetWithText(ChoiceChip, 'খাবার'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('সেভ করুন'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('সেভ করুন'));
    await settleDatabase(tester);
    expect(find.text('৳১,২৫০'), findsWidgets);

    await tester.tap(find.byTooltip('সেটিংস'));
    await tester.pumpAndSettle();
    // Saving a built-in category unchanged keeps it translatable.
    await tester.scrollUntilVisible(
      find.text('বাজার'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('বাজার'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('সেভ করুন'));
    await settleDatabase(tester);
    await tester.scrollUntilVisible(
      find.text('English'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('English'));
    await settleDatabase(tester);
    expect(find.text('Settings'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Groceries'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Money Tracker'), findsOneWidget);
    expect(find.text('৳1,250'), findsWidgets);
    await stopApp(tester, db);
  });

  testWidgets('tapping a category lists its entries', (tester) async {
    final db = await startApp(tester);
    await add(tester, '300', 'Food');
    await add(tester, '500', 'Food');
    await Scrollable.ensureVisible(
      tester.element(find.text('Food')),
      alignment: 0.5,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Food'));
    await tester.pumpAndSettle();
    expect(find.text('Food in December'), findsOneWidget);
    expect(find.text('2 purchases, about ৳400 each'), findsOneWidget);
    await tester.tap(find.text('৳500'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('amount')), findsOneWidget);
    expect(find.text('Save'), findsOneWidget);
    await stopApp(tester, db);
  });

  testWidgets('a backup brings entries back after they are lost', (
    tester,
  ) async {
    final files = FakeFiles();
    final db = await startApp(tester, files: files);
    await add(tester, '450', 'Food');
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('No backup yet'), findsOneWidget);
    await tester.tap(find.text('Back up'));
    await settleDatabase(tester);
    expect(find.text('Backup saved'), findsOneWidget);
    expect(find.textContaining('Last backup:'), findsOneWidget);

    files.toOpen = files.saved.values.single;
    await db.deleteEntry(1);
    await tester.tap(find.text('Restore a backup'));
    await settleDatabase(tester);
    expect(find.textContaining('has 1 entry'), findsOneWidget);
    await tester.tap(find.text('Restore'));
    await settleDatabase(tester);
    expect(find.text('Restored 1 entry'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('৳450'), findsWidgets);
    await stopApp(tester, db);
  });

  testWidgets('a wrong file is refused and changes nothing', (tester) async {
    final files = FakeFiles()..toOpen = Uint8List.fromList([1, 2, 3]);
    final db = await startApp(tester, files: files);
    await add(tester, '450', 'Food');
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Restore a backup'));
    await settleDatabase(tester);
    expect(find.textContaining('not a Money Tracker backup'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('৳450'), findsWidgets);
    await stopApp(tester, db);
  });
}
