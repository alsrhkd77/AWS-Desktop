import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/aws_cli/cli_result.dart';
import '../../core/command_history/command_history_cubit.dart';
import '../../core/l10n/locale_keys.g.dart';
import '../../core/theme/app_palette.dart';
import '../../core/routing/app_routes.dart';

/// Shows the last few CLI calls and their results under every shell page.
class RecentCommandsPanel extends StatefulWidget {
  const RecentCommandsPanel({super.key});

  @override
  State<RecentCommandsPanel> createState() => _RecentCommandsPanelState();
}

class _RecentCommandsPanelState extends State<RecentCommandsPanel> {
  bool _expanded = true;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = AppTokens.of(context);
    final history = context.watch<CommandHistoryCubit>().state;
    return Semantics(
      container: true,
      label: LocaleKeys.recent_title.tr(),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerLow,
          border: Border(top: BorderSide(color: theme.colorScheme.outline)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 34,
              child: Padding(
                padding: const EdgeInsets.only(left: 20, right: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        LocaleKeys.recent_title.tr(),
                        style: theme.textTheme.labelMedium!.copyWith(
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: context.goLogs,
                      child: Text(LocaleKeys.recent_allLogs.tr()),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip:
                          (_expanded
                                  ? LocaleKeys.recent_collapse
                                  : LocaleKeys.recent_expand)
                              .tr(),
                      onPressed: () => setState(() => _expanded = !_expanded),
                      icon: Icon(
                        _expanded ? Icons.expand_more : Icons.expand_less,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_expanded)
              if (history.isEmpty)
                Container(
                  height: 30,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  alignment: Alignment.centerLeft,
                  decoration: BoxDecoration(
                    border: Border(top: BorderSide(color: tokens.divider)),
                  ),
                  child: Text(
                    LocaleKeys.recent_empty.tr(),
                    style: theme.textTheme.bodySmall,
                  ),
                )
              else
                for (final invocation in history) _Row(invocation),
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.invocation);

  final CliInvocation invocation;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = AppTokens.of(context);
    final small = theme.textTheme.bodySmall!;
    final (
      Widget icon,
      String status,
      Color statusColor,
    ) = switch (invocation.state) {
      CliInvocationState.running => (
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: scheme.secondary,
            shape: BoxShape.circle,
          ),
        ),
        LocaleKeys.recent_running.tr(),
        scheme.onSurface,
      ),
      CliInvocationState.succeeded => (
        Icon(Icons.check, size: 14, color: scheme.secondary),
        LocaleKeys.recent_done.tr(
          args: [_seconds(invocation.duration ?? Duration.zero)],
        ),
        tokens.secondaryText,
      ),
      CliInvocationState.failed => (
        Icon(Icons.close, size: 14, color: scheme.error),
        invocation.errorCode ?? 'Error',
        scheme.error,
      ),
    };
    return Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: tokens.divider)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 24,
            child: Align(alignment: Alignment.centerLeft, child: icon),
          ),
          Expanded(
            child: Tooltip(
              message: invocation.display,
              child: Text(
                invocation.display,
                style: tokens.mono,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          SizedBox(
            width: 150,
            child: Padding(
              padding: const EdgeInsets.only(left: 16),
              child: Text(
                status,
                style: small.copyWith(color: statusColor),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          SizedBox(
            width: 56,
            child: Text(
              _time(context, invocation.startedAt),
              style: small,
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }

  static String _seconds(Duration d) =>
      (d.inMilliseconds / 1000).toStringAsFixed(1);

  static String _time(BuildContext context, DateTime t) {
    if (DateTime.now().difference(t) < const Duration(minutes: 1)) {
      return LocaleKeys.recent_justNow.tr();
    }
    return DateFormat.Hm(context.locale.toLanguageTag()).format(t);
  }
}
