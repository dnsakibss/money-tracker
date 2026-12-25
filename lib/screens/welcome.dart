import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/money.dart';
import '../state/providers.dart';

/// Greets the user when the app opens, then fades to reveal [child].
/// A tap skips it, and it stays away when the phone is set to reduce motion.
class Welcome extends ConsumerStatefulWidget {
  const Welcome({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<Welcome> createState() => _WelcomeState();
}

class _WelcomeState extends ConsumerState<Welcome>
    with SingleTickerProviderStateMixin {
  static const _leaveAt = 0.8;

  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _skip() {
    if (_controller.value < _leaveAt) _controller.forward(from: _leaveAt);
  }

  Animation<double> _part(double from, double to, [Curve? curve]) =>
      CurvedAnimation(
        parent: _controller,
        curve: Interval(from, to, curve: curve ?? Curves.easeOutCubic),
      );

  static String _greeting() => switch (DateTime.now().hour) {
    >= 5 && < 12 => 'Good morning',
    >= 12 && < 17 => 'Good afternoon',
    _ => 'Good evening',
  };

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      widget.child,
      AnimatedBuilder(
        animation: _controller,
        builder: (context, screen) =>
            _controller.isCompleted ? const SizedBox.shrink() : screen!,
        child: _screen(context),
      ),
    ],
  );

  Widget _screen(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final summary = ref.watch(monthViewProvider).value?.summary;
    final message = summary == null || summary.isEmpty || summary.left < 0
        ? 'See where your money goes'
        : 'You have ${formatMoney(summary.left, whole: true)} left this month';

    Widget rise(Animation<double> animation, Widget child) => FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0, 0.6),
          end: Offset.zero,
        ).animate(animation),
        child: child,
      ),
    );

    return FadeTransition(
      opacity: ReverseAnimation(_part(_leaveAt, 1, Curves.easeInOut)),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _skip,
        child: Material(
          color: colors.surface,
          child: SizedBox.expand(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ScaleTransition(
                    scale: _part(0, 0.25, Curves.easeOutBack),
                    child: Container(
                      width: 96,
                      height: 96,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: colors.primary,
                        borderRadius: BorderRadius.circular(28),
                      ),
                      child: Text(
                        '৳',
                        style: theme.textTheme.displayMedium?.copyWith(
                          color: colors.onPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  rise(
                    _part(0.12, 0.35),
                    Text(
                      '${_greeting()}, welcome',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  rise(
                    _part(0.25, 0.48),
                    Text(
                      message,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
