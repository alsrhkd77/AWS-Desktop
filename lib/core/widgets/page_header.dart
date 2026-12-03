import 'package:material_ui/material_ui.dart';

import '../session/session_chip.dart';

/// The 52px bar at the top of every shell page: title or breadcrumbs on the
/// left, then actions and the session menu on the right.
class PageHeader extends StatelessWidget {
  const PageHeader({super.key, required this.title, this.actions = const []});

  final Widget title;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: theme.colorScheme.outline)),
      ),
      child: Row(
        children: [
          Expanded(
            child: DefaultTextStyle.merge(
              style: theme.textTheme.titleSmall,
              child: title,
            ),
          ),
          for (final action in actions) ...[action, const SizedBox(width: 8)],
          const SessionChip(),
        ],
      ),
    );
  }
}
