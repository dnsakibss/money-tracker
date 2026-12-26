import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../logic/summary.dart';

/// A share of the ribbon, from [start] to [end], both 0..1.
typedef Slice = ({double start, double end});

/// How the month's spending is divided over the ribbon, largest first.
/// The list goes with [MonthSummary.byCategory].
List<Slice> spendingSlices(MonthSummary summary) {
  var sum = 0;
  return [
    for (final c in summary.byCategory)
      (start: sum / summary.spent, end: (sum += c.amount) / summary.spent),
  ];
}

const _onWhite = [
  Color(0xFFC97A00),
  Color(0xFFE8431F),
  Color(0xFFD9479A),
  Color(0xFF7C5CE6),
  Color(0xFF1C82D6),
  Color(0xFF0F8A5B),
];
const _onBlack = [
  Color(0xFFFFB224),
  Color(0xFFFF6A45),
  Color(0xFFF47CC0),
  Color(0xFFAB92FF),
  Color(0xFF55B4F7),
  Color(0xFF35C48A),
];

/// The colour at [at], 0..1 across the ribbon. The only colours in the app
/// besides warnings, so colour always means "this is where money went".
Color spectrum(BuildContext context, double at) =>
    _spectrum(Theme.of(context).brightness, at);

Color _spectrum(Brightness brightness, double at) {
  final colors = brightness == Brightness.dark ? _onBlack : _onWhite;
  final x = at.clamp(0.0, 1.0) * (colors.length - 1);
  final i = math.min(x.floor(), colors.length - 2);
  return Color.lerp(colors[i], colors[i + 1], x - i)!;
}

/// The month's money as a ribbon that runs across the screen.
///
/// Its width is the income. Each coloured band is a category, as wide as what
/// was spent on it, and the grey threads are what is left.
class Ribbon extends StatelessWidget {
  const Ribbon({
    required this.slices,
    this.spentShare = 1,
    this.progress = 1,
    super.key,
  });

  final List<Slice> slices;

  /// The part of the income that is spent, 0..1.
  final double spentShare;

  /// How far it has unrolled, 0..1.
  final double progress;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size.infinite,
      painter: _RibbonPainter(
        slices: slices,
        spentShare: spentShare,
        progress: progress,
        brightness: Theme.of(context).brightness,
        thread: Theme.of(context).colorScheme.outline,
      ),
    ),
  );
}

class _RibbonPainter extends CustomPainter {
  _RibbonPainter({
    required this.slices,
    required this.spentShare,
    required this.progress,
    required this.brightness,
    required this.thread,
  });

  static const _threads = 72;
  static const _steps = 48;

  final List<Slice> slices;
  final double spentShare;
  final double progress;
  final Brightness brightness;
  final Color thread;

  /// Height of the ribbon at [x], as a part of its widest place.
  static double _open(double x) =>
      0.24 + 0.76 * (0.5 + 0.5 * math.cos(2 * math.pi * (x * 0.95 - 0.12)));

  static double _middle(double x) =>
      0.5 + 0.16 * math.sin(2 * math.pi * (x * 0.8 + 0.08));

  /// Where the thread at [across] (0..1) is at [x] (0..1).
  static Offset _at(double x, double across, Size size) => Offset(
    x * size.width,
    size.height * (_middle(x) + (across - 0.5) * 0.66 * _open(x)),
  );

  static Path _band(double from, double to, Size size) {
    final path = Path();
    for (var i = 0; i <= _steps; i++) {
      final p = _at(i / _steps, from, size);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    for (var i = _steps; i >= 0; i--) {
      final p = _at(i / _steps, to, size);
      path.lineTo(p.dx, p.dy);
    }
    return path..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..clipRect(Rect.fromLTWH(0, 0, size.width * progress, size.height));

    final bounds = Offset.zero & size;
    final dark = brightness == Brightness.dark;
    final fold = dark ? Colors.black : const Color(0xFF3A3A3A);
    for (final slice in slices) {
      final from = slice.start * spentShare;
      // A hairline between categories, unless the band is too thin for one.
      final to = slice.end * spentShare;
      final gap = math.min(0.008, (to - from) / 4);
      final count = math.max(1, ((to - from) * _threads).round());
      for (var i = 0; i < count; i++) {
        final a = from + (to - gap - from) * i / count;
        final b = from + (to - gap - from) * (i + 1) / count;
        final color = _spectrum(
          brightness,
          slice.start + (slice.end - slice.start) * (i + 0.5) / count,
        );
        // Lit where the ribbon is open, in shadow where it folds.
        final paint = Paint()
          ..shader = LinearGradient(
            colors: [
              for (var s = 0; s <= 12; s++)
                () {
                  final open = _open(s / 12);
                  final silk = math.sin(i * 1.9 + s * 0.7) * 0.05;
                  return open > 0.65
                      ? Color.lerp(
                          color,
                          Colors.white,
                          ((open - 0.65) * (dark ? 0.7 : 0.45) + silk).clamp(
                            0,
                            1,
                          ),
                        )!
                      : Color.lerp(
                          color,
                          fold,
                          ((0.65 - open) * (dark ? 1.5 : 0.7) + silk).clamp(
                            0,
                            1,
                          ),
                        )!;
                }(),
            ],
            stops: [for (var s = 0; s <= 12; s++) s / 12],
          ).createShader(bounds);
        canvas.drawPath(_band(a, math.min(b + 0.008, to - gap), size), paint);
      }
    }

    // What is left: threads that nothing has coloured yet.
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = thread;
    final free = ((1 - spentShare) * 26).round();
    for (var i = 0; i < free; i++) {
      final across = spentShare + (1 - spentShare) * (i + 0.5) / free;
      final path = Path();
      for (var s = 0; s <= _steps; s++) {
        final p = _at(s / _steps, across, size);
        s == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path, line);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RibbonPainter old) =>
      old.progress != progress ||
      old.spentShare != spentShare ||
      old.brightness != brightness ||
      old.slices.toString() != slices.toString();
}

/// The part of the income that is spent, 0..1.
double spentShare(MonthSummary summary) => summary.spent == 0
    ? 0
    : summary.income <= summary.spent
    ? 1
    : summary.spent / summary.income;

/// A quiet grid of dots behind the content.
class DotGrid extends StatelessWidget {
  const DotGrid({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _DotPainter(Theme.of(context).colorScheme.outlineVariant),
    child: child,
  );
}

class _DotPainter extends CustomPainter {
  _DotPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const step = 24.0;
    final paint = Paint()..color = color.withValues(alpha: 0.4);
    for (var x = step / 2; x < size.width; x += step) {
      for (var y = step / 2; y < size.height; y += step) {
        canvas.drawCircle(Offset(x, y), 0.8, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DotPainter old) => old.color != color;
}
