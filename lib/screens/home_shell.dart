import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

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
        title: 'Your data could not be opened',
        body: 'Close the app and open it again.\n\n${view.error}',
      );
    }
    final v = _shown = view.value ?? _shown;
    if (v == null) return const SizedBox.shrink();
    final key = ValueKey((_tab, v.summary.month));
    return AnimatedSwitcher(
      duration: motion(context, const Duration(milliseconds: 300)),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: child.key == key
            ? SlideTransition(
                position: Tween(
                  begin: Offset(0.12 * _from, 0),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              )
            : child,
      ),
      child: KeyedSubtree(
        key: key,
        child: switch (_tab) {
          0 => MonthTab(summary: v.summary, tips: v.tips),
          1 => EntriesTab(entries: v.summary.entries),
          2 => BudgetsTab(summary: v.summary),
          _ => SavingsTab(summary: v.summary, tips: v.tips),
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final view = ref.watch(monthViewProvider);
    ref.listen(selectedMonthProvider, (before, now) {
      _from = before == null || now.compareTo(before) >= 0 ? 1 : -1;
    });
    return Scaffold(
      appBar: AppBar(
        title: const _MonthSwitcher(),
        centerTitle: true,
        actions: [
          const ThemeButton(),
          IconButton(
            tooltip: 'Settings',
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
        label: const Text('Add'),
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
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.pie_chart_outline),
              selectedIcon: Icon(Icons.pie_chart),
              label: 'Month',
            ),
            NavigationDestination(icon: Icon(Icons.list_alt), label: 'Entries'),
            NavigationDestination(
              icon: Icon(Icons.speed_outlined),
              selectedIcon: Icon(Icons.speed),
              label: 'Budgets',
            ),
            NavigationDestination(
              icon: Icon(Icons.savings_outlined),
              selectedIcon: Icon(Icons.savings),
              label: 'Savings',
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
        'Before you add anything, tap Share in Safari, then "Add to Home '
        'Screen", and open the app from there. Entries you add in this tab '
        'do not move with it.',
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
          tooltip: 'Previous month',
          icon: const Icon(Icons.chevron_left),
          onPressed: () => notifier.move(-1),
        ),
        Flexible(
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => notifier.select(Month.of(ref.read(todayProvider))),
            child: Tooltip(
              message: 'Go to this month',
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
          tooltip: 'Next month',
          icon: const Icon(Icons.chevron_right),
          onPressed: () => notifier.move(1),
        ),
      ],
    );
  }
}
