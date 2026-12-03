import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/aws_cli/aws_cli_locator.dart';
import '../../../core/aws_cli/cli_status_cubit.dart';
import '../../../core/l10n/locale_keys.g.dart';
import '../../../core/platform/app_environment.dart';
import '../../../core/routing/app_routes.dart';
import '../../../core/settings/app_settings.dart';
import '../../../core/settings/settings_cubit.dart';
import '../../../core/widgets/app_dropdown.dart';
import '../../../core/widgets/page_header.dart';
import '../../../core/widgets/settings_section.dart';
import '../../../core/widgets/log_export_dialog.dart';
import 'delete_all_data_dialog.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsCubit>().state;
    final cubit = context.read<SettingsCubit>();
    final environment = context.read<AppEnvironment>();
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(title: Text(LocaleKeys.settings_title.tr())),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 28),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SettingsSection(
                      title: LocaleKeys.settings_general.tr(),
                      rows: [
                        SettingsRow(
                          title: LocaleKeys.settings_theme.tr(),
                          description: LocaleKeys.settings_themeDesc.tr(),
                          trailing: SegmentedButton<ThemeMode>(
                            showSelectedIcon: false,
                            segments: [
                              ButtonSegment(
                                value: ThemeMode.system,
                                label: Text(
                                  LocaleKeys.settings_themeSystem.tr(),
                                ),
                              ),
                              ButtonSegment(
                                value: ThemeMode.light,
                                label: Text(
                                  LocaleKeys.settings_themeLight.tr(),
                                ),
                              ),
                              ButtonSegment(
                                value: ThemeMode.dark,
                                label: Text(LocaleKeys.settings_themeDark.tr()),
                              ),
                            ],
                            selected: {settings.themeMode},
                            onSelectionChanged: (s) =>
                                cubit.setThemeMode(s.first),
                          ),
                        ),
                        SettingsRow(
                          title: LocaleKeys.settings_language.tr(),
                          description: LocaleKeys.settings_languageDesc.tr(),
                          trailing: SegmentedButton<AppLanguage>(
                            showSelectedIcon: false,
                            segments: [
                              ButtonSegment(
                                value: AppLanguage.system,
                                label: Text(
                                  LocaleKeys.settings_languageSystem.tr(),
                                ),
                              ),
                              const ButtonSegment(
                                value: AppLanguage.english,
                                label: Text('English'),
                              ),
                              const ButtonSegment(
                                value: AppLanguage.korean,
                                label: Text('한국어'),
                              ),
                            ],
                            selected: {settings.language},
                            onSelectionChanged: (s) async {
                              final language = s.first;
                              await cubit.setLanguage(language);
                              if (!context.mounted) return;
                              await context.setLocale(
                                language.resolve(context.deviceLocale),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 28),
                    SettingsSection(
                      title: LocaleKeys.settings_cliSection.tr(),
                      rows: [
                        const _CliRow(),
                        SettingsRow(
                          title: LocaleKeys.settings_credentialStorage.tr(),
                          description: LocaleKeys.settings_credentialStorageDesc
                              .tr(),
                          trailing: AppDropdown<CredentialStorage>(
                            semanticLabel: LocaleKeys.settings_credentialStorage
                                .tr(),
                            value: settings.credentialStorage,
                            items: CredentialStorage.values,
                            labelOf: (s) => switch (s) {
                              CredentialStorage.memory =>
                                LocaleKeys.settings_storageMemory.tr(),
                              CredentialStorage.file =>
                                LocaleKeys.settings_storageFile.tr(),
                            },
                            onChanged: cubit.setCredentialStorage,
                          ),
                        ),
                        SettingsRow(
                          title: LocaleKeys.settings_sessionDuration.tr(),
                          description: LocaleKeys.settings_sessionDurationDesc
                              .tr(),
                          trailing: AppDropdown<Duration>(
                            semanticLabel: LocaleKeys.settings_sessionDuration
                                .tr(),
                            value: settings.sessionDuration,
                            items: AppSettings.sessionDurations,
                            labelOf: (d) =>
                                LocaleKeys.settings_hours.plural(d.inHours),
                            onChanged: cubit.setSessionDuration,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 28),
                    SettingsSection(
                      title: LocaleKeys.settings_logsData.tr(),
                      rows: [
                        SettingsRow(
                          title: LocaleKeys.settings_logs.tr(),
                          description: LocaleKeys.settings_logsDesc.tr(),
                          trailing: TextButton(
                            onPressed: context.goLogs,
                            child: Text(LocaleKeys.settings_viewLogs.tr()),
                          ),
                        ),
                        SettingsRow(
                          title: LocaleKeys.settings_debugLogging.tr(),
                          description: LocaleKeys.settings_debugLoggingDesc
                              .tr(),
                          trailing: Semantics(
                            label: LocaleKeys.settings_debugLogging.tr(),
                            child: Switch(
                              value: settings.debugLogging,
                              onChanged: cubit.setDebugLogging,
                            ),
                          ),
                        ),
                        SettingsRow(
                          title: LocaleKeys.settings_dataFolder.tr(),
                          description: environment.supportDirectory.path,
                          descriptionMono: true,
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              OutlinedButton(
                                onPressed: () => _openFolder(
                                  context,
                                  environment.supportDirectory,
                                ),
                                child: Text(
                                  LocaleKeys.settings_openFolder.tr(),
                                ),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton(
                                onPressed: () => showExportDialog(context),
                                child: Text(
                                  LocaleKeys.settings_exportLogs.tr(),
                                ),
                              ),
                            ],
                          ),
                        ),
                        SettingsRow(
                          title: LocaleKeys.settings_deleteAll.tr(),
                          description: LocaleKeys.settings_deleteAllDesc.tr(),
                          trailing: TextButton(
                            style: ButtonStyle(
                              foregroundColor: WidgetStatePropertyAll(
                                theme.colorScheme.error,
                              ),
                            ),
                            onPressed: () => showDeleteAllDataDialog(context),
                            child: Text(
                              LocaleKeys.settings_deleteEllipsis.tr(),
                              style: TextStyle(color: theme.colorScheme.error),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Text(
                      LocaleKeys.app_version.tr(args: [environment.appVersion]),
                      style: theme.textTheme.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  static Future<void> _openFolder(BuildContext context, Directory dir) async {
    final opened = await launchUrl(Uri.directory(dir.path));
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(LocaleKeys.settings_openFolderFailed.tr())),
      );
    }
  }
}

class _CliRow extends StatelessWidget {
  const _CliRow();

  Future<void> _changePath(BuildContext context) async {
    final file = await openFile(
      acceptedTypeGroups: [
        if (Platform.isWindows)
          const XTypeGroup(label: 'aws.exe', extensions: ['exe'])
        else
          const XTypeGroup(label: 'aws'),
      ],
    );
    if (file == null || !context.mounted) return;
    await context.read<SettingsCubit>().setCliPath(file.path);
    if (!context.mounted) return;
    await context.read<CliStatusCubit>().check();
  }

  Future<void> _useAuto(BuildContext context) async {
    await context.read<SettingsCubit>().setCliPath(null);
    if (!context.mounted) return;
    await context.read<CliStatusCubit>().check();
  }

  @override
  Widget build(BuildContext context) {
    final status = context.watch<CliStatusCubit>().state;
    final customPath = context.select<SettingsCubit, String?>(
      (c) => c.state.cliPath,
    );
    final description = switch (status.probe) {
      CliReady(:final path, :final version) => '$path · $version',
      CliTooOld(:final path, :final version) => '$path · $version',
      CliBroken(:final path) =>
        '$path · ${LocaleKeys.settings_cliNotFound.tr()}',
      CliMissing() || null => LocaleKeys.settings_cliNotFound.tr(),
    };
    return SettingsRow(
      title: LocaleKeys.settings_cliExecutable.tr(),
      description: description,
      descriptionMono: true,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          OutlinedButton(
            onPressed: status.checking
                ? null
                : context.read<CliStatusCubit>().check,
            child: Text(LocaleKeys.settings_recheck.tr()),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            onPressed: () => _changePath(context),
            child: Text(LocaleKeys.settings_changePath.tr()),
          ),
          if (customPath != null) ...[
            const SizedBox(width: 8),
            OutlinedButton(
              onPressed: () => _useAuto(context),
              child: Text(LocaleKeys.settings_useAutoPath.tr()),
            ),
          ],
        ],
      ),
    );
  }
}
