import 'dart:convert';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/locale_keys.g.dart';
import '../../../core/logging/log_entry.dart';
import '../../../core/logging/log_exporter.dart';
import '../../../core/logging/log_reader.dart';
import '../../../core/routing/app_routes.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/widgets/app_dropdown.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/log_export_dialog.dart';
import '../../../core/widgets/page_header.dart';
import 'logs_cubit.dart';

class LogsPage extends StatelessWidget {
  const LogsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => LogsCubit(context.read<LogReader>())..load(),
      child: const _LogsView(),
    );
  }
}

class _LogsView extends StatelessWidget {
  const _LogsView();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = context.watch<LogsCubit>().state;
    final visible = state.visible;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: Row(
            children: [
              IconButton(
                tooltip: LocaleKeys.common_back.tr(),
                onPressed: context.goSettings,
                icon: const Icon(Icons.arrow_back),
              ),
              const SizedBox(width: 6),
              TextButton(
                onPressed: context.goSettings,
                child: Text(LocaleKeys.settings_title.tr()),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text('/', style: theme.textTheme.bodySmall),
              ),
              Text(LocaleKeys.logs_title.tr()),
            ],
          ),
        ),
        const _Toolbar(),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: switch (state.status) {
                  LogsStatus.loading => const Center(
                    child: SizedBox(
                      width: 160,
                      child: LinearProgressIndicator(),
                    ),
                  ),
                  LogsStatus.failed => EmptyState(
                    icon: Icons.error_outline,
                    message: LocaleKeys.logs_loadFailed.tr(),
                  ),
                  LogsStatus.ready when visible.isEmpty => EmptyState(
                    icon: Icons.notes,
                    message: LocaleKeys.logs_empty.tr(),
                  ),
                  LogsStatus.ready => _Table(
                    entries: visible,
                    selected: state.selected,
                  ),
                },
              ),
              if (state.selected case final selected?) _Detail(selected),
            ],
          ),
        ),
      ],
    );
  }
}

class _Toolbar extends StatelessWidget {
  const _Toolbar();

  static const _categories = ['cli', 'auth', 's3', 'app', 'ui'];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cubit = context.read<LogsCubit>();
    final state = context.watch<LogsCubit>().state;
    final label = theme.textTheme.bodySmall;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: theme.colorScheme.outline)),
      ),
      child: Wrap(
        spacing: 10,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SegmentedButton<String?>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                value: null,
                label: Text(LocaleKeys.logs_categoryAll.tr()),
              ),
              for (final c in _categories)
                ButtonSegment(value: c, label: Text(c)),
            ],
            selected: {state.category},
            onSelectionChanged: (s) => cubit.setCategory(s.first),
          ),
          Text(LocaleKeys.logs_level.tr(), style: label),
          AppDropdown<LogLevel>(
            semanticLabel: LocaleKeys.logs_level.tr(),
            value: state.minLevel,
            items: LogLevel.values,
            labelOf: (l) => switch (l) {
              LogLevel.debug => LocaleKeys.logs_levelDebug.tr(),
              LogLevel.info => LocaleKeys.logs_levelInfo.tr(),
              LogLevel.warning => LocaleKeys.logs_levelWarning.tr(),
              LogLevel.error => LocaleKeys.logs_levelError.tr(),
            },
            onChanged: cubit.setMinLevel,
          ),
          Text(LocaleKeys.logs_period.tr(), style: label),
          AppDropdown<LogPeriod>(
            semanticLabel: LocaleKeys.logs_period.tr(),
            value: state.period,
            items: LogPeriod.values,
            labelOf: (p) => switch (p) {
              LogPeriod.today => LocaleKeys.logs_periodToday.tr(),
              LogPeriod.week => LocaleKeys.logs_periodWeek.tr(),
              LogPeriod.all => LocaleKeys.logs_periodAll.tr(),
            },
            onChanged: cubit.setPeriod,
          ),
          SizedBox(
            width: 240,
            child: TextField(
              onChanged: cubit.setQuery,
              decoration: InputDecoration(
                hintText: LocaleKeys.logs_search.tr(),
                prefixIcon: const Icon(Icons.search, size: 16),
                prefixIconConstraints: const BoxConstraints(minWidth: 32),
              ),
            ),
          ),
          IconButton(
            tooltip: LocaleKeys.logs_refresh.tr(),
            onPressed: cubit.load,
            icon: const Icon(Icons.refresh),
          ),
          OutlinedButton.icon(
            onPressed: () => showExportDialog(context),
            icon: const Icon(Icons.download_outlined, size: 16),
            label: Text(LocaleKeys.logs_export.tr()),
          ),
        ],
      ),
    );
  }
}

class _Table extends StatelessWidget {
  const _Table({required this.entries, required this.selected});

