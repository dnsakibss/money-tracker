import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/language.dart';
import '../services/browser.dart';
import '../state/providers.dart';
import 'motion.dart';
import 'theme_reveal.dart';

/// Switches between the white and the black theme, and remembers the choice.
class ThemeButton extends ConsumerWidget {
  const ThemeButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return IconButton(
      tooltip: dark
          ? tr('White theme', 'সাদা থিম')
          : tr('Black theme', 'কালো থিম'),
      onPressed: () {
        final button = context.findRenderObject()! as RenderBox;
        ThemeReveal.maybeOf(context)
            ?.hold(button.localToGlobal(button.size.center(Offset.zero)));
        final next = dark ? 'light' : 'dark';
        saveThemeForStart(next);
        ref.read(databaseProvider).setSetting(themeKey, next);
      },
      icon: AnimatedSwitcher(
        duration: motion(context, const Duration(milliseconds: 350)),
        transitionBuilder: (child, animation) => RotationTransition(
          turns: Tween<double>(begin: 0.5, end: 1).animate(animation),
          child: ScaleTransition(scale: animation, child: child),
        ),
        child: Icon(
          dark ? Icons.light_mode : Icons.dark_mode,
          key: ValueKey(dark),
        ),
      ),
    );
  }
}
