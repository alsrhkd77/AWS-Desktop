import 'dart:async';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/locale_keys.g.dart';
import '../../../core/routing/app_routes.dart';
import '../../../core/session/session_bloc.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/page_header.dart';
import '../data/s3_repository.dart';
import '../domain/s3_entry.dart';
import '../domain/s3_location.dart';
import '../domain/transfer.dart';
import 'actions/s3_actions.dart';
import 'browser/bucket_list_cubit.dart';
import 'browser/bucket_sidebar.dart';
import 'browser/drop_zone.dart';
import 'browser/object_browser_bloc.dart';
import 'browser/object_table.dart';
import 'browser/object_toolbar.dart';
import 'browser/s3_breadcrumbs.dart';
import 'transfer/transfer_panel.dart';
import 'transfer/transfer_queue_bloc.dart';

/// Buckets on the left, the folder at [location] in the middle and, when
/// open, transfers on the right.
class S3Page extends StatefulWidget {
  const S3Page({super.key, this.location});

  /// Null until a bucket is chosen.
  final S3Location? location;

  @override
  State<S3Page> createState() => _S3PageState();
}

class _S3PageState extends State<S3Page> {
  late final _repository = context.read<S3Repository>();
  late final _buckets = BucketListCubit(_repository);
  late final _browser = ObjectBrowserBloc(_repository);

  /// Uploads whose finish already refreshed the list.
  final _refreshedBy = <int>{};
  bool _panelOpen = false;
  bool _busy = false;
  bool _dragging = false;

  @override
  void initState() {
    super.initState();
    unawaited(_buckets.load());
    _open(widget.location);
  }

  @override
  void didUpdateWidget(S3Page old) {
    super.didUpdateWidget(old);
    if (widget.location != old.location) _open(widget.location);
  }

  @override
  void dispose() {
    unawaited(_buckets.close());
    unawaited(_browser.close());
    super.dispose();
  }

  void _open(S3Location? location) {
    if (location != null) _browser.add(BrowserOpened(location));
  }

  void _refresh() => _browser.add(const BrowserRefreshed());