  final List<LogEntry> entries;
  final LogEntry? selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = AppTokens.of(context);
    final header = theme.textTheme.bodySmall;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerLow,
            border: Border(
              bottom: BorderSide(color: theme.colorScheme.outline),
            ),
          ),
          child: _Columns(
            time: Text(LocaleKeys.logs_colTime.tr(), style: header),
            level: Text(LocaleKeys.logs_colLevel.tr(), style: header),
            category: Text(LocaleKeys.logs_colCategory.tr(), style: header),
            message: Text(LocaleKeys.logs_colMessage.tr(), style: header),
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: entries.length,
            itemExtent: 32,
            itemBuilder: (context, i) {
              final e = entries[i];
              return _Row(
                entry: e,
                selected: identical(e, selected) || e == selected,
                divider: tokens.divider,
              );
            },
          ),
        ),
      ],
    );
  }
}

class _Columns extends StatelessWidget {
  const _Columns({
    required this.time,
    required this.level,
    required this.category,
    required this.message,
  });

  final Widget time;
  final Widget level;
  final Widget category;
  final Widget message;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox(width: 112, child: time),
      SizedBox(width: 64, child: level),
      SizedBox(width: 52, child: category),
      Expanded(child: message),
    ],
  );
}

Color levelColor(BuildContext context, LogLevel level) {
  final scheme = Theme.of(context).colorScheme;
  return switch (level) {
    LogLevel.error => scheme.error,
    LogLevel.warning => AppTokens.of(context).onWarningContainer,
    LogLevel.info => scheme.onSurface,
    LogLevel.debug => scheme.onSurfaceVariant,
  };
}

class _Row extends StatelessWidget {
  const _Row({
    required this.entry,
    required this.selected,
    required this.divider,
  });

  final LogEntry entry;
  final bool selected;
  final Color divider;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    final mono = tokens.mono;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final summary = entry.fields['command'] is String
        ? '${entry.message} · ${entry.fields['command']}'
        : entry.message;
    return Material(
      color: selected ? tokens.rowSelected : Colors.transparent,
      child: InkWell(
        hoverColor: tokens.rowHover,
        onTap: () => context.read<LogsCubit>().select(selected ? null : entry),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: divider)),
          ),
          child: _Columns(
            time: Text(
              DateFormat('HH:mm:ss.SSS').format(entry.time),
              style: mono.copyWith(color: muted),
            ),
            level: Text(
              entry.level.label,
              style: mono.copyWith(
                color: levelColor(context, entry.level),
                fontWeight: entry.level.index >= LogLevel.warning.index
                    ? FontWeight.w600
                    : null,
              ),
            ),
            category: Text(entry.category, style: mono.copyWith(color: muted)),
            message: Text(
              summary,
              style: mono,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ),
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail(this.entry);

  final LogEntry entry;

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: LogExporter.formatLine(entry)));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(LocaleKeys.common_copied.tr())));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = AppTokens.of(context);
    final muted = theme.textTheme.bodySmall;
    final rows = <(String, String)>[
      (
        LocaleKeys.logs_detailTime.tr(),
        DateFormat('yyyy-MM-dd HH:mm:ss.SSS').format(entry.time),
      ),
      for (final f in entry.fields.entries)
        (f.key, f.value is String ? f.value! as String : jsonEncode(f.value)),
    ];
    return Semantics(
      container: true,
      label: LocaleKeys.logs_detail.tr(),
      child: Container(
        width: 340,
        decoration: BoxDecoration(
          border: Border(left: BorderSide(color: theme.colorScheme.outline)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 44,
              padding: const EdgeInsets.only(left: 16, right: 8),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: theme.colorScheme.outline),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${entry.level.label} · ${entry.category}',
                      style: theme.textTheme.labelMedium!.copyWith(
                        color: levelColor(context, entry.level),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: LocaleKeys.common_copy.tr(),
                    onPressed: () => _copy(context),
                    icon: const Icon(Icons.content_copy_outlined),
                  ),
                  IconButton(
                    tooltip: LocaleKeys.common_close.tr(),
                    onPressed: () => context.read<LogsCubit>().select(null),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SelectableText(
                      entry.message,
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: 14),
                    for (final (key, value) in rows)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(width: 84, child: Text(key, style: muted)),
                            Expanded(
                              child: SelectableText(value, style: tokens.mono),
                            ),
                          ],
                        ),
                      ),
                    if (entry.error != null)
                      _Block(LocaleKeys.logs_detailError.tr(), entry.error!),
                    if (entry.stackTrace != null)
                      _Block(
                        LocaleKeys.logs_detailStack.tr(),
                        entry.stackTrace!,
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Block extends StatelessWidget {
  const _Block(this.title, this.text);

  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: theme.textTheme.bodySmall),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(6),
            ),
            child: SelectableText(text, style: AppTokens.of(context).mono),
          ),
        ],
      ),
    );
  }
}
