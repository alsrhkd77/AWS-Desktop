import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/locale_keys.g.dart';
import '../theme/app_palette.dart';
import '../theme/app_theme.dart';

/// A command in a code block with a copy button.
class CopyableCommand extends StatelessWidget {
  const CopyableCommand(this.command, {super.key});

  final String command;

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: command));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(LocaleKeys.common_copied.tr())));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(AppTheme.controlRadius),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: SelectableText(command, style: AppTokens.of(context).mono),
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton.icon(
            onPressed: () => _copy(context),
            icon: const Icon(Icons.content_copy_outlined, size: 14),
            label: Text(LocaleKeys.common_copy.tr()),
            style: const ButtonStyle(
              minimumSize: WidgetStatePropertyAll(Size(0, 26)),
              padding: WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: 10),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