  /// Runs a toolbar action; refreshes when it changed the folder.
  Future<void> _run(Future<bool> Function(S3Location) action) async {
    final location = widget.location;
    if (location == null || _busy) return;
    setState(() => _busy = true);
    try {
      if (await action(location)) _refresh();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Queues an upload or download; the panel opens to show it.
  Future<void> _transfer(Future<bool> Function(S3Location) action) async {
    final location = widget.location;
    if (location == null) return;
    if (await action(location) && mounted) setState(() => _panelOpen = true);
  }

  void _onTransfers(BuildContext context, TransferQueueState state) {
    final location = widget.location;
    final done = state.tasks.where(
      (t) =>
          t.request.direction == TransferDirection.upload &&
          t.status == TransferStatus.succeeded &&
          t.request.location == location &&
          !_refreshedBy.contains(t.id),
    );
    if (done.isEmpty) return;
    _refreshedBy.addAll(done.map((t) => t.id));
    _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final location = widget.location;
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: _buckets),
        BlocProvider.value(value: _browser),
      ],
      child: MultiBlocListener(
        listeners: [
          // Re-authenticated or another profile: list again with it.
          BlocListener<SessionBloc, SessionState>(
            listenWhen: (a, b) =>
                b.signedIn && a.session?.credentials != b.session?.credentials,
            listener: (_, _) {
              unawaited(_buckets.load());
              if (location != null) _refresh();
            },
          ),
          BlocListener<TransferQueueBloc, TransferQueueState>(
            listener: _onTransfers,
          ),
        ],
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PageHeader(
              title: S3Breadcrumbs(
                location: location,
                onRoot: context.goS3,
                onOpen: (l) => context.goS3Folder(l.bucket, l.prefix),
              ),
              actions: [
                _TransferToggle(
                  open: _panelOpen,
                  onPressed: () => setState(() => _panelOpen = !_panelOpen),
                ),
              ],
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final body = Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Tab finishes the sidebar before the toolbar, though
                      // both start at the same height.
                      FocusTraversalGroup(
                        child: BucketSidebar(
                          selected: location?.bucket,
                          onOpen: context.goS3Folder,
                        ),
                      ),
                      const VerticalDivider(width: 1),
                      Expanded(
                        child: location == null
                            ? EmptyState(
                                icon: Icons.inventory_2_outlined,
                                message: LocaleKeys.s3_pickBucket.tr(),
                                detail: LocaleKeys.s3_pickBucketDesc.tr(),
                              )
                            : FocusTraversalGroup(
                                child: _browserView(location),
                              ),
                      ),
                    ],
                  );
                  if (!_panelOpen) return body;
                  final panel = FocusTraversalGroup(
                    child: TransferPanel(
                      onClose: () => setState(() => _panelOpen = false),
                    ),
                  );
                  // On narrow windows the panel covers the list instead of
                  // squeezing it.
                  if (constraints.maxWidth - 221 - 300 < 560) {
                    return Stack(
                      children: [
                        Positioned.fill(child: body),
                        Positioned(top: 0, right: 0, bottom: 0, child: panel),
                      ],
                    );
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: body),
                      panel,
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _browserView(S3Location location) {
    return DropTarget(
      onDragEntered: (_) => setState(() => _dragging = true),
      onDragExited: (_) => setState(() => _dragging = false),
      onDragDone: (details) {
        setState(() => _dragging = false);
        final paths = [for (final f in details.files) f.path];
        if (paths.isEmpty) return;
        unawaited(_transfer((l) => S3Actions.upload(context, l, paths)));
      },
      child: BlocBuilder<ObjectBrowserBloc, ObjectBrowserState>(
        builder: (context, state) => LayoutBuilder(
          builder: (context, constraints) =>
              _browserBody(context, location, state, constraints.maxHeight),
        ),
      ),
    );
  }

  Widget _browserBody(
    BuildContext context,
    S3Location location,
    ObjectBrowserState state,
    double height,
  ) {
    final theme = Theme.of(context);
    final mac = defaultTargetPlatform == TargetPlatform.macOS;
    final selected = state.selectedEntries;
    // Low windows keep the table tall and shrink the hint area.
    final low = height < 560;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ObjectToolbar(
          total: state.visible.length,
          selected: selected.length,
          filter: state.filter,
          busy: _busy,
          onUploadFiles: () =>
              _transfer((l) => S3Actions.pickFiles(context, l)),
          onUploadFolder: () =>
              _transfer((l) => S3Actions.pickFolder(context, l)),
          onDownload: () =>
              _transfer((l) => S3Actions.download(context, l, selected)),
          onNewFolder: () => _run(
            (l) => S3Actions.newFolder(context, l, {
              for (final e in state.entries.whereType<S3Folder>()) e.name,
            }),
          ),
          onDelete: () => _run((l) => S3Actions.delete(context, l, selected)),
          onClearSelection: () => _browser.add(const BrowserAllChecked(false)),
          onFilter: (f) => _browser.add(BrowserFilterChanged(f)),
          onRefresh: _refresh,
        ),
        Expanded(
          child: ObjectTable(
            state: state,
            onOpenFolder: (f) => context.goS3Folder(location.bucket, f.key),
            onDelete: () => _run((l) => S3Actions.delete(context, l, selected)),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!low) ...[
                Text(
                  mac ? LocaleKeys.s3_hintMac.tr() : LocaleKeys.s3_hint.tr(),
                  style: theme.textTheme.labelSmall,
                ),
                const SizedBox(height: 8),
              ],
              DropZone(target: location.uri, dragging: _dragging, compact: low),
            ],
          ),
        ),
      ],
    );
  }
}

/// `전송 (2)` in the header; shows how many transfers are still going.
class _TransferToggle extends StatelessWidget {
  const _TransferToggle({required this.open, required this.onPressed});

  final bool open;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final active = context.select<TransferQueueBloc, int>(
      (b) => b.state.active,
    );
    final title = LocaleKeys.transfer_title.tr();
    return OutlinedButton.icon(
      style: open
          ? ButtonStyle(
              backgroundColor: WidgetStatePropertyAll(
                Theme.of(context).colorScheme.outline,
              ),
            )
          : null,
      onPressed: onPressed,
      icon: active > 0
          ? const SizedBox.square(
              dimension: 12,
              child: CircularProgressIndicator(strokeWidth: 1.5),
            )
          : const Icon(Icons.swap_vert, size: 16),
      label: Text(active > 0 ? '$title ($active)' : title),
    );
  }
}
