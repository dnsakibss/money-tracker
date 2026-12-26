import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/language.dart';
import '../logic/month.dart';
import '../services/browser.dart';
import '../state/cloud.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';
import '../widgets/ribbon.dart';
import '../widgets/theme_button.dart';
import 'budgets_tab.dart';
import 'entries_tab.dart';
import 'entry_sheet.dart';
import 'month_tab.dart';
import 'savings_tab.dart';
import 'settings_screen.dart';

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int _tab = 0;

  /// What was last on screen. It stays there while another month loads.
  MonthView? _shown;

  /// The side new content slides in from: 1 is the right, -1 the left.
  int _from = 1;

  void _openTab(int tab) => setState(() {
    _from = tab >= _tab ? 1 : -1;
    _tab = tab;
  });

  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // The app can stay open past midnight or into a new month.
    _lifecycle = AppLifecycleListener(onResume: _refreshToday);
  }

  void _refreshToday() {
    ref.read(cloudProvider.notifier).sync();
    final wasCurrent =
        ref.read(selectedMonthProvider) == Month.of(ref.read(todayProvider));
    ref.read(todayProvider.notifier).refresh();
    if (wasCurrent) {
      ref
          .read(selectedMonthProvider.notifier)
          .select(Month.of(ref.read(todayProvider)));
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Widget _body(AsyncValue<MonthView> view) {
    if (view.hasError) {
      return EmptyState(
        icon: Icons.error_outline,
        title: tr('Your data could not be opened', 'আপনার তথ্য খোলা যায়নি'),
        body: tr(
          'Close the app and open it again.\n\n${view.error}',
          'অ্যাপ বন্ধ করে আবার খুলুন।\n\n${view.error}',
        ),
      );
    }
    final v = _shown = view.value ?? _shown;
    if (v == null) return const SizedBox.shrink();
    final key = ValueKey((_tab, v.summary.month));
    return Appear(
      key: key,
      from: Offset(32.0 * _from, 0),
      child: switch (_tab) {
        0 => MonthTab(summary: v.summary, tips: v.tips),
        1 => EntriesTab(entries: v.summary.entries),
        2 => BudgetsTab(summary: v.summary),
        _ => SavingsTab(summary: v.summary, tips: v.tips),
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final view = ref.watch(monthViewProvider);
    final wide = MediaQuery.sizeOf(context).width >= 720;
    ref.listen(selectedMonthProvider, (before, now) {
      _from = before == null || now.compareTo(before) >= 0 ? 1 : -1;
    });
    return Scaffold(
      appBar: AppBar(
        // Beside the name on a computer, and under it on a phone.
        toolbarHeight: 64,
        leadingWidth: wide ? 280 : 0,
        leading: wide
            ? const Padding(padding: EdgeInsets.only(left: 20), child: Brand())
            : const SizedBox.shrink(),
        title: wide ? const _MonthSwitcher() : const Brand(),
        titleSpacing: 16,
        centerTitle: wide,
        bottom: wide
            ? null
            : const PreferredSize(
                preferredSize: Size.fromHeight(48),
                child: SizedBox(
                  height: 48,
                  child: Center(child: _MonthSwitcher()),
                ),
              ),
        actions: [
          const ThemeButton(),
          IconButton(
            tooltip: tr('Settings', 'সেটিংস'),
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      body: DotGrid(
        child: Column(
          children: [
            if (needsHomeScreen) const _HomeScreenNotice(),
            Expanded(
              // Keeps lines a comfortable length on a computer screen.
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: _body(view),
                ),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showEntrySheet(context),
        icon: const Icon(Icons.add),
        label: Text(tr('Add', 'যোগ করুন')),
      ),
      bottomNavigationBar: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
        ),
        child: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: _openTab,
          destinations: [
            NavigationDestination(
              icon: Icon(Icons.pie_chart_outline),
              selectedIcon: Icon(Icons.pie_chart),
              label: tr('Month', 'মাস'),
            ),
            NavigationDestination(
              icon: Icon(Icons.list_alt),
              label: tr('Entries', 'এন্ট্রি'),
            ),
            NavigationDestination(
              icon: Icon(Icons.speed_outlined),
              selectedIcon: Icon(Icons.speed),
              label: tr('Budgets', 'বাজেট'),
            ),
            NavigationDestination(
              icon: Icon(Icons.savings_outlined),
              selectedIcon: Icon(Icons.savings),
              label: tr('Savings', 'সঞ্চয়'),
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeScreenNotice extends StatelessWidget {
  const _HomeScreenNotice();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      color: colors.tertiaryContainer,
      padding: const EdgeInsets.all(16),
      child: Text(
        tr(
          'Before you add anything, tap Share in Safari, then "Add to Home '
              'Screen", and open the app from there. Entries you add in this tab '
              'do not move with it.',
          'কিছু যোগ করার আগে Safari-তে Share চাপুন, তারপর "Add to Home Screen" চাপুন এবং সেখান থেকে অ্যাপ খুলুন। এই ট্যাবে যোগ করা এন্ট্রি সেখানে যাবে না।',
        ),
        style: TextStyle(color: colors.onTertiaryContainer),
      ),
    );
  }
}

class _MonthSwitcher extends ConsumerWidget {
  const _MonthSwitcher();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = ref.watch(selectedMonthProvider);
    final notifier = ref.read(selectedMonthProvider.notifier);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: tr('Previous month', 'আগের মাস'),
          icon: const Icon(Icons.chevron_left),
          onPressed: () => notifier.move(-1),
        ),
        Flexible(
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => notifier.select(Month.of(ref.read(todayProvider))),
            child: Tooltip(
              message: tr('Go to this month', 'চলতি মাসে যান'),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: FittedBox(
                  child: Text(
                    month.label,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: tr('Next month', 'পরের মাস'),
          icon: const Icon(Icons.chevron_right),
          onPressed: () => notifier.move(1),
        ),
      ],
    );
  }
}
