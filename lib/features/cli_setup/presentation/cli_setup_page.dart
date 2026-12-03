import 'dart:ffi' show Abi;
import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/routing/app_routes.dart';
import '../../../core/aws_cli/aws_cli_locator.dart';
import '../../../core/aws_cli/cli_status_cubit.dart';
import '../../../core/l10n/locale_keys.g.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_logo.dart';
import '../../../core/widgets/copyable_command.dart';
import '../../../core/settings/settings_cubit.dart';

enum _Os { windows, macos, linux }

/// Shown instead of login while no usable AWS CLI v2 is found.
class CliSetupPage extends StatefulWidget {
  const CliSetupPage({super.key});

  static final installGuide = Uri.parse(
    'https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html',
  );

  @override
  State<CliSetupPage> createState() => _CliSetupPageState();
}

class _CliSetupPageState extends State<CliSetupPage> {
  late _Os _os = Platform.isWindows
      ? _Os.windows
      : Platform.isMacOS
      ? _Os.macos
      : _Os.linux;

  Future<void> _chooseExecutable() async {
    final file = await openFile(
      acceptedTypeGroups: [
        if (Platform.isWindows)
          const XTypeGroup(label: 'aws.exe', extensions: ['exe'])
        else
          const XTypeGroup(label: 'aws'),
      ],
    );
    if (file == null || !mounted) return;
    await context.read<SettingsCubit>().setCliPath(file.path);
    if (!mounted) return;
    await context.read<CliStatusCubit>().check();
  }

