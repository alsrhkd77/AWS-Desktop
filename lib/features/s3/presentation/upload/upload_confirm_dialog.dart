import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/format/byte_format.dart';
import '../../../../core/l10n/locale_keys.g.dart';
import '../../../../core/session/session_bloc.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../domain/s3_location.dart';
import '../../domain/transfer.dart';
import '../../domain/upload_plan.dart';

/// Asks before uploading: what goes where, what already exists, and
/// whether to skip or overwrite it. Returns the transfers to start.
Future<List<TransferRequest>?> showUploadConfirmDialog(
  BuildContext context, {
  required S3Location location,
  required Future<UploadPlan> plan,
}) => showDialog<List<TransferRequest>>(
  context: context,
  builder: (_) => _UploadConfirmDialog(location: location, plan: plan),
);

class _UploadConfirmDialog extends StatefulWidget {
  const _UploadConfirmDialog({required this.location, required this.plan});

  final S3Location location;
  final Future<UploadPlan> plan;

  @override
  State<_UploadConfirmDialog> createState() => _UploadConfirmDialogState();
}

class _UploadConfirmDialogState extends State<_UploadConfirmDialog> {
  ConflictPolicy _policy = ConflictPolicy.skip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = AppTokens.of(context);
    final profile = context.select<SessionBloc, String?>(
      (b) => b.state.session?.profile,
    );
    return FutureBuilder<UploadPlan>(
      future: widget.plan,
      builder: (context, snapshot) {
        final plan = snapshot.data;
        final count = plan?.uploadCount(_policy) ?? 0;
        return AlertDialog(
          title: Text(LocaleKeys.upload_title.tr()),
          content: SizedBox(
            width: 560,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: '${LocaleKeys.upload_target.tr()}  '),
                      TextSpan(text: widget.location.uri, style: tokens.mono),
                      if (profile != null) TextSpan(text: '  ·  $profile'),
                    ],
                  ),
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                switch (snapshot) {
                  AsyncSnapshot(hasError: true) => Text(
                    LocaleKeys.upload_failed.tr(),
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                  AsyncSnapshot(data: final plan?) when plan.fileCount == 0 =>
                    Text(LocaleKeys.upload_nothing.tr()),
                  AsyncSnapshot(data: final plan?) => _PlanBody(
                    plan: plan,
                    policy: _policy,
                    onPolicy: (p) => setState(() => _policy = p),
                  ),
                  _ => Row(
                    children: [
                      const SizedBox.square(
                        dimension: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 8),
                      Text(LocaleKeys.upload_checking.tr()),
                    ],
                  ),
                },
              ],
            ),
          ),
          actions: [
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(LocaleKeys.common_cancel.tr()),
            ),
            FilledButton(
              // Takes focus once the check is done, so Enter uploads. The key
              // makes a new button then; autofocus only acts on insertion.
              key: ValueKey(plan != null),
              autofocus: plan != null,
              onPressed: plan == null || count == 0
                  ? null
                  : () => Navigator.of(context).pop(plan.requests(_policy)),
              child: Text(LocaleKeys.upload_confirm.plural(count)),
            ),
          ],
        );
      },
    );
  }
}

class _PlanBody extends StatelessWidget {
  const _PlanBody({
    required this.plan,
    required this.policy,
    required this.onPolicy,
  });

