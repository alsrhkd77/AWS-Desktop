import 'package:easy_localization/easy_localization.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/app_logo.dart';
import 'recent_commands_panel.dart';
import 'session_guard.dart';
import 'shell_destinations.dart';

/// Rail on the left, the current page, and the recent-commands panel below.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _select(int branch) => navigationShell.goBranch(
    branch,
    initialLocation: branch == navigationShell.currentIndex,
  );

  @override
  Widget build(BuildContext context) {
    final outline = Theme.of(context).colorScheme.outline;
    return SessionGuard(
      child: Scaffold(
        body: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                border: Border(right: BorderSide(color: outline)),
              ),
              // Groups keep Tab inside one area until it is done: rail,
              // page, then the recent-commands panel.
              child: FocusTraversalGroup(
                child: _Rail(
                  selected: navigationShell.currentIndex,
                  onSelect: _select,
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: FocusTraversalGroup(child: navigationShell)),
                  FocusTraversalGroup(child: const RecentCommandsPanel()),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Feature destinations at the top and settings pinned to the bottom.
///
/// NavigationRail lays out all destinations as one group, so the two groups
/// are two rails sharing one selected branch.
class _Rail extends StatelessWidget {
  const _Rail({required this.selected, required this.onSelect});

  final int selected;
  final ValueChanged<int> onSelect;

  Widget _group(List<ShellDestination> items, {Widget? leading}) {
    final index = items.indexWhere((d) => d.branch == selected);
    return NavigationRail(
      leading: leading,
      selectedIndex: index < 0 ? null : index,
      onDestinationSelected: (i) => onSelect(items[i].branch),
      destinations: [
        for (final d in items)
          NavigationRailDestination(
            icon: Icon(d.icon),
            label: Text(d.labelKey.tr()),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: _group(
            shellFeatureDestinations,
            leading: const Padding(
              padding: EdgeInsets.only(top: 6, bottom: 4),
              child: AppLogo(),
            ),
          ),
        ),
        IntrinsicHeight(child: _group(shellBottomDestinations)),
        const SizedBox(height: 8),
      ],
    );
  }
}
