import 'package:material_ui/material_ui.dart';

import '../theme/app_palette.dart';

enum BadgeTone { neutral, info, warning, error }

/// A small rounded label such as `완료` or `같은 이름 있음`.
class StatusBadge extends StatelessWidget {
  const StatusBadge(this.label, {super.key, this.tone = BadgeTone.neutral});

  final String label;
  final BadgeTone tone;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tokens = AppTokens.of(context);
    final (background, foreground) = switch (tone) {
      BadgeTone.neutral => (tokens.neutralChip, tokens.onNeutralChip),
      BadgeTone.info => (
        scheme.secondaryContainer,
        scheme.onSecondaryContainer,
      ),
      BadgeTone.warning => (tokens.warningContainer, tokens.onWarningContainer),
      BadgeTone.error => (scheme.errorContainer, scheme.onErrorContainer),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.labelSmall!
            .copyWith(color: foreground),
      ),
    );
  }
}
