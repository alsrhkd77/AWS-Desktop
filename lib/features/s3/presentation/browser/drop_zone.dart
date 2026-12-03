import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/locale_keys.g.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_theme.dart';

/// The dashed box under the table that says where dropped files go.
class DropZone extends StatelessWidget {
  const DropZone({
    super.key,
    required this.target,
    required this.dragging,
    this.compact = false,
  });

  /// `s3://bucket/prefix`
  final String target;

  /// Files are being dragged over the browser.
  final bool dragging;

  /// A single short line, for windows too low to spare 96px.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = AppTokens.of(context);
    final color = dragging ? theme.colorScheme.secondary : tokens.dashedBorder;
    return CustomPaint(
      painter: _DashedBorder(color: color, width: dragging ? 2 : 1),
      child: Container(
        height: compact ? 48 : 96,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        color: dragging
            ? theme.colorScheme.secondaryContainer.withValues(alpha: 0.4)
            : null,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.upload_outlined,
              size: 18,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text.rich(
                TextSpan(
                  children: _withTarget(
                    dragging
                        ? LocaleKeys.s3_dropHere.tr(args: ['\u0000'])
                        : LocaleKeys.s3_dropHint.tr(args: ['\u0000']),
                    TextSpan(text: target, style: tokens.mono),
                  ),
                ),
                style: theme.textTheme.bodySmall,
                textAlign: TextAlign.center,
                maxLines: compact ? 1 : 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Splits a translated sentence at its placeholder so the target can be
  /// set in the mono font.
  static List<InlineSpan> _withTarget(String sentence, InlineSpan target) {
    final i = sentence.indexOf('\u0000');
    if (i < 0) return [TextSpan(text: sentence)];
    return [
      TextSpan(text: sentence.substring(0, i)),
      target,
      TextSpan(text: sentence.substring(i + 1)),
    ];
  }
}

class _DashedBorder extends CustomPainter {
  const _DashedBorder({required this.color, required this.width});

  final Color color;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = width
      ..style = PaintingStyle.stroke;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          const Radius.circular(AppTheme.cardRadius),
        ),
      );
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 10) {
        canvas.drawPath(metric.extractPath(d, d + 5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) =>
      old.color != color || old.width != width;
}
