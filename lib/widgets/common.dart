import 'dart:typed_data';
import 'dart:ui' show PointMode;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/language.dart';
import '../logic/money.dart';
import '../logic/summary.dart';
import 'motion.dart';
import 'ribbon.dart';

/// Icons a category can use. The key is what the database stores.
const categoryIcons = <String, IconData>{
  'food': Icons.restaurant,
  'groceries': Icons.local_grocery_store,
  'transport': Icons.directions_bus,
  'home': Icons.home,
  'bills': Icons.receipt_long,
  'phone': Icons.smartphone,
  'health': Icons.medical_services,
  'education': Icons.school,
  'shopping': Icons.shopping_bag,
  'family': Icons.people,
  'fun': Icons.sports_esports,
  'travel': Icons.flight,
  'coffee': Icons.local_cafe,
  'fitness': Icons.fitness_center,
  'pets': Icons.pets,
  'clothes': Icons.checkroom,
  'charity': Icons.volunteer_activism,
  'loan': Icons.account_balance,
  'salary': Icons.payments,
  'business': Icons.storefront,
  'gift': Icons.card_giftcard,
  'other': Icons.more_horiz,
};

IconData iconFor(String key) => categoryIcons[key] ?? Icons.more_horiz;

/// The name of the app with its mark, for the top bar.
class Brand extends StatelessWidget {
  const Brand({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: theme.colorScheme.primary,
            borderRadius: BorderRadius.circular(9),
          ),
          child: ExcludeSemantics(
            child: Text(
              '৳',
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.onPrimary,
                height: 1.1,
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Semantics(
            header: true,
            child: Text(
              appName,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ],
    );
  }
}

/// Who made the app, shown at the end of a screen.
class MadeBy extends StatelessWidget {
  const MadeBy({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 32),
      child: Text(
        tr('Made by Nazmus Sakib Sami', 'তৈরি করেছেন Nazmus Sakib Sami'),
        textAlign: TextAlign.center,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class CategoryAvatar extends StatelessWidget {
  const CategoryAvatar(this.icon, {super.key});

  final String icon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: colors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(iconFor(icon), size: 20, color: colors.onSurface),
    );
  }
}

extension Figures on TextStyle {
  /// For amounts: every digit is equally wide, so columns line up.
  /// Bangla digits come from another font, so there only the comma would change.
  TextStyle get figures =>
      isBangla ? this : copyWith(fontFamily: 'Geist Mono', letterSpacing: -0.5);
}

/// Colour, icon and words for a budget, so the state never rests on colour.
({Color color, IconData icon, String label}) budgetLook(
  BuildContext context,
  int spent,
  int limit,
) {
  final colors = Theme.of(context).colorScheme;
  final dark = colors.brightness == Brightness.dark;
  final left = formatMoney((limit - spent).abs(), whole: true);
  return switch (budgetState(spent, limit)) {
    BudgetState.fine => (
      color: colors.primary,
      icon: Icons.check_circle_outline,
      label: tr('$left left', '$left বাকি'),
    ),
    BudgetState.close => (
      color: dark ? const Color(0xFFFFB95C) : const Color(0xFF9A5B00),
      icon: Icons.warning_amber,
      label: tr('Only $left left', 'মাত্র $left বাকি'),
    ),
    BudgetState.over => (
      color: colors.error,
      icon: Icons.error_outline,
      label: tr('$left over', '$left বেশি'),
    ),
  };
}

/// A row of ticks, coloured up to [value], which is clamped to 0..1.
///
/// The ticks are plain ink, one [color], or a [slice] of the ribbon.
class AmountBar extends StatelessWidget {
  const AmountBar({required this.value, this.color, this.slice, super.key});

  final double value;
  final Color? color;
  final Slice? slice;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final plain = color ?? colors.primary;
    return Grow(
      value: value.clamp(0, 1).toDouble(),
      builder: (context, shown) => SizedBox(
        height: 12,
        width: double.infinity,
        child: CustomPaint(
          painter: _TickPainter(
            value: shown,
            colors: slice == null
                ? [plain, plain]
                : sliceColors(context, slice!),
            rest: colors.surfaceContainerHighest,
          ),
        ),
      ),
    );
  }
}

class _TickPainter extends CustomPainter {
  _TickPainter({required this.value, required this.colors, required this.rest});

  final double value;
  final List<Color> colors;
  final Color rest;

  @override
  void paint(Canvas canvas, Size size) {
    const tick = 3.0;
    const step = 5.0;
    final count = ((size.width + step - tick) / step).floor();
    if (count < 1) return;
    // Something was spent, so at least one tick shows it.
    final filled = value <= 0 ? 0 : (value * count).round().clamp(1, count);

    // Two calls, one for the coloured ticks and one for the rest.
    void ticks(int from, int to, double height, Paint paint) {
      if (from == to) return;
      final points = Float32List((to - from) * 4);
      for (var i = from; i < to; i++) {
        points.setAll((i - from) * 4, [
          i * step + tick / 2,
          (size.height - height) / 2,
          i * step + tick / 2,
          (size.height + height) / 2,
        ]);
      }
      canvas.drawRawPoints(PointMode.lines, points, paint..strokeWidth = tick);
    }

    ticks(filled, count, size.height / 2, Paint()..color = rest);
    ticks(
      0,
      filled,
      size.height,
      Paint()
        ..shader = LinearGradient(colors: colors)
            .createShader(Rect.fromLTWH(0, 0, filled * step + 1, size.height)),
    );
  }

  @override
  bool shouldRepaint(_TickPainter old) =>
      old.value != value || old.rest != rest || !listEquals(old.colors, colors);
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 24, 4, 10),
    child: Semantics(
      header: true,
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    ),
  );
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    required this.icon,
    required this.title,
    required this.body,
    super.key,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: theme.colorScheme.outlineVariant),
              color: theme.colorScheme.surface,
            ),
            child: Icon(icon, size: 32),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: theme.textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            body,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

