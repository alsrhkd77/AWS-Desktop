import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show kPrimaryButton, kDoubleTapTimeout;
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/format/byte_format.dart';
import '../../../../core/l10n/locale_keys.g.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../domain/s3_entry.dart';
import 'object_browser_bloc.dart';
import 's3_failure_text.dart';

const _rowHeight = 36.0;
const _checkWidth = 28.0;
const _iconWidth = 28.0;
const _sizeWidth = 110.0;
const _dateWidth = 170.0;
const _storageWidth = 110.0;

/// Whether Ctrl (⌘ on macOS) is the add-to-selection key that's held.
bool get _toggleHeld => defaultTargetPlatform == TargetPlatform.macOS
    ? HardwareKeyboard.instance.isMetaPressed
    : HardwareKeyboard.instance.isControlPressed;

/// The folder listing: a sortable header, 36px rows and a "load more" row.
///
/// Click selects, Ctrl/⌘ and Shift extend, double-click or Enter opens a
/// folder. Arrow keys move, Space toggles the row, Ctrl+A selects all, Esc
/// clears and Delete asks to delete.
class ObjectTable extends StatefulWidget {
  const ObjectTable({
    super.key,
    required this.state,
    required this.onOpenFolder,
    required this.onDelete,
  });

  final ObjectBrowserState state;
  final ValueChanged<S3Folder> onOpenFolder;
  final VoidCallback onDelete;

  @override
  State<ObjectTable> createState() => _ObjectTableState();
}

class _ObjectTableState extends State<ObjectTable> {
  final _focus = FocusNode(debugLabel: 'object table');
  final _scroll = ScrollController();
  String? _lastDownKey;
  Duration? _lastDownTime;

  ObjectBrowserBloc get _bloc => context.read<ObjectBrowserBloc>();

  @override
  void didUpdateWidget(ObjectTable old) {
    super.didUpdateWidget(old);
    final focus = widget.state.selection.focus;
    if (focus != null && focus != old.state.selection.focus) {
      _reveal(widget.state.order.indexOf(focus));
    }
  }

