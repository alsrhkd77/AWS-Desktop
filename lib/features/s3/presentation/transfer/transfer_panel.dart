import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/format/byte_format.dart';
import '../../../../core/l10n/locale_keys.g.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../domain/transfer.dart';
import 'transfer_queue_bloc.dart';

/// The 300px list of uploads and downloads on the right of the S3 screen.
class TransferPanel extends StatelessWidget {
  const TransferPanel({super.key, required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = context.watch<TransferQueueBloc>().state;
    // Newest first, so a new transfer shows up at the top.
    final tasks = state.tasks.reversed.toList();
    return Container(
      width: 300,
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(left: BorderSide(color: theme.colorScheme.outline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    LocaleKeys.transfer_title.tr(),
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                IconButton(
                  tooltip: LocaleKeys.transfer_close.tr(),
                  onPressed: onClose,
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          const Divider(),
          Expanded(
            child: tasks.isEmpty
                ? Center(
                    child: Text(
                      LocaleKeys.transfer_empty.tr(),
                      style: theme.textTheme.bodySmall,
                    ),
                  )
                : ListView.separated(
                    itemCount: tasks.length,
                    separatorBuilder: (_, _) =>
                        Divider(color: AppTokens.of(context).divider),
                    itemBuilder: (context, i) => _TaskTile(task: tasks[i]),
                  ),
          ),
          if (state.hasFinished) ...[
            const Divider(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => context.read<TransferQueueBloc>().add(
                    const TransfersCleared(),
                  ),
                  child: Text(LocaleKeys.transfer_clearFinished.tr()),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TaskTile extends StatelessWidget {
  const _TaskTile({required this.task});

  final TransferTask task;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bloc = context.read<TransferQueueBloc>();
    final request = task.request;
    final progress = task.progress;
    final upload = request.direction == TransferDirection.upload;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                upload ? Icons.upload : Icons.download,
                size: 14,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Tooltip(
                  message: upload ? request.destination : request.source,
                  child: Text(
                    request.label,
                    style: theme.textTheme.labelLarge,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              _StatusLabel(task: task),
            ],
          ),
          if (task.status == TransferStatus.running) ...[
            const SizedBox(height: 8),
            LinearProgressIndicator(value: progress?.fraction),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(
                    _progressText(progress),
                    style: theme.textTheme.bodySmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                TextButton(
                  onPressed: () => bloc.add(TransferCancelled(task.id)),
                  child: Text(LocaleKeys.transfer_cancel.tr()),
                ),
              ],
            ),
          ],
          if (task.status == TransferStatus.queued)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => bloc.add(TransferCancelled(task.id)),
                child: Text(LocaleKeys.transfer_cancel.tr()),
              ),
            ),
          if (task.status
              case TransferStatus.failed || TransferStatus.cancelled)
            Row(
              children: [
                Expanded(
                  child: Text(
                    task.error ?? '',
                    style: theme.textTheme.bodySmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                TextButton(
                  onPressed: () => bloc.add(TransferRetried(task.id)),
                  child: Text(LocaleKeys.transfer_retry.tr()),
                ),
              ],
            ),
        ],
      ),
    );
  }

  static String _progressText(TransferProgress? p) {
    if (p == null) return '';
    final total = '${p.totalIsEstimate ? '~' : ''}${formatBytes(p.bytesTotal)}';
    final speed = p.bytesPerSecond;
    return speed == null
        ? LocaleKeys.transfer_progressNoSpeed.tr(
            args: [formatBytes(p.bytesDone), total],
          )
        : LocaleKeys.transfer_progress.tr(
            args: [formatBytes(p.bytesDone), total, formatBytes(speed)],
          );
  }
}

class _StatusLabel extends StatelessWidget {
  const _StatusLabel({required this.task});

  final TransferTask task;

  @override
  Widget build(BuildContext context) => switch (task.status) {
    TransferStatus.running => Text(
      '${((task.progress?.fraction ?? 0) * 100).round()}%',
      style: Theme.of(context).textTheme.bodySmall,
    ),
    TransferStatus.queued => StatusBadge(LocaleKeys.transfer_queued.tr()),
    TransferStatus.succeeded when task.error == 'SomeSkipped' => StatusBadge(
      LocaleKeys.transfer_someSkipped.tr(),
      tone: BadgeTone.warning,
    ),
    TransferStatus.succeeded => StatusBadge(
      LocaleKeys.transfer_done.tr(),
      tone: BadgeTone.info,
    ),
    TransferStatus.failed => StatusBadge(
      LocaleKeys.transfer_failed.tr(),
      tone: BadgeTone.error,
    ),
    TransferStatus.cancelled => StatusBadge(LocaleKeys.transfer_cancelled.tr()),
  };
}