  final UploadPlan plan;
  final ConflictPolicy policy;
  final ValueChanged<ConflictPolicy> onPolicy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = AppTokens.of(context);
    final conflicts = plan.conflictCount;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(color: theme.colorScheme.outline),
            borderRadius: BorderRadius.circular(AppTheme.controlRadius),
          ),
          child: Column(
            children: [
              _TableRow(
                header: true,
                item: Text(
                  LocaleKeys.upload_colItem.tr(),
                  style: theme.textTheme.labelMedium,
                ),
                size: Text(
                  LocaleKeys.upload_colSize.tr(),
                  style: theme.textTheme.labelMedium,
                  textAlign: TextAlign.right,
                ),
                status: Text(
                  LocaleKeys.upload_colStatus.tr(),
                  style: theme.textTheme.labelMedium,
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 220),
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final item in plan.items)
                      _TableRow(
                        item: _ItemLabel(item: item),
                        size: Text(
                          formatBytes(item.bytes),
                          style: theme.textTheme.bodySmall,
                          textAlign: TextAlign.right,
                        ),
                        status: Align(
                          alignment: Alignment.centerLeft,
                          child: _ItemStatus(item: item),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Text(
              LocaleKeys.upload_summary.plural(
                plan.fileCount,
                name: 'n',
                namedArgs: {'size': formatBytes(plan.bytes)},
              ),
              style: theme.textTheme.bodySmall,
            ),
            if (conflicts > 0) ...[
              const SizedBox(width: 8),
              Text(
                '· ${LocaleKeys.upload_conflicts.tr(args: ['$conflicts'])}',
                style: theme.textTheme.bodySmall!.copyWith(
                  color: tokens.onWarningContainer,
                ),
              ),
            ],
          ],
        ),
        if (conflicts > 0) ...[
          const SizedBox(height: 14),
          Text(
            LocaleKeys.upload_whenConflict.tr(),
            style: theme.textTheme.labelLarge,
          ),
          const SizedBox(height: 4),
          RadioGroup<ConflictPolicy>(
            groupValue: policy,
            onChanged: (p) => onPolicy(p!),
            child: Column(
              children: [
                _PolicyOption(
                  value: ConflictPolicy.skip,
                  label: LocaleKeys.upload_skip.tr(),
                  detail: LocaleKeys.upload_skipDesc.tr(),
                ),
                _PolicyOption(
                  value: ConflictPolicy.overwrite,
                  label: LocaleKeys.upload_overwrite.tr(),
                  detail: LocaleKeys.upload_overwriteDesc.tr(),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: tokens.warningContainer,
            borderRadius: BorderRadius.circular(AppTheme.controlRadius),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.warning_amber_rounded,
                size: 16,
                color: tokens.onWarningContainer,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  LocaleKeys.upload_warning.tr(),
                  style: theme.textTheme.bodySmall!.copyWith(
                    color: tokens.onWarningContainer,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TableRow extends StatelessWidget {
  const _TableRow({
    required this.item,
    required this.size,
    required this.status,
    this.header = false,
  });

  final Widget item;
  final Widget size;
  final Widget status;
  final bool header;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: header ? theme.colorScheme.surfaceContainerLow : null,
        border: Border(
          bottom: BorderSide(color: AppTokens.of(context).divider),
        ),
      ),
      child: Row(
        children: [
          Expanded(child: item),
          const SizedBox(width: 12),
          SizedBox(width: 80, child: size),
          const SizedBox(width: 16),
          SizedBox(width: 120, child: status),
        ],
      ),
    );
  }
}

class _ItemLabel extends StatelessWidget {
  const _ItemLabel({required this.item});

  final UploadItem item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final folder = item is UploadFolder;
    return Row(
      children: [
        Icon(
          folder ? Icons.folder_outlined : Icons.insert_drive_file_outlined,
          size: 16,
          color: theme.colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            folder ? '${item.name}/' : item.name,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (folder) ...[
          const SizedBox(width: 6),
          Text(
            LocaleKeys.upload_folderFiles.plural(item.fileCount),
            style: theme.textTheme.bodySmall,
          ),
        ],
      ],
    );
  }
}

class _ItemStatus extends StatelessWidget {
  const _ItemStatus({required this.item});

  final UploadItem item;

  @override
  Widget build(BuildContext context) => switch (item) {
    UploadFile(exists: true) => StatusBadge(
      LocaleKeys.upload_exists.tr(),
      tone: BadgeTone.warning,
    ),
    UploadFolder(:final conflictCount) when conflictCount > 0 => StatusBadge(
      LocaleKeys.upload_overlap.plural(conflictCount),
      tone: BadgeTone.warning,
    ),
    _ => StatusBadge(LocaleKeys.upload_new.tr(), tone: BadgeTone.info),
  };
}

class _PolicyOption extends StatelessWidget {
  const _PolicyOption({
    required this.value,
    required this.label,
    required this.detail,
  });

  final ConflictPolicy value;
  final String label;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: () =>
          RadioGroup.maybeOf<ConflictPolicy>(context)?.onChanged(value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            Radio<ConflictPolicy>(value: value),
            const SizedBox(width: 4),
            Text(label),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                detail,
                style: theme.textTheme.bodySmall,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
