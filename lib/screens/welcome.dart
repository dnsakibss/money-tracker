import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/language.dart';
import '../logic/money.dart';
import '../state/providers.dart';
import '../widgets/ribbon.dart';

const _wholeRibbon = <Slice>[
  (start: 0, end: 0.34),
  (start: 0.34, end: 0.6),
  (start: 0.6, end: 0.8),
  (start: 0.8, end: 1),
];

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
  late final _unroll = _part(0, 0.45, Curves.easeInOutCubic);

  /// 0 while it is showing, 1 while it leaves, and 2 when it is gone.
  final _status = ValueNotifier(0);
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() {
      final v = _controller.value;
      _status.value = v < _leaveAt
          ? 0
          : v < 1
          ? 1
          : 2;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else {
      // The first frame also loads the fonts. Move only once it is out.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _status.dispose();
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
    >= 5 && < 12 => tr('Good morning', 'শুভ সকাল'),
    >= 12 && < 17 => tr('Good afternoon', 'শুভ অপরাহ্ন'),
    _ => tr('Good evening', 'শুভ সন্ধ্যা'),
  };

  @override
  Widget build(BuildContext context) {
    final leaving = _part(_leaveAt, 1, Curves.easeInOutCubic);
    return AnimatedBuilder(
      animation: _status,
      child: _screen(context),
      builder: (context, screen) => Stack(
        fit: StackFit.expand,
        children: [
          // Ready underneath, but not drawn or moving before it can be seen.
          Offstage(
            key: const ValueKey('app'),
            offstage: _status.value == 0,
            child: TickerMode(enabled: _status.value == 2, child: widget.child),
          ),
          if (_status.value < 2)
            AnimatedBuilder(
              animation: leaving,
              child: screen,
              // Lifts like a curtain. Moving it is cheaper than fading it.
              builder: (context, screen) => FractionalTranslation(
                translation: Offset(0, -leaving.value),
                child: screen,
              ),
            ),
        ],
      ),
    );
  }

  Widget _screen(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final summary = ref.watch(monthViewProvider).value?.summary;
    final asked = ref.watch(languageProvider) != null;
    final message = !asked
        ? 'খরচের খাতা, Money Tracker'
        : summary == null || summary.isEmpty || summary.left < 0
        ? tr('See where your money goes', 'দেখুন টাকা কোথায় যায়')
        : tr(
            'You have ${formatMoney(summary.left, whole: true)} left this month',
            'এ মাসে আপনার ${formatMoney(summary.left, whole: true)} বাকি আছে',
          );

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

    return RepaintBoundary(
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
                  SizedBox(
                    height: 220,
                    child: OverflowBox(
                      maxWidth: MediaQuery.sizeOf(context).width,
                      child: Ribbon(slices: _wholeRibbon, unroll: _unroll),
                    ),
                  ),
                  const SizedBox(height: 28),
                  rise(
                    _part(0.12, 0.35),
                    Text(
                      asked
                          ? tr(
                              '${_greeting()}, welcome',
                              '${_greeting()}, স্বাগতম',
                            )
                          : 'স্বাগতম, welcome',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineMedium,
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
