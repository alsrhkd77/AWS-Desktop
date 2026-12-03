import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/locale_keys.g.dart';
import '../../../../core/theme/app_palette.dart';
import '../../domain/s3_entry.dart';

/// Asks before deleting [entries]. True when confirmed.
Future<bool> showDeleteDialog(
  BuildContext context,
  List<S3Entry> entries,
) async {
  final theme = Theme.of(context);
  final tokens = AppTokens.of(context);
  final folders = entries.whereType<S3Folder>().length;
  const shown = 5;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(LocaleKeys.s3_deleteTitle.plural(entries.length)),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              LocaleKeys.s3_deleteDesc.tr(),
              style: theme.textTheme.bodyMedium!.copyWith(
                color: tokens.secondaryText,
              ),
            ),
            if (folders > 0) ...[
              const SizedBox(height: 8),
              Text(
                LocaleKeys.s3_deleteFolders.plural(folders),
                style: theme.textTheme.bodyMedium!.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
            const SizedBox(height: 12),
            for (final e in entries.take(shown))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Text(
                  e is S3Folder ? '${e.name}/' : e.name,
                  style: tokens.mono,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            if (entries.length > shown)
              Text('… +${entries.length - shown}', style: tokens.mono),
          ],
        ),
      ),
      actions: [
        OutlinedButton(
          // Enter right after opening must not delete.
          autofocus: true,
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(LocaleKeys.common_cancel.tr()),
        ),
        FilledButton(
          style: ButtonStyle(
            backgroundColor: WidgetStatePropertyAll(theme.colorScheme.error),
            foregroundColor: WidgetStatePropertyAll(theme.colorScheme.onError),
          ),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(LocaleKeys.s3_deleteConfirm.tr()),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}
