import 'package:easy_localization/easy_localization.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../aws_cli/cli_status_cubit.dart';
import '../l10n/locale_keys.g.dart';
import '../logging/log_entry.dart';
import '../logging/log_exporter.dart';
import '../platform/app_environment.dart';
import '../settings/settings_cubit.dart';
import '../theme/app_palette.dart';

/// Asks whether to mask identifiers, then saves the logs to a chosen file.
Future<void> showExportDialog(BuildContext context) =>
    showDialog<void>(context: context, builder: (_) => const _ExportDialog());

class _ExportDialog extends StatefulWidget {
  const _ExportDialog();

  @override
  State<_ExportDialog> createState() => _ExportDialogState();
}

class _ExportDialogState extends State<_ExportDialog> {
  bool _mask = false;
  bool _saving = false;

  DiagnosticInfo _diagnostics() {
    final env = context.read<AppEnvironment>();
    final cli = context.read<CliStatusCubit>().state.ready;
    final settings = context.read<SettingsCubit>().state;
    return DiagnosticInfo(
      appVersion: env.appVersion,
      os: env.os,
      locale: context.locale.toLanguageTag(),
      cliPath: cli?.path,
      cliVersion: cli?.version,
      credentialStorage: settings.credentialStorage.name,
      debugLogging: settings.debugLogging,
      previousRunCrashed: env.previousRunCrashed,
    );
  }

  Future<void> _save() async {
    final now = DateTime.now();
    final stamp =
        '${now.year}${_two(now.month)}${_two(now.day)}-${_two(now.hour)}${_two(now.minute)}';
    final location = await getSaveLocation(
      suggestedName: 'aws-desktop-$stamp.log',
      acceptedTypeGroups: const [
        XTypeGroup(label: 'Log', extensions: ['log', 'txt']),
      ],
    );
    if (location == null || !mounted) return;
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      final count = await context.read<LogExporter>().export(
        destination: location.path,
        info: _diagnostics(),
        maskIdentifiers: _mask,
      );
      AppLog.app.infoEvent('logs exported', {
        'entries': count,
        'masked': _mask,
      });
      navigator.pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            LocaleKeys.export_saved.plural(
              count,
              name: 'n',
              namedArgs: {'path': location.path},
            ),
          ),
        ),
      );
    } on Exception catch (e, st) {
      AppLog.app.errorEvent('log export failed', error: e, stackTrace: st);
      if (!mounted) return;
      setState(() => _saving = false);
      messenger.showSnackBar(
        SnackBar(content: Text(LocaleKeys.export_failed.tr())),
      );
    }
  }

  static String _two(int v) => v.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: Text(LocaleKeys.export_title.tr()),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              LocaleKeys.export_desc.tr(),
              style: theme.textTheme.bodyMedium!.copyWith(
                color: AppTokens.of(context).secondaryText,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 16),
            InkWell(
              onTap: () => setState(() => _mask = !_mask),
              child: Row(
                children: [
                  Checkbox(
                    value: _mask,
                    onChanged: (v) => setState(() => _mask = v ?? false),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(LocaleKeys.export_maskIdentifiers.tr())),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(LocaleKeys.common_cancel.tr()),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(LocaleKeys.export_save.tr()),
        ),
      ],
    );
  }
}
