import 'package:material_ui/material_ui.dart';

/// [normal], or no time at all when the phone is set to reduce motion.
Duration motion(BuildContext context, Duration normal) =>
    MediaQuery.disableAnimationsOf(context) ? Duration.zero : normal;

/// Rebuilds [builder] with a value that grows from 0 to [value], and from the
/// old value to the new one after that.
class Grow extends StatelessWidget {
  const Grow({required this.value, required this.builder, super.key});

  final double value;
  final Widget Function(BuildContext context, double value) builder;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: value),
    duration: motion(context, const Duration(milliseconds: 700)),
    curve: Curves.easeOutCubic,
    builder: (context, v, _) => builder(context, v),
  );
}

/// Lifts its child a little under a mouse, and presses it in under a finger.
class Lively extends StatefulWidget {
  const Lively({required this.child, super.key});

  final Widget child;

  @override
  State<Lively> createState() => _LivelyState();
}

class _LivelyState extends State<Lively> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => setState(() => _hovered = true),
    onExit: (_) => setState(() => _hovered = false),
    child: Listener(
      onPointerDown: (_) => setState(() => _pressed = true),
      onPointerUp: (_) => setState(() => _pressed = false),
      onPointerCancel: (_) => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed
            ? 0.98
            : _hovered
            ? 1.01
            : 1,
        duration: motion(context, const Duration(milliseconds: 150)),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    ),
  );
}