  @override
  void dispose() {
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Scrolls just enough to show row [index].
  void _reveal(int index) {
    if (index < 0 || !_scroll.hasClients) return;
    final top = index * _rowHeight;
    final position = _scroll.position;
    if (top < position.pixels) {
      _scroll.jumpTo(top);
    } else if (top + _rowHeight >
        position.pixels + position.viewportDimension) {
      _scroll.jumpTo(top + _rowHeight - position.viewportDimension);
    }
  }

  void _pointerDown(PointerDownEvent event, S3Entry entry) {
    if (event.buttons != kPrimaryButton) return;
    _focus.requestFocus();
    final now = event.timeStamp;
    final last = _lastDownTime;
    final isDouble =
        _lastDownKey == entry.key &&
        last != null &&
        now - last <= kDoubleTapTimeout;
    _lastDownKey = isDouble ? null : entry.key;
    _lastDownTime = isDouble ? null : now;
    if (isDouble) {
      if (entry is S3Folder) widget.onOpenFolder(entry);
      return;
    }
    _bloc.add(
      BrowserRowClicked(
        entry.key,
        toggle: _toggleHeld,
        range: HardwareKeyboard.instance.isShiftPressed,
      ),
    );
  }

  void _openFocused() {
    final focus = widget.state.selection.focus;
    for (final e in widget.state.visible) {
      if (e.key == focus && e is S3Folder) widget.onOpenFolder(e);
    }
  }

  /// Keys act only while the list itself has focus, so Space and Enter
  /// still press a focused button such as "Load more".
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (!node.hasPrimaryFocus) return KeyEventResult.ignored;
    for (final MapEntry(key: activator, value: action) in _shortcuts.entries) {
      if (activator.accepts(event, HardwareKeyboard.instance)) {
        action();
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  Map<ShortcutActivator, VoidCallback> get _shortcuts {
    final mac = defaultTargetPlatform == TargetPlatform.macOS;
    return {
      const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
          _bloc.add(const BrowserFocusMoved(1)),
      const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
          _bloc.add(const BrowserFocusMoved(-1)),
      const SingleActivator(LogicalKeyboardKey.arrowDown, shift: true): () =>
          _bloc.add(const BrowserFocusMoved(1, extend: true)),
      const SingleActivator(LogicalKeyboardKey.arrowUp, shift: true): () =>
          _bloc.add(const BrowserFocusMoved(-1, extend: true)),
      const SingleActivator(LogicalKeyboardKey.enter): _openFocused,
      // Space adds or removes the row the cursor is on, like Ctrl+click.
      const SingleActivator(LogicalKeyboardKey.space): () {
        final focus = widget.state.selection.focus;
        if (focus != null) _bloc.add(BrowserRowChecked(focus));
      },
      SingleActivator(LogicalKeyboardKey.keyA, control: !mac, meta: mac): () =>
          _bloc.add(const BrowserAllChecked(true)),
      const SingleActivator(LogicalKeyboardKey.escape): () =>
          _bloc.add(const BrowserAllChecked(false)),
      const SingleActivator(LogicalKeyboardKey.delete): () {
        if (widget.state.selection.keys.isNotEmpty) widget.onDelete();
      },
      if (mac)
        const SingleActivator(LogicalKeyboardKey.backspace, meta: true): () {
          if (widget.state.selection.keys.isNotEmpty) widget.onDelete();
        },
    };
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final theme = Theme.of(context);
    final rows = state.visible;
    final showMore = state.nextToken != null;
    // A ring only for keyboard focus; clicks focus the list too.
    final ring =
        _focus.hasPrimaryFocus &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Header(state: state),
        if (state.loading || state.loadingMore)
          const LinearProgressIndicator(minHeight: 2)
        else
          const SizedBox(height: 2),
        Expanded(
          child: Focus(
            focusNode: _focus,
            onKeyEvent: _onKey,
            onFocusChange: (_) => setState(() {}),
            child: Container(
              foregroundDecoration: ring
                  ? BoxDecoration(
                      border: Border.all(
                        color: theme.colorScheme.secondary,
                        width: 2,
                      ),
                    )
                  : null,
              child: switch (state) {
                ObjectBrowserState(:final failure?)
                    when state.entries.isEmpty =>
                  _Failure(message: s3FailureMessage(failure)),
                _ when rows.isEmpty && state.loading => const SizedBox.shrink(),
                _ when rows.isEmpty && state.filter.trim().isNotEmpty =>
                  EmptyState(
                    icon: Icons.search_off,
                    message: LocaleKeys.s3_noMatch.tr(args: [state.filter]),
                  ),
                _ when rows.isEmpty && !showMore => EmptyState(
                  icon: Icons.folder_open_outlined,
                  message: LocaleKeys.s3_empty.tr(),
                ),
                _ => Scrollbar(
                  controller: _scroll,
                  child: ListView.builder(
                    controller: _scroll,
                    itemExtent: _rowHeight,
                    itemCount: rows.length + (showMore ? 1 : 0),
                    itemBuilder: (context, i) => i == rows.length
                        ? _LoadMore(state: state)
                        : _Row(
                            entry: rows[i],
                            selected: state.selection.contains(rows[i].key),
                            focused: state.selection.focus == rows[i].key,
                            onPointerDown: (e) => _pointerDown(e, rows[i]),
                            onChecked: () =>
                                _bloc.add(BrowserRowChecked(rows[i].key)),
                          ),
                  ),
                ),
              },
            ),
          ),
        ),
        if (state.failure != null && state.entries.isNotEmpty)
          Container(
            color: theme.colorScheme.errorContainer,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Text(
              s3FailureMessage(state.failure!),
              style: theme.textTheme.bodySmall!.copyWith(
                color: theme.colorScheme.onErrorContainer,
              ),
            ),
          ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.state});

  final ObjectBrowserState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final visible = state.order.length;
    final selected = state.selection.keys.length;
    final all = visible > 0 && selected == visible;
    return Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        border: Border(
          top: BorderSide(color: theme.colorScheme.outline),
          bottom: BorderSide(color: theme.colorScheme.outline),
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: _checkWidth,
            child: Checkbox(
              tristate: true,
              value: all ? true : (selected == 0 ? false : null),
              semanticLabel: LocaleKeys.s3_selectAll.tr(),
              onChanged: visible == 0
                  ? null
                  : (_) => context.read<ObjectBrowserBloc>().add(
                      BrowserAllChecked(!all),
                    ),
            ),
          ),
          const SizedBox(width: _iconWidth),
          Expanded(
            child: _SortLabel(
              label: LocaleKeys.s3_colName.tr(),
              field: S3SortField.name,
              sort: state.sort,
            ),
          ),
          SizedBox(
            width: _sizeWidth,
            child: _SortLabel(
              label: LocaleKeys.s3_colSize.tr(),
              field: S3SortField.size,
              sort: state.sort,
              alignEnd: true,
            ),
          ),
          const SizedBox(width: 16),
          SizedBox(
            width: _dateWidth,
            child: _SortLabel(
              label: LocaleKeys.s3_colModified.tr(),
              field: S3SortField.modified,
              sort: state.sort,
            ),
          ),
          SizedBox(
            width: _storageWidth,
            child: Text(
              LocaleKeys.s3_colStorage.tr(),
              style: theme.textTheme.labelMedium,
            ),
          ),
        ],
      ),
    );
  }
}

