import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/locale_keys.g.dart';

/// Upload, download, new folder, delete, the selection count, search and
/// refresh above the object table.
class ObjectToolbar extends StatefulWidget {
  const ObjectToolbar({
    super.key,
    required this.total,
    required this.selected,
    required this.filter,
    required this.busy,
    required this.onUploadFiles,
    required this.onUploadFolder,
    required this.onDownload,
    required this.onNewFolder,
    required this.onDelete,
    required this.onClearSelection,
    required this.onFilter,
    required this.onRefresh,
  });

  final int total;
  final int selected;
  final String filter;

  /// A delete or folder creation is running.
  final bool busy;
  final VoidCallback onUploadFiles;
  final VoidCallback onUploadFolder;
  final VoidCallback onDownload;
  final VoidCallback onNewFolder;
  final VoidCallback onDelete;
  final VoidCallback onClearSelection;
  final ValueChanged<String> onFilter;
  final VoidCallback onRefresh;

  @override
  State<ObjectToolbar> createState() => _ObjectToolbarState();
}

class _ObjectToolbarState extends State<ObjectToolbar> {
  late final _filter = TextEditingController(text: widget.filter);

  @override
  void didUpdateWidget(ObjectToolbar old) {
    super.didUpdateWidget(old);
    // Opening another folder clears the search.
    if (widget.filter != _filter.text) _filter.text = widget.filter;
  }

  @override
  void dispose() {
    _filter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final error = theme.colorScheme.error;
    final hasSelection = widget.selected > 0;
    final deleteStyle = ButtonStyle(
      foregroundColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.disabled)
            ? theme.colorScheme.onSurfaceVariant
            : error,
      ),
      side: WidgetStateProperty.resolveWith(
        (s) => BorderSide(
          color: s.contains(WidgetState.disabled)
              ? theme.colorScheme.outline
              : error,
        ),
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        // Narrow windows keep only the icons, with the labels as tooltips.
        final compact = constraints.maxWidth < 760;
        Widget button(
          IconData icon,
          String label,
          VoidCallback? onPressed, {
          ButtonStyle? style,
        }) => compact
            ? Tooltip(
                message: label,
                child: OutlinedButton(
                  style: const ButtonStyle(
                    padding: WidgetStatePropertyAll(EdgeInsets.zero),
                    minimumSize: WidgetStatePropertyAll(Size(32, 32)),
                  ).merge(style),
                  onPressed: onPressed,
                  child: Icon(icon, size: 16, semanticLabel: label),
                ),
              )
            : OutlinedButton.icon(
                style: style,
                onPressed: onPressed,
                icon: Icon(icon, size: 16),
                label: Text(label),
              );
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(
            children: [
              MenuAnchor(
                alignmentOffset: const Offset(0, 4),
                menuChildren: [
                  MenuItemButton(
                    leadingIcon: const Icon(
                      Icons.insert_drive_file_outlined,
                      size: 16,
                    ),
                    onPressed: widget.onUploadFiles,
                    child: Text(LocaleKeys.s3_uploadFiles.tr()),
                  ),
                  MenuItemButton(
                    leadingIcon: const Icon(Icons.folder_outlined, size: 16),
                    onPressed: widget.onUploadFolder,
                    child: Text(LocaleKeys.s3_uploadFolder.tr()),
                  ),
                ],
                builder: (context, controller, _) => FilledButton.icon(
                  onPressed: () => controller.isOpen
                      ? controller.close()
                      : controller.open(),
                  icon: const Icon(Icons.upload, size: 16),
                  label: Text(LocaleKeys.s3_upload.tr()),
                ),
              ),
              const SizedBox(width: 8),
              button(
                Icons.download,
                LocaleKeys.s3_download.tr(),
                hasSelection ? widget.onDownload : null,
              ),
              const SizedBox(width: 8),
              button(
                Icons.create_new_folder_outlined,
                LocaleKeys.s3_newFolder.tr(),
                widget.busy ? null : widget.onNewFolder,
              ),
              const SizedBox(width: 8),
              button(
                Icons.delete_outline,
                LocaleKeys.s3_delete.tr(),
                hasSelection && !widget.busy ? widget.onDelete : null,
                style: deleteStyle,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: hasSelection
                    ? Row(
                        children: [
                          Flexible(
                            child: Text(
                              LocaleKeys.s3_selected.tr(
                                namedArgs: {
                                  'total': '${widget.total}',
                                  'selected': '${widget.selected}',
                                },
                              ),
                              style: theme.textTheme.bodySmall,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 6),
                          TextButton(
                            onPressed: widget.onClearSelection,
                            child: Text(LocaleKeys.s3_clearSelection.tr()),
                          ),
                        ],
                      )
                    : const SizedBox.shrink(),
              ),
              SizedBox(
                width: compact ? 150 : 200,
                child: TextField(
                  controller: _filter,
                  onChanged: widget.onFilter,
                  decoration: InputDecoration(
                    hintText: LocaleKeys.s3_searchHere.tr(),
                    prefixIcon: const Icon(Icons.search, size: 16),
                    prefixIconConstraints: const BoxConstraints(minWidth: 32),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: LocaleKeys.s3_refresh.tr(),
                onPressed: widget.onRefresh,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
        );
      },
    );
  }
}
