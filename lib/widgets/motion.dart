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
    duration: motion(context, const Duration(milliseconds: 600)),
    curve: Curves.easeOutCubic,
    builder: (context, v, _) => builder(context, v),
  );
}

/// Fades its child in and moves it into place once, from [from] pixels away.
/// Give it a new key to run it again. What was there before goes at once, so
/// only one screen has to be drawn in each frame.
class Appear extends StatefulWidget {
  const Appear({required this.child, this.from = Offset.zero, super.key});

  final Offset from;
  final Widget child;

  @override
  State<Appear> createState() => _AppearState();
}

class _AppearState extends State<Appear> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  );
  late final _curve = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
  );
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
    _curve.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _curve,
    child: AnimatedBuilder(
      animation: _curve,
      builder: (context, child) => Transform.translate(
        offset: widget.from * (1 - _curve.value),
        child: child,
      ),
      child: widget.child,
    ),
  );
}

/// Opens a page with one short fade and lift. The page underneath stands
/// still, so it costs nothing to draw.
class LightPageTransitions extends PageTransitionsBuilder {
  const LightPageTransitions();

  @override
  Duration get transitionDuration => const Duration(milliseconds: 220);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curve = CurveTween(curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: animation.drive(curve),
      child: SlideTransition(
        position: animation.drive(
          Tween(begin: const Offset(0, 0.03), end: Offset.zero).chain(curve),
        ),
        child: child,
      ),
    );
  }
}

/// Gives [builder] a scroll controller that glides when a mouse wheel turns.
/// Flutter otherwise jumps the whole step in one frame.
class SmoothScroll extends StatefulWidget {
  const SmoothScroll({required this.builder, super.key});

  final Widget Function(BuildContext context, ScrollController controller)
  builder;

  @override
  State<SmoothScroll> createState() => _SmoothScrollState();
}

class _SmoothScrollState extends State<SmoothScroll> {
  final _controller = _SmoothController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _controller);
}

class _SmoothController extends ScrollController {
  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) => _SmoothPosition(
    physics: physics,
    context: context,
    oldPosition: oldPosition,
  );
}

class _SmoothPosition extends ScrollPositionWithSingleContext {
  _SmoothPosition({
    required super.physics,
    required super.context,
    super.oldPosition,
  });

  /// A touchpad sends many small steps, which are smooth already.
  static const _wheelStep = 40;

  double? _target;

  @override
  void pointerScroll(double delta) {
    if (delta.abs() < _wheelStep ||
        MediaQuery.disableAnimationsOf(context.storageContext)) {
      _target = null;
      super.pointerScroll(delta);
      return;
    }
    // Turning the wheel again adds to the step that is still under way.
    final target = ((_target ?? pixels) + delta).clamp(
      minScrollExtent,
      maxScrollExtent,
    );
    if (target == pixels) return;
    _target = target;
    animateTo(
      target,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
    ).whenComplete(() {
      if (_target == target) _target = null;
    });
  }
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
