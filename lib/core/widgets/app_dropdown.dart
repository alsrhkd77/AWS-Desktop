import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// A compact bordered dropdown matching the design's select controls.
class AppDropdown<T> extends StatelessWidget {
  const AppDropdown({
    super.key,
    required this.value,
    required this.items,
    required this.labelOf,
    required this.onChanged,
    required this.semanticLabel,
  });

  final T value;
  final List<T> items;
  final String Function(T) labelOf;
  final ValueChanged<T> onChanged;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label: semanticLabel,
      child: Container(
        height: AppTheme.controlHeight,
        padding: const EdgeInsets.only(left: 10, right: 4),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          border: Border.all(color: theme.colorScheme.outline),
          borderRadius: BorderRadius.circular(AppTheme.controlRadius),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<T>(
            value: value,
            isDense: true,
            focusColor: Colors.transparent,
            borderRadius: BorderRadius.circular(AppTheme.controlRadius),
            dropdownColor: theme.colorScheme.surface,
            style: theme.textTheme.bodyMedium,
            icon: const Icon(Icons.expand_more, size: 16),
            items: [
              for (final item in items)
                DropdownMenuItem(value: item, child: Text(labelOf(item))),
            ],
            onChanged: (v) {
              if (v != null) onChanged(v);
            },
          ),
        ),
      ),
    );
  }
}
