import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/month.dart';
import '../services/browser.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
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
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // The app can stay open past midnight or into a new month.
    _lifecycle = AppLifecycleListener(onResume: _refreshToday);
  }

  void _refreshToday() {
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

  Widget _body(AsyncValue<MonthView> view) => view.when(
    loading: () => const SizedBox.shrink(),
    error: (error, _) => EmptyState(
      icon: Icons.error_outline,
      title: 'Your data could not be opened',
      body: 'Close the app and open it again.\n\n$error',
    ),
    data: (v) => switch (_tab) {
      0 => MonthTab(summary: v.summary, tips: v.tips),
      1 => EntriesTab(entries: v.summary.entries),
      2 => BudgetsTab(summary: v.summary),
      _ => SavingsTab(summary: v.summary, tips: v.tips),
    },
  );

  @override
  Widget build(BuildContext context) {
    final view = ref.watch(monthViewProvider);
    return Scaffold(
      appBar: AppBar(
        title: const _MonthSwitcher(),
        centerTitle: true,
        actions: [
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
      body: Column(
        children: [
          if (needsHomeScreen) const _HomeScreenNotice(),
          Expanded(child: _body(view)),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showEntrySheet(context),
        icon: const Icon(Icons.add),
        label: const Text('Add'),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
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
