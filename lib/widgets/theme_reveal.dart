import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../state/providers.dart';

/// Changes the theme in one step, under a picture of the old one that opens
/// from the button like an iris. Blending the two themes instead would mean
/// building every widget again in every frame.
class ThemeReveal extends ConsumerStatefulWidget {
  const ThemeReveal({required this.child, super.key});

  final Widget child;

  static ThemeRevealState? maybeOf(BuildContext context) =>
      context.findAncestorStateOfType<ThemeRevealState>();

  @override
  ConsumerState<ThemeReveal> createState() => ThemeRevealState();
}

class ThemeRevealState extends ConsumerState<ThemeReveal>
    with SingleTickerProviderStateMixin {
  final _screen = GlobalKey();
  late final _controller =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 450),
      )..addStatusListener((status) {
        if (status.isCompleted) _clear();
      });

  ui.Image? _old;
  Offset _from = Offset.zero;

  /// Keeps the screen as it is now, until the theme has changed.
  void hold(Offset from) {
    if (MediaQuery.disableAnimationsOf(context)) return;
    final screen = _screen.currentContext?.findRenderObject();
    if (screen is! RenderRepaintBoundary) return;
    _clear();
    _controller.value = 0;
    setState(() {
      _from = from;
      _old = screen.toImageSync(
        pixelRatio: MediaQuery.devicePixelRatioOf(context),
      );
    });
  }

  void _clear() {
    _old?.dispose();
    if (mounted && _old != null) setState(() => _old = null);
    _old = null;
  }

  @override
  void dispose() {
    _controller.dispose();
    _old?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(themeModeProvider, (_, _) {
      if (_old != null) _controller.forward(from: 0);
    });
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(key: _screen, child: widget.child),
        if (_old case final old?)
          IgnorePointer(
            child: CustomPaint(painter: _IrisPainter(old, _from, _controller)),
          ),
      ],
    );
  }
}

class _IrisPainter extends CustomPainter {
  _IrisPainter(this.old, this.from, this.animation) : super(repaint: animation);

  final ui.Image old;
  final Offset from;
  final Animation<double> animation;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    final far = [
      bounds.topLeft,
      bounds.topRight,
      bounds.bottomLeft,
      bounds.bottomRight,
    ].map((corner) => (corner - from).distance).reduce((a, b) => a > b ? a : b);
    canvas
      ..clipPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(bounds)
          ..addOval(
            Rect.fromCircle(
              center: from,
              radius: far * Curves.easeInOutCubic.transform(animation.value),
            ),
          ),
      )
      ..drawImageRect(
        old,
        Offset.zero & Size(old.width.toDouble(), old.height.toDouble()),
        bounds,
        Paint(),
      );
  }

  @override
  bool shouldRepaint(_IrisPainter previous) => previous.old != old;
}
