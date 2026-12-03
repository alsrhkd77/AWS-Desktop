import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/locale_keys.g.dart';
import '../../domain/s3_location.dart';

/// `S3 / bucket / folder / sub /` in the page header. Every part but the
/// last opens that level; long paths scroll so the end stays visible.
class S3Breadcrumbs extends StatelessWidget {
  const S3Breadcrumbs({
    super.key,
    required this.location,
    required this.onRoot,
    required this.onOpen,
  });

  final S3Location? location;
  final VoidCallback onRoot;
  final ValueChanged<S3Location> onOpen;

  @override
  Widget build(BuildContext context) {
    final location = this.location;
    final parts = <(String, VoidCallback?)>[
      (LocaleKeys.s3_title.tr(), location == null ? null : onRoot),
      if (location != null) ...[
        (
          location.bucket,
          location.prefix.isEmpty ? null : () => onOpen(location.ancestor(0)),
        ),
        for (final (i, s) in location.segments.indexed)
          (
            s,
            i == location.segments.length - 1
                ? null
                : () => onOpen(location.ancestor(i + 1)),
          ),
      ],
    ];
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        reverse: true,
        child: ConstrainedBox(
          // Short paths stay on the left; long ones scroll to show the end.
          constraints: BoxConstraints(minWidth: constraints.maxWidth),
          child: Row(
            children: [
              for (final (i, (label, onTap)) in parts.indexed) ...[
                if (i > 0) const _Slash(),
                _Crumb(label: label, onTap: onTap),
              ],
              if (location != null) const _Slash(),
            ],
          ),
        ),
      ),
    );
  }
}

class _Crumb extends StatelessWidget {
  const _Crumb({required this.label, this.onTap});

  final String label;

  /// Null for the current level.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (onTap == null) return Text(label, style: theme.textTheme.titleSmall);
    final style = theme.textTheme.bodyMedium!.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return TextButton(
      style: ButtonStyle(
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 2),
        ),
        textStyle: WidgetStatePropertyAll(style),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.hovered)
              ? theme.colorScheme.onSurface
              : theme.colorScheme.onSurfaceVariant,
        ),
      ),
      onPressed: onTap,
      child: Text(label),
    );
  }
}

class _Slash extends StatelessWidget {
  const _Slash();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: Text(
      '/',
      style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
    ),
  );
}
