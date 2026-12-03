import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/aws_cli/cli_status_cubit.dart';
import '../../../core/command_history/command_history_cubit.dart';
import '../../../core/format/byte_format.dart';
import '../../../core/l10n/locale_keys.g.dart';
import '../../../core/logging/app_logging.dart';
import '../../../core/routing/app_routes.dart';
import '../../../core/session/session_bloc.dart';
import '../../../core/settings/app_settings.dart';
import '../../../core/settings/settings_cubit.dart';
import '../../../core/storage/app_data_cleaner.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_theme.dart';

Future<void> showDeleteAllDataDialog(BuildContext context) async {
  final cleaner = context.read<AppDataCleaner>();
  final created = await cleaner.createdProfiles();
  if (!context.mounted) return;
  final choice = await showDialog<_Choice>(
    context: context,
    builder: (_) => _DeleteAllDataDialog(createdProfiles: created),
  );
  if (choice == null || !context.mounted) return;

  final profilesRemoved = await cleaner.deleteAll(
    removeCreatedProfiles: choice.removeProfiles,
  );
  if (!context.mounted) return;
  context.read<SessionBloc>().add(const SessionLoggedOut());
  context.read<SettingsCubit>().reset();
  context.read<CommandHistoryCubit>().clear();
  await context.setLocale(
    AppSettings.defaults.language.resolve(context.deviceLocale),
  );
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        profilesRemoved
            ? LocaleKeys.deleteAll_done.tr()
            : LocaleKeys.deleteAll_profilesFailed.tr(),
      ),
    ),
  );
  context.goStartup();
  await context.read<CliStatusCubit>().check();
}

final class _Choice {
  const _Choice({required this.removeProfiles});

  final bool removeProfiles;
}

class _DeleteAllDataDialog extends StatefulWidget {
  const _DeleteAllDataDialog({required this.createdProfiles});

  final Set<String> createdProfiles;

  @override
  State<_DeleteAllDataDialog> createState() => _DeleteAllDataDialogState();
}

class _DeleteAllDataDialogState extends State<_DeleteAllDataDialog> {
  bool _removeProfiles = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = AppTokens.of(context);
    final (count, bytes) = context.read<AppLogging>().usage();
    final logDir = context.read<AppLogging>().directory.path;
    final session = context.select<SessionBloc, String?>(
      (b) => b.state.session?.profile,
    );
    final created = widget.createdProfiles.toList()..sort();
    return AlertDialog(
      title: Text(LocaleKeys.deleteAll_title.tr()),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              LocaleKeys.deleteAll_desc.tr(),
              style: theme.textTheme.bodyMedium!.copyWith(
                color: tokens.secondaryText,
              ),
            ),
            const SizedBox(height: 16),
            DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(color: theme.colorScheme.outline),
                borderRadius: BorderRadius.circular(AppTheme.controlRadius),
              ),
              child: Column(
                children: [
                  _Item(
                    label: LocaleKeys.deleteAll_itemSettings.tr(),
                    detail: 'shared_preferences',
                  ),
                  Divider(color: tokens.divider),
                  _Item(
                    label: LocaleKeys.deleteAll_itemLogs.plural(count),
                    detail: '$logDir · ${formatBytes(bytes)}',
                  ),
                  if (session != null) ...[
                    Divider(color: tokens.divider),
                    _Item(
                      label: LocaleKeys.deleteAll_itemSession.tr(),
                      detail: session,
                    ),
                  ],
                ],
              ),
            ),
            if (created.isNotEmpty) ...[
              const SizedBox(height: 10),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _removeProfiles,
                onChanged: (v) => setState(() => _removeProfiles = v!),
                title: Text(LocaleKeys.deleteAll_removeProfiles.tr()),
                subtitle: Text(
                  created.join(', '),
                  style: tokens.mono.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Text(
              LocaleKeys.deleteAll_untouched.tr(),
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
      actions: [
        OutlinedButton(
          // Enter right after opening must not delete.
          autofocus: true,
          onPressed: () => Navigator.of(context).pop(),
          child: Text(LocaleKeys.common_cancel.tr()),
        ),
        FilledButton(
          style: ButtonStyle(
            backgroundColor: WidgetStatePropertyAll(theme.colorScheme.error),
            foregroundColor: WidgetStatePropertyAll(theme.colorScheme.onError),
          ),
          onPressed: () =>
              Navigator.of(context)
                  .pop(_Choice(removeProfiles: _removeProfiles)),
          child: Text(LocaleKeys.deleteAll_confirm.tr()),
        ),
      ],
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({required this.label, required this.detail});

  final String label;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final mono = AppTokens.of(context).mono;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Text(label),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              detail,
              style: mono.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.right,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
