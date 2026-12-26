import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../logic/language.dart';
import '../logic/money.dart';
import '../logic/month.dart';
import '../logic/summary.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import 'entries_tab.dart' show deleteWithUndo;

/// Opens the form for a new entry, or for [item] when it is given.
Future<void> showEntrySheet(BuildContext context, {EntryItem? item}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => EntrySheet(item: item),
    );

class EntrySheet extends ConsumerStatefulWidget {
  const EntrySheet({this.item, super.key});

  final EntryItem? item;

  @override
  ConsumerState<EntrySheet> createState() => _EntrySheetState();
}

class _EntrySheetState extends ConsumerState<EntrySheet> {
  late final _amount = TextEditingController(
    text: widget.item == null ? '' : moneyInputText(widget.item!.amount),
  );
  late final _note = TextEditingController(text: widget.item?.entry.note);
  late EntryKind _kind = widget.item?.category.kind ?? EntryKind.expense;
  late int? _categoryId = widget.item?.category.id;
  late DateTime _day = widget.item?.day ?? _defaultDay();
  String? _amountError;
  bool _categoryMissing = false;
  bool _saving = false;

  /// Today, or the first of the month on screen when that is another month.
  DateTime _defaultDay() {
    final today = ref.read(todayProvider);
    final month = ref.read(selectedMonthProvider);
    return month.contains(today) ? today : month.first;
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDay() async {
    final today = ref.read(todayProvider);
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(2000),
      lastDate: DateTime(today.year + 5, 12, 31),
    );
    if (picked != null && mounted) setState(() => _day = dateOnly(picked));
  }

  Future<void> _save() async {
    if (_saving) return;
    final amount = parseMoney(_amount.text);
    final categoryId = _categoryId;
    if (amount == null || categoryId == null) {
      setState(() {
        _amountError = amount == null
            ? tr('Enter an amount above 0', '০-এর বেশি টাকা লিখুন')
            : null;
        _categoryMissing = categoryId == null;
      });
      return;
    }
    _saving = true;
    final db = ref.read(databaseProvider);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final note = _note.text.trim();
    try {
      final old = widget.item?.entry;
      if (old == null) {
        await db.addEntry(
          amount: amount,
          categoryId: categoryId,
          day: _day,
          note: note,
        );
      } else {
        await db.updateEntry(
          old.copyWith(
            amount: amount,
            categoryId: categoryId,
            day: _day,
            note: note,
          ),
        );
      }
      final warning = await _budgetWarning(db, categoryId);
      navigator.pop();
      messenger
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(content: Text(warning ?? tr('Saved', 'সেভ হয়েছে'))),
        );
    } catch (_) {
      _saving = false;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            tr('Could not save. Try again.', 'সেভ হয়নি। আবার চেষ্টা করুন।'),
          ),
        ),
      );
    }
  }

  /// Words for a budget that this entry's month is close to or over.
  Future<String?> _budgetWarning(AppDatabase db, int categoryId) async {
    final name = ref
        .read(categoriesProvider)
        .value
        ?.firstWhere((c) => c.id == categoryId)
        .label;
    final use = await db.budgetUse(categoryId, Month.of(_day));
    if (use == null) return null;
    final gap = formatMoney((use.limit - use.spent).abs(), whole: true);
    return switch (budgetState(use.spent, use.limit)) {
      BudgetState.fine => null,
      BudgetState.close => tr(
        'Saved. Only $gap left in your $name budget.',
        'সেভ হয়েছে। $name বাজেটে আর মাত্র $gap বাকি।',
      ),
      BudgetState.over => tr(
        'Saved. $name is $gap over budget.',
        'সেভ হয়েছে। $name বাজেটের চেয়ে $gap বেশি হয়েছে।',
      ),
    };
  }

  Future<void> _delete() async {
    final messenger = ScaffoldMessenger.of(context);
    final db = ref.read(databaseProvider);
    Navigator.pop(context);
    await deleteWithUndo(messenger, db, widget.item!.entry);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final today = ref.watch(todayProvider);
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    final categories = [
      for (final c in ref.watch(categoriesProvider).value ?? <Category>[])
        if (c.kind == _kind && (!c.archived || c.id == _categoryId)) c,
    ];
    final otherDay = _day != today && _day != yesterday;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: SegmentedButton<EntryKind>(
                  segments: [
                    ButtonSegment(
                      value: EntryKind.expense,
                      label: Text(tr('Spent', 'খরচ')),
                    ),
                    ButtonSegment(
                      value: EntryKind.income,
                      label: Text(tr('Income', 'আয়')),
                    ),
                  ],
                  selected: {_kind},
                  onSelectionChanged: (s) => setState(() {
                    _kind = s.first;
                    _categoryId = null;
                  }),
                ),
              ),
              if (widget.item != null)
                IconButton(
                  tooltip: tr('Delete', 'মুছুন'),
                  icon: const Icon(Icons.delete_outline),
                  onPressed: _delete,
                ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            key: const Key('amount'),
            controller: _amount,
            autofocus: widget.item == null,
            keyboardType: moneyKeyboard,
            inputFormatters: [moneyInputFormatter],
            style: theme.textTheme.headlineMedium?.figures,
            decoration: InputDecoration(
              labelText: tr('Amount', 'টাকার পরিমাণ'),
              prefixText: '৳ ',
              errorText: _amountError,
            ),
            onChanged: (_) {
              if (_amountError != null) setState(() => _amountError = null);
            },
          ),
          const SizedBox(height: 16),
          Text(tr('Category', 'খাত'), style: theme.textTheme.titleSmall),
          if (_categoryMissing)
            Text(
              tr('Pick a category', 'একটি খাত বেছে নিন'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final c in categories)
                ChoiceChip(
                  avatar: Icon(iconFor(c.icon), size: 18),
                  showCheckmark: false,
                  label: Text(c.label),
                  selected: c.id == _categoryId,
                  onSelected: (_) => setState(() {
                    _categoryId = c.id;
                    _categoryMissing = false;
                  }),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text(tr('Date', 'তারিখ'), style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: Text(tr('Today', 'আজ')),
                selected: _day == today,
                onSelected: (_) => setState(() => _day = today),
              ),
              ChoiceChip(
                label: Text(tr('Yesterday', 'গতকাল')),
                selected: _day == yesterday,
                onSelected: (_) => setState(() => _day = yesterday),
              ),
              ChoiceChip(
                avatar: otherDay
                    ? null
                    : const Icon(Icons.calendar_today, size: 16),
                label: Text(
                  otherDay ? fullDate(_day) : tr('Other day', 'অন্য দিন'),
                ),
                selected: otherDay,
                onSelected: (_) => _pickDay(),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            key: const Key('note'),
            controller: _note,
            maxLength: 100,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: tr('Note (optional)', 'নোট (ঐচ্ছিক)'),
              counterText: '',
            ),
            onSubmitted: (_) => _save(),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton(
              onPressed: _save,
              child: Text(tr('Save', 'সেভ করুন')),
            ),
          ),
        ],
      ),
    );
  }
}
