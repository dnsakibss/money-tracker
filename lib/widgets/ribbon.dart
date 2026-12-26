import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show PointMode, VertexMode, Vertices;

import 'package:flutter/foundation.dart' show listEquals;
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

/// The colours of [slice], for a gradient.
List<Color> sliceColors(BuildContext context, Slice slice) => [
  for (var i = 0; i <= 5; i++)
    spectrum(context, slice.start + (slice.end - slice.start) * i / 5),
];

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
class Ribbon extends StatefulWidget {
  const Ribbon({
    required this.slices,
    this.spentShare = 1,
    this.unroll,
    super.key,
  });

  final List<Slice> slices;

  /// The part of the income that is spent, 0..1.
  final double spentShare;

  /// How far it has unrolled, 0..1. Without it, it unrolls when it appears.
  final Animation<double>? unroll;

  @override
  State<Ribbon> createState() => _RibbonState();
}

class _RibbonState extends State<Ribbon> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );
  late final _curve = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeInOutCubic,
  );
  _RibbonShape? _shape;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    MediaQuery.disableAnimationsOf(context)
        ? _controller.value = 1
        : _controller.forward();
  }

  @override
  void dispose() {
    _shape?.dispose();
    _curve.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return RepaintBoundary(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest;
          final old = _shape;
          if (old == null ||
              old.size != size ||
              old.brightness != theme.brightness ||
              old.spentShare != widget.spentShare ||
              !listEquals(old.slices, widget.slices)) {
            old?.dispose();
            _shape = _RibbonShape(
              size: size,
              slices: widget.slices,
              spentShare: widget.spentShare,
              brightness: theme.brightness,
            );
          }
          return CustomPaint(
            size: size,
            painter: _RibbonPainter(
              _shape!,
              theme.colorScheme.outline,
              widget.unroll ?? _curve,
            ),
          );
        },
      ),
    );
  }
}

/// The ribbon worked out once for a size, so that a frame only has to draw it.
class _RibbonShape {
  _RibbonShape({
    required this.size,
    required this.slices,
    required this.spentShare,
    required this.brightness,
  }) {
    _buildBands();
    final free = ((1 - spentShare) * 26).round();
    for (var i = 0; i < free; i++) {
      _addLine(threads, spentShare + (1 - spentShare) * (i + 0.5) / free);
    }
  }

  static const _threads = 72;
  static const _steps = 48;

  final Size size;
  final List<Slice> slices;
  final double spentShare;
  final Brightness brightness;

  /// All the coloured bands as one mesh of triangles.
  Vertices? bands;

  /// Thin lines over the edges of the bands, because a mesh has rough edges.
  final edges = <(Path, Color)>[];
  final threads = Path();

  void dispose() => bands?.dispose();

  /// Height of the ribbon at [x], as a part of its widest place.
  static double _open(double x) =>
      0.24 + 0.76 * (0.5 + 0.5 * math.cos(2 * math.pi * (x * 0.95 - 0.12)));

  static double _middle(double x) =>
      0.5 + 0.16 * math.sin(2 * math.pi * (x * 0.8 + 0.08));

  /// Where the thread at [across] (0..1) is at [x] (0..1).
  Offset _at(double x, double across) => Offset(
    x * size.width,
    size.height * (_middle(x) + (across - 0.5) * 0.66 * _open(x)),
  );

  void _addLine(Path path, double across) {
    for (var s = 0; s <= _steps; s++) {
      final p = _at(s / _steps, across);
      s == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
  }

  /// [color] as it looks at [x]: lit where the ribbon is open, and in shadow
  /// where it folds.
  Color _shade(Color color, double x, int thread) {
    final dark = brightness == Brightness.dark;
    final open = _open(x);
    final silk = math.sin(thread * 1.9 + x * 8.4) * 0.05;
    return open > 0.65
        ? Color.lerp(
            color,
            Colors.white,
            ((open - 0.65) * (dark ? 0.7 : 0.45) + silk).clamp(0, 1),
          )!
        : Color.lerp(
            color,
            dark ? Colors.black : const Color(0xFF3A3A3A),
            ((0.65 - open) * (dark ? 1.5 : 0.7) + silk).clamp(0, 1),
          )!;
  }

  void _buildBands() {
    final points = <Offset>[];
    final colors = <Color>[];
    final corners = <int>[];
    for (final slice in slices) {
      final from = slice.start * spentShare;
      final end = slice.end * spentShare;
      // A gap between categories, unless the band is too thin for one.
      final to = end - math.min(0.008, (end - from) / 4);
      Color at(double part) =>
          _spectrum(brightness, slice.start + (slice.end - slice.start) * part);
      final count = math.max(1, ((to - from) * _threads).round());
      for (var i = 0; i < count; i++) {
        final color = at((i + 0.5) / count);
        for (var s = 0; s <= _steps; s++) {
          final x = s / _steps;
          final shaded = _shade(color, x, i);
          points
            ..add(_at(x, from + (to - from) * i / count))
            ..add(_at(x, from + (to - from) * (i + 1) / count));
          colors
            ..add(shaded)
            ..add(shaded);
          if (s == _steps) continue;
          final n = points.length - 2;
          corners.addAll([n, n + 1, n + 2, n + 1, n + 2, n + 3]);
        }
      }
      for (final (across, part) in [(from, 0.0), (to, 1.0)]) {
        final path = Path();
        _addLine(path, across);
        edges.add((path, at(part)));
      }
    }
    if (points.isEmpty) return;
    bands = Vertices(
      VertexMode.triangles,
      points,
      colors: colors,
      indices: corners,
    );
  }
}

class _RibbonPainter extends CustomPainter {
  _RibbonPainter(this.shape, this.thread, this.unroll) : super(repaint: unroll);

  final _RibbonShape shape;
  final Color thread;
  final Animation<double> unroll;

  @override
  void paint(Canvas canvas, Size size) {
    if (unroll.value <= 0) return;
    canvas.clipRect(
      Rect.fromLTWH(0, 0, size.width * unroll.value, size.height),
    );
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    if (shape.bands case final bands?) {
      canvas.drawVertices(bands, BlendMode.dst, Paint());
      for (final (path, color) in shape.edges) {
        canvas.drawPath(path, line..color = color);
      }
    }
    canvas.drawPath(shape.threads, line..color = thread);
  }

  @override
  bool shouldRepaint(_RibbonPainter old) =>
      old.shape != shape || old.thread != thread || old.unroll != unroll;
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
  Widget build(BuildContext context) => Stack(
    fit: StackFit.passthrough,
    children: [
      Positioned.fill(
        child: RepaintBoundary(
          child: CustomPaint(
            painter: _DotPainter(Theme.of(context).colorScheme.outlineVariant),
          ),
        ),
      ),
      child,
    ],
  );
}

class _DotPainter extends CustomPainter {
  _DotPainter(this.color);

  static const _step = 24.0;

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final columns = (size.width / _step + 0.5).floor();
    final rows = (size.height / _step + 0.5).floor();
    final points = Float32List(columns * rows * 2);
    var i = 0;
    for (var x = 0; x < columns; x++) {
      for (var y = 0; y < rows; y++) {
        points[i++] = (x + 0.5) * _step;
        points[i++] = (y + 0.5) * _step;
      }
    }
    // One call for all of them. A call for each was most of a frame.
    canvas.drawRawPoints(
      PointMode.points,
      points,
      Paint()
        ..color = color.withValues(alpha: 0.4)
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_DotPainter old) => old.color != color;
}
