import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/language.dart';
import '../services/browser.dart';
import '../state/cloud.dart';
import '../state/providers.dart';
import '../widgets/motion.dart';
import '../widgets/ribbon.dart';
import 'language_screen.dart';
import 'sign_in_screen.dart';

/// Asks for the language, and then shows the user manual before [child] to
/// someone who is new to the app.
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
    if (!settings.hasError && ref.watch(languageProvider) == null) {
      return const Appear(key: ValueKey('language'), child: LanguageScreen());
    }
    return Appear(
      key: ValueKey(skip),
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
    title: tr('How Money Tracker works', 'খরচের খাতা যেভাবে কাজ করে'),
    points: [
      (
        Icons.add_circle_outline,
        tr(
          'You add what you earn and what you spend.',
          'আপনি আয় ও খরচ লিখে রাখবেন।',
        ),
      ),
      (
        Icons.pie_chart_outline,
        tr(
          'The app shows where your money goes each month.',
          'প্রতি মাসে টাকা কোথায় যায়, অ্যাপ তা দেখাবে।',
        ),
      ),
      (
        Icons.savings_outlined,
        tr(
          'It tells you how much you can still spend and save.',
          'আর কত খরচ করতে ও জমাতে পারবেন, তাও জানাবে।',
        ),
      ),
      if (needsHomeScreen)
        (
          Icons.ios_share,
          tr(
            'First, tap Share in Safari, then "Add to Home Screen", and open '
                'the app from there. Entries added in this tab do not move with it.',
            'আগে Safari-তে Share চাপুন, তারপর "Add to Home Screen" চাপুন এবং সেখান থেকে অ্যাপ খুলুন। এই ট্যাবে যোগ করা এন্ট্রি সেখানে যাবে না।',
          ),
        ),
    ],
  ),
  (
    icon: Icons.add,
    title: tr('Add your money', 'টাকার হিসাব লিখুন'),
    points: [
      (
        Icons.touch_app_outlined,
        tr(
          'Tap Add, then choose Spent or Income.',
          '"যোগ করুন" চাপুন, তারপর খরচ বা আয় বেছে নিন।',
        ),
      ),
      (
        Icons.edit_outlined,
        tr(
          'Enter the amount and pick a category and a date.',
          'টাকার পরিমাণ লিখে খাত ও তারিখ বেছে নিন।',
        ),
      ),
      (
        Icons.list_alt,
        tr(
          'Entries lists everything by day. Tap one to change it.',
          'এন্ট্রি পাতায় দিন অনুযায়ী সব দেখাবে। বদলাতে চাইলে সেটিতে চাপুন।',
        ),
      ),
      (
        Icons.swipe_left_outlined,
        tr(
          'Swipe an entry left to delete it.',
          'মুছতে চাইলে এন্ট্রি বাঁ দিকে টানুন।',
        ),
      ),
    ],
  ),
  (
    icon: Icons.pie_chart,
    title: tr('See your month', 'মাসের হিসাব দেখুন'),
    points: [
      (
        Icons.gesture,
        tr(
          'The ribbon is your income. Each colour is a category you spent on, '
              'and the grey threads are what is left.',
          'ফিতাটি আপনার আয়। প্রতিটি রং একটি খরচের খাত, আর ধূসর সুতাগুলো হলো যা বাকি আছে।',
        ),
      ),
      (
        Icons.bar_chart,
        tr(
          'Where it went ranks your categories. Tap one for details.',
          '"কোথায় খরচ হলো" অংশে বেশি থেকে কম খরচের খাত দেখাবে। বিস্তারিত দেখতে চাপুন।',
        ),
      ),
      (
        Icons.chevron_right,
        tr(
          'Use the arrows at the top to see other months.',
          'অন্য মাস দেখতে ওপরের তীর চাপুন।',
        ),
      ),
    ],
  ),
  (
    icon: Icons.savings,
    title: tr('Spend less, save more', 'কম খরচ, বেশি সঞ্চয়'),
    points: [
      (
        Icons.speed,
        tr(
          'In Budgets, set a monthly limit for a category. The app warns you at 80%.',
          'বাজেট পাতায় কোনো খাতের মাসিক সীমা দিন। ৮০% খরচ হলে অ্যাপ সতর্ক করবে।',
        ),
      ),
      (
        Icons.flag_outlined,
        tr(
          'In Savings, set a goal. The app works out what you can spend each day.',
          'সঞ্চয় পাতায় লক্ষ্য ঠিক করুন। দিনে কত খরচ করা যাবে, অ্যাপ হিসাব করে দেবে।',
        ),
      ),
      (
        Icons.lightbulb_outline,
        tr(
          'Tips come from your own entries.',
          'আপনার এন্ট্রি দেখেই পরামর্শ দেওয়া হয়।',
        ),
      ),
    ],
  ),
  (
    icon: Icons.cloud_done_outlined,
    title: tr('Keep your entries safe', 'এন্ট্রি নিরাপদ রাখুন'),
    points: [
      (
        Icons.offline_pin_outlined,
        tr(
          'Entries are saved on this device first, so the app works without internet.',
          'এন্ট্রি আগে এই ডিভাইসে সেভ হয়, তাই ইন্টারনেট ছাড়াও অ্যাপ চলে।',
        ),
      ),
      (
        Icons.login,
        tr(
          'Sign in from Settings to save them online and see them on your other devices.',
          'অনলাইনে সেভ করতে ও অন্য ডিভাইসে দেখতে সেটিংস থেকে সাইন ইন করুন।',
        ),
      ),
      (
        Icons.lock_outline,
        tr(
          'Other people who use the app cannot see your entries.',
          'অ্যাপের অন্য কেউ আপনার এন্ট্রি দেখতে পারে না।',
        ),
      ),
      (
        Icons.download_outlined,
        tr(
          'Settings can also save a backup file or a spreadsheet.',
          'সেটিংস থেকে ব্যাকআপ ফাইল বা স্প্রেডশিটও নেওয়া যায়।',
        ),
      ),
    ],
  ),
  (
    icon: Icons.check,
    title: tr('You are ready', 'আপনি প্রস্তুত'),
    points: [
      (
        Icons.payments_outlined,
        tr(
          "Start by adding this month's income.",
          'প্রথমে এ মাসের আয় যোগ করুন।',
        ),
      ),
      (
        Icons.today_outlined,
        tr(
          'Then add what you spend, a little every day.',
          'তারপর প্রতিদিন একটু একটু করে খরচ লিখুন।',
        ),
      ),
      if (!kIsWeb)
        (
          Icons.notifications_outlined,
          tr(
            'Settings has a daily reminder, so you do not forget.',
            'ভুলে না যেতে সেটিংসে প্রতিদিনের রিমাইন্ডার চালু করুন।',
          ),
        ),
      (
        Icons.menu_book_outlined,
        tr(
          'To read this again, open Settings and tap User manual.',
          'এটি আবার পড়তে সেটিংসে গিয়ে "ব্যবহার নির্দেশিকা" চাপুন।',
        ),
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
                        child: Text(
                          last
                              ? tr('Close', 'বন্ধ করুন')
                              : tr('Skip', 'বাদ দিন'),
                        ),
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
                      child: Text(
                        tr(
                          'I already use this app. Sign in',
                          'আগে থেকেই ব্যবহার করি। সাইন ইন',
                        ),
                      ),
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
                                    child: Text(tr('Back', 'পেছনে')),
                                  ),
                          ),
                        ),
                        Semantics(
                          label: tr(
                            'Page ${_page + 1} of ${_all.length}',
                            '${localDigits(_all.length)} পাতার ${localDigits(_page + 1)} নম্বর',
                          ),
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
                              child: Text(
                                last
                                    ? tr('Start', 'শুরু করুন')
                                    : tr('Next', 'পরের পাতা'),
                              ),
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
    return SmoothScroll(
      builder: (context, controller) => ListView(
        controller: controller,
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
              child: Icon(
                page.icon,
                size: 36,
                color: colors.onPrimaryContainer,
              ),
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
      ),
    );
  }
}
