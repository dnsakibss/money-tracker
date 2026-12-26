import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../services/browser.dart';
import '../state/cloud.dart';
import '../state/providers.dart';
import '../widgets/motion.dart';
import '../widgets/ribbon.dart';
import 'sign_in_screen.dart';

/// Shows the user manual before [child] to someone who is new to the app.
/// Anyone who has entries here or an account goes straight to [child].
class ManualFirst extends ConsumerWidget {
  const ManualFirst({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Starts syncing when the app opens, and finishes a sign-in with Google.
    ref.listen(cloudProvider, (_, _) {});
    final settings = ref.watch(settingsProvider);
    final usedBefore = ref.watch(usedBeforeProvider);
    // Stay blank for the moment it takes to know. On an error, [child] says so.
    if (!settings.hasError &&
        !usedBefore.hasError &&
        !(settings.hasValue && usedBefore.hasValue)) {
      return const Scaffold(body: SizedBox.shrink());
    }
    final skip =
        settings.hasError ||
        (usedBefore.value ?? true) ||
        settings.value!.containsKey(manualSeenKey);
    return AnimatedSwitcher(
      duration: motion(context, const Duration(milliseconds: 400)),
      child: skip
          ? child
          : ManualScreen(
              onDone: () =>
                  ref.read(databaseProvider).setSetting(manualSeenKey, 'yes'),
              // Signing in marks the manual as seen, so this screen goes away.
              onSignIn: ref.watch(cloudConfigProvider) == null
                  ? null
                  : () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const SignInScreen(),
                      ),
                    ),
            ),
    );
  }
}

typedef _Page = ({
  IconData icon,
  String title,
  List<(IconData, String)> points,
});

List<_Page> _pages() => [
  (
    icon: Icons.waving_hand,
    title: 'How Money Tracker works',
    points: [
      (Icons.add_circle_outline, 'You add what you earn and what you spend.'),
      (
        Icons.pie_chart_outline,
        'The app shows where your money goes each month.',
      ),
      (
        Icons.savings_outlined,
        'It tells you how much you can still spend and save.',
      ),
      if (needsHomeScreen)
        (
          Icons.ios_share,
          'First, tap Share in Safari, then "Add to Home Screen", and open '
              'the app from there. Entries added in this tab do not move with it.',
        ),
    ],
  ),
  (
    icon: Icons.add,
    title: 'Add your money',
    points: [
      (Icons.touch_app_outlined, 'Tap Add, then choose Spent or Income.'),
      (Icons.edit_outlined, 'Enter the amount and pick a category and a date.'),
      (
        Icons.list_alt,
        'Entries lists everything by day. Tap one to change it.',
      ),
      (Icons.swipe_left_outlined, 'Swipe an entry left to delete it.'),
    ],
  ),
  (
    icon: Icons.pie_chart,
    title: 'See your month',
    points: [
      (
        Icons.gesture,
        'The ribbon is your income. Each colour is a category you spent on, '
            'and the grey threads are what is left.',
      ),
      (
        Icons.bar_chart,
        'Where it went ranks your categories. Tap one for details.',
      ),
      (Icons.chevron_right, 'Use the arrows at the top to see other months.'),
    ],
  ),
  (
    icon: Icons.savings,
    title: 'Spend less, save more',
    points: [
      (
        Icons.speed,
        'In Budgets, set a monthly limit for a category. The app warns you at 80%.',
      ),
      (
        Icons.flag_outlined,
        'In Savings, set a goal. The app works out what you can spend each day.',
      ),
      (Icons.lightbulb_outline, 'Tips come from your own entries.'),
    ],
  ),
  (
    icon: Icons.cloud_done_outlined,
    title: 'Keep your entries safe',
    points: [
      (
        Icons.offline_pin_outlined,
        'Entries are saved on this device first, so the app works without internet.',
      ),
      (
        Icons.login,
        'Sign in from Settings to save them online and see them on your other devices.',
      ),
      (
        Icons.lock_outline,
        'Other people who use the app cannot see your entries.',
      ),
      (
        Icons.download_outlined,
        'Settings can also save a backup file or a spreadsheet.',
      ),
    ],
  ),
  (
    icon: Icons.check,
    title: 'You are ready',
    points: [
      (Icons.payments_outlined, "Start by adding this month's income."),
      (Icons.today_outlined, 'Then add what you spend, a little every day.'),
      if (!kIsWeb)
        (
          Icons.notifications_outlined,
          'Settings has a daily reminder, so you do not forget.',
        ),
      (
        Icons.menu_book_outlined,
        'To read this again, open Settings and tap User manual.',
      ),
    ],
  ),
];

/// The user manual, one short page at a time.
class ManualScreen extends StatefulWidget {
  const ManualScreen({required this.onDone, this.onSignIn, super.key});

  final VoidCallback onDone;

  /// Offered on the first page to people who already have an account.
  final VoidCallback? onSignIn;

  @override
  State<ManualScreen> createState() => _ManualScreenState();
}

class _ManualScreenState extends State<ManualScreen> {
  final _controller = PageController();
  final _all = _pages();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _move(int by) {
    final page = _page + by;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.jumpToPage(page);
    } else {
      _controller.animateToPage(
        page,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final last = _page == _all.length - 1;
    return Scaffold(
      body: DotGrid(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: TextButton(
                        onPressed: widget.onDone,
                        child: Text(last ? 'Close' : 'Skip'),
                      ),
                    ),
                  ),
                  Expanded(
                    child: PageView(
                      controller: _controller,
                      onPageChanged: (page) => setState(() => _page = page),
                      children: [for (final page in _all) _PageView(page)],
                    ),
                  ),
                  if (_page == 0 && widget.onSignIn != null)
                    TextButton(
                      onPressed: widget.onSignIn,
                      child: const Text('I already use this app. Sign in'),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                    child: Row(
                      children: [
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: _page == 0
                                ? null
                                : TextButton(
                                    onPressed: () => _move(-1),
                                    child: const Text('Back'),
                                  ),
                          ),
                        ),
                        Semantics(
                          label: 'Page ${_page + 1} of ${_all.length}',
                          child: Row(
                            children: [
                              for (var i = 0; i < _all.length; i++)
                                AnimatedContainer(
                                  duration: motion(
                                    context,
                                    const Duration(milliseconds: 250),
                                  ),
                                  width: i == _page ? 20 : 8,
                                  height: 8,
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: i == _page
                                        ? colors.primary
                                        : colors.outlineVariant,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: FilledButton(
                              onPressed: last ? widget.onDone : () => _move(1),
                              child: Text(last ? 'Start' : 'Next'),
                            ),
                          ),
                        ),
                      ],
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

class _PageView extends StatelessWidget {
  const _PageView(this.page);

  final _Page page;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return ListView(
      primary: false,
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: colors.primaryContainer,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(page.icon, size: 36, color: colors.onPrimaryContainer),
          ),
        ),
        const SizedBox(height: 24),
        Text(page.title, style: theme.textTheme.headlineMedium),
        const SizedBox(height: 24),
        for (final (icon, text) in page.points)
          Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: colors.primary),
                const SizedBox(width: 16),
                Expanded(child: Text(text, style: theme.textTheme.bodyLarge)),
              ],
            ),
          ),
      ],
    );
  }
}