  static String _installCommand(_Os os) => switch (os) {
    _Os.windows => 'msiexec.exe /i https://awscli.amazonaws.com/AWSCLIV2.msi',
    _Os.macos =>
      'curl "https://awscli.amazonaws.com/AWSCLIV2.pkg" -o "AWSCLIV2.pkg"\n'
          'sudo installer -pkg AWSCLIV2.pkg -target /',
    _Os.linux =>
      'curl "https://awscli.amazonaws.com/awscli-exe-linux-'
          '${Abi.current() == Abi.linuxArm64 ? 'aarch64' : 'x86_64'}.zip" '
          '-o "awscliv2.zip"\n'
          'unzip awscliv2.zip\n'
          'sudo ./aws/install',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = context.watch<CliStatusCubit>().state;
    final probe = status.probe;
    final (title, description) = switch (probe) {
      CliTooOld(:final version) => (
        LocaleKeys.cliSetup_titleTooOld.tr(),
        LocaleKeys.cliSetup_descTooOld.tr(args: [version]),
      ),
      CliBroken() => (
        LocaleKeys.cliSetup_titleBroken.tr(),
        LocaleKeys.cliSetup_descBroken.tr(),
      ),
      _ => (
        LocaleKeys.cliSetup_titleMissing.tr(),
        LocaleKeys.cliSetup_descMissing.tr(),
      ),
    };

    return Scaffold(
      backgroundColor: theme.colorScheme.surfaceContainerLow,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const AppLogo(),
                    const SizedBox(width: 10),
                    Text(
                      LocaleKeys.app_name.tr(),
                      style: theme.textTheme.titleLarge,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(28, 24, 28, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(title, style: theme.textTheme.titleLarge),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          description,
                          style: theme.textTheme.bodyMedium!.copyWith(
                            color: AppTokens.of(context).secondaryText,
                            height: 1.6,
                          ),
                        ),
                        if (probe != null) ...[
                          const SizedBox(height: 18),
                          _Searched(probe),
                        ],
                        const SizedBox(height: 18),
                        _InstallSteps(
                          os: _os,
                          onOsChanged: (os) => setState(() => _os = os),
                          command: _installCommand(_os),
                        ),
                        const SizedBox(height: 16),
                        const Divider(),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            FilledButton.icon(
                              onPressed: status.checking
                                  ? null
                                  : context.read<CliStatusCubit>().check,
                              icon: status.checking
                                  ? const SizedBox.square(
                                      dimension: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.refresh, size: 16),
                              label: Text(LocaleKeys.cliSetup_recheck.tr()),
                              style: const ButtonStyle(
                                minimumSize: WidgetStatePropertyAll(
                                  Size(0, 36),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton.icon(
                              onPressed: _chooseExecutable,
                              icon: const Icon(
                                Icons.folder_open_outlined,
                                size: 16,
                              ),
                              label: Text(LocaleKeys.cliSetup_chooseFile.tr()),
                              style: const ButtonStyle(
                                minimumSize: WidgetStatePropertyAll(
                                  Size(0, 36),
                                ),
                              ),
                            ),
                            const Spacer(),
                            TextButton(
                              onPressed: context.goSettings,
                              child: Text(LocaleKeys.cliSetup_settings.tr()),
                            ),
                            Text(' · ', style: theme.textTheme.bodySmall),
                            TextButton(
                              onPressed: context.goLogs,
                              child: Text(LocaleKeys.cliSetup_viewLogs.tr()),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                _StatusLine(status),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Searched extends StatelessWidget {
  const _Searched(this.probe);

  final CliProbe probe;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = AppTokens.of(context);
    final rows = switch (probe) {
      CliMissing(:final searched) => [
        for (final s in searched)
          (
            s == AwsCliLocator.pathLabel
                ? LocaleKeys.cliSetup_pathEntry.tr()
                : s,
            LocaleKeys.cliSetup_notFound.tr(),
          ),
      ],
      CliTooOld(:final path, :final version) => [(path, version)],
      CliBroken(:final path, :final message) => [(path, message)],
      CliReady(:final path, :final version) => [(path, version)],
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          LocaleKeys.cliSetup_searched.tr(),
          style: theme.textTheme.bodySmall!.copyWith(
            color: tokens.secondaryText,
          ),
        ),
        const SizedBox(height: 6),
        DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(color: theme.colorScheme.outline),
            borderRadius: BorderRadius.circular(AppTheme.controlRadius),
          ),
          child: Column(
            children: [
              for (final (i, (location, result)) in rows.indexed)
                Container(
                  constraints: const BoxConstraints(minHeight: 32),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    border: i == 0
                        ? null
                        : Border(top: BorderSide(color: tokens.divider)),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.close,
                        size: 14,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: SelectableText(location, style: tokens.mono),
                      ),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Text(
                          result,
                          style: tokens.mono.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.right,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _InstallSteps extends StatelessWidget {
  const _InstallSteps({
    required this.os,
    required this.onOsChanged,
    required this.command,
  });

  final _Os os;
  final ValueChanged<_Os> onOsChanged;
  final String command;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = AppTokens.of(context);
    final step = switch (os) {
      _Os.windows => LocaleKeys.cliSetup_stepWindows,
      _Os.macos => LocaleKeys.cliSetup_stepMacos,
      _Os.linux => LocaleKeys.cliSetup_stepLinux,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                LocaleKeys.cliSetup_installHow.tr(),
                style: theme.textTheme.bodySmall!.copyWith(
                  color: tokens.secondaryText,
                ),
              ),
            ),
            SegmentedButton<_Os>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: _Os.windows,
                  label: Text(LocaleKeys.cliSetup_osWindows.tr()),
                ),
                ButtonSegment(
                  value: _Os.macos,
                  label: Text(LocaleKeys.cliSetup_osMacos.tr()),
                ),
                ButtonSegment(
                  value: _Os.linux,
                  label: Text(LocaleKeys.cliSetup_osLinux.tr()),
                ),
              ],
              selected: {os},
              onSelectionChanged: (s) => onOsChanged(s.first),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _Step(number: 1, text: step.tr(), child: CopyableCommand(command)),
        const SizedBox(height: 10),
        _Step(number: 2, text: LocaleKeys.cliSetup_stepCheck.tr()),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => launchUrl(CliSetupPage.installGuide),
            icon: const Icon(Icons.open_in_new, size: 12),
            label: Text(LocaleKeys.cliSetup_openDocs.tr()),
          ),
        ),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.number, required this.text, this.child});

  final int number;
  final String text;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 18, child: Text('$number.')),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(text, style: const TextStyle(height: 1.5)),
              if (child != null) ...[const SizedBox(height: 6), child!],
            ],
          ),
        ),
      ],
    );
  }
}

class _StatusLine extends StatelessWidget {
  const _StatusLine(this.status);

  final CliStatus status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final checkedAt = status.checkedAt;
    final time = checkedAt == null
        ? '-'
        : DateFormat.Hm(context.locale.toLanguageTag()).format(checkedAt);
    final text = switch (status.probe) {
      CliTooOld(:final version) => LocaleKeys.cliSetup_statusTooOld.tr(
        args: [version],
      ),
      CliBroken(:final path) => LocaleKeys.cliSetup_statusBroken.tr(
        args: [path],
      ),
      _ => LocaleKeys.cliSetup_statusMissing.tr(args: [time]),
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: theme.colorScheme.error,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        Text(text, style: theme.textTheme.bodySmall),
      ],
    );
  }
}