class _SortLabel extends StatelessWidget {
  const _SortLabel({
    required this.label,
    required this.field,
    required this.sort,
    this.alignEnd = false,
  });

  final String label;
  final S3SortField field;
  final S3Sort sort;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final active = sort.field == field;
    final style = theme.textTheme.labelMedium!.copyWith(
      color: active ? theme.colorScheme.onSurface : null,
    );
    return Align(
      alignment: alignEnd ? Alignment.centerRight : Alignment.centerLeft,
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: () =>
              context.read<ObjectBrowserBloc>().add(BrowserSortChanged(field)),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    label,
                    style: style,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (active)
                  Icon(
                    sort.ascending ? Icons.arrow_upward : Icons.arrow_downward,
                    size: 12,
                    color: style.color,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Row extends StatefulWidget {
  const _Row({
    required this.entry,
    required this.selected,
    required this.focused,
    required this.onPointerDown,
    required this.onChecked,
  });

  final S3Entry entry;
  final bool selected;

  /// The row arrow keys move from.
  final bool focused;
  final PointerDownEventListener onPointerDown;
  final VoidCallback onChecked;

  @override
  State<_Row> createState() => _RowState();
}

class _RowState extends State<_Row> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = AppTokens.of(context);
    final entry = widget.entry;
    final muted = theme.textTheme.bodySmall;
    final file = entry is S3File ? entry : null;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: widget.selected
              ? tokens.rowSelected
              : (_hovered ? tokens.rowHover : null),
          border: Border(
            bottom: BorderSide(color: tokens.divider),
            left: BorderSide(
              width: 2,
              color: widget.focused
                  ? theme.colorScheme.secondary
                  : Colors.transparent,
            ),
          ),
        ),
        child: Row(
          children: [
            SizedBox(
              width: _checkWidth,
              // A mouse helper; the keyboard selects with arrows and Space.
              child: _hovered || widget.selected
                  ? ExcludeFocus(
                      child: Checkbox(
                        value: widget.selected,
                        semanticLabel: LocaleKeys.s3_selectRow.tr(
                          args: [entry.name],
                        ),
                        onChanged: (_) => widget.onChecked(),
                      ),
                    )
                  : null,
            ),
            Expanded(
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: widget.onPointerDown,
                child: Row(
                  children: [
                    SizedBox(
                      width: _iconWidth,
                      child: Icon(
                        entry is S3Folder
                            ? Icons.folder_outlined
                            : Icons.insert_drive_file_outlined,
                        size: 16,
                        color: entry is S3Folder
                            ? theme.colorScheme.onSurface
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        entry is S3Folder ? '${entry.name}/' : entry.name,
                        overflow: TextOverflow.ellipsis,
                        style: entry is S3Folder
                            ? theme.textTheme.labelLarge
                            : theme.textTheme.bodyMedium,
                      ),
                    ),
                    SizedBox(
                      width: _sizeWidth,
                      child: Text(
                        file == null ? '—' : formatBytes(file.size),
                        style: muted,
                        textAlign: TextAlign.right,
                      ),
                    ),
                    const SizedBox(width: 16),
                    SizedBox(
                      width: _dateWidth,
                      child: Text(switch (file?.lastModified) {
                        final t? => formatDateTime(t),
                        null => '—',
                      }, style: muted),
                    ),
                    SizedBox(
                      width: _storageWidth,
                      child: Text(
                        file?.storageClass ?? '—',
                        style: theme.textTheme.labelSmall,
                        overflow: TextOverflow.ellipsis,
                      ),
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

class _LoadMore extends StatelessWidget {
  const _LoadMore({required this.state});

  final ObjectBrowserState state;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          LocaleKeys.s3_loadedOf.tr(args: ['${state.entries.length}']),
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(width: 8),
        TextButton(
          onPressed: state.loadingMore
              ? null
              : () => context.read<ObjectBrowserBloc>().add(
                  const BrowserMoreRequested(),
                ),
          child: Text(LocaleKeys.s3_loadMore.tr()),
        ),
      ],
    );
  }
}

class _Failure extends StatelessWidget {
  const _Failure({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        EmptyState(icon: Icons.error_outline, message: message),
        OutlinedButton(
          onPressed: () =>
              context.read<ObjectBrowserBloc>().add(const BrowserRefreshed()),
          child: Text(LocaleKeys.s3_retry.tr()),
        ),
      ],
    );
  }
}