/// Lets through only what [parseMoney] can read.
final moneyInputFormatter = FilteringTextInputFormatter.allow(
  RegExp(r'[0-9০-৯.,]'),
);

const moneyKeyboard = TextInputType.numberWithOptions(decimal: true);

/// The result of [askAmount]. A null [amount] means "remove it".
typedef AmountAnswer = ({int? amount});

/// Asks for one amount. Returns null when the user cancels.
Future<AmountAnswer?> askAmount(
  BuildContext context, {
  required String title,
  required String help,
  int? current,
}) => showDialog<AmountAnswer>(
  context: context,
  builder: (_) => _AmountDialog(title: title, help: help, current: current),
);

class _AmountDialog extends StatefulWidget {
  const _AmountDialog({required this.title, required this.help, this.current});

  final String title;
  final String help;
  final int? current;

  @override
  State<_AmountDialog> createState() => _AmountDialogState();
}

class _AmountDialogState extends State<_AmountDialog> {
  late final _controller = TextEditingController(
    text: widget.current == null ? '' : moneyInputText(widget.current!),
  );
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final amount = parseMoney(_controller.text);
    if (amount == null) {
      setState(
        () => _error = tr('Enter an amount above 0', '০-এর বেশি টাকা লিখুন'),
      );
      return;
    }
    Navigator.pop<AmountAnswer>(context, (amount: amount));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.help),
        const SizedBox(height: 16),
        TextField(
          controller: _controller,
          autofocus: true,
          keyboardType: moneyKeyboard,
          inputFormatters: [moneyInputFormatter],
          decoration: InputDecoration(prefixText: '৳ ', errorText: _error),
          onSubmitted: (_) => _save(),
        ),
      ],
    ),
    actions: [
      if (widget.current != null)
        TextButton(
          onPressed: () => Navigator.pop<AmountAnswer>(context, (amount: null)),
          child: Text(tr('Remove', 'সরান')),
        ),
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(tr('Cancel', 'বাতিল')),
      ),
      FilledButton(onPressed: _save, child: Text(tr('Save', 'সেভ করুন'))),
    ],
  );
}
