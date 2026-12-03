import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/locale_keys.g.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_theme.dart';
import 'bucket_list_cubit.dart';

/// The 220px bucket list on the left of the S3 screen.
class BucketSidebar extends StatefulWidget {
  const BucketSidebar({
    super.key,
    required this.selected,
    required this.onOpen,
  });

  final String? selected;
  final ValueChanged<String> onOpen;

  @override
  State<BucketSidebar> createState() => _BucketSidebarState();
}

class _BucketSidebarState extends State<BucketSidebar> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = context.watch<BucketListCubit>().state;
    final query = _query.trim().toLowerCase();
    final buckets = [
      for (final b in state.buckets)
        if (query.isEmpty || b.toLowerCase().contains(query)) b,
    ];
    return SizedBox(
      width: 220,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    LocaleKeys.s3_buckets.tr(args: ['${state.buckets.length}']),
                    style: theme.textTheme.labelMedium,
                  ),
                ),
                if (state.loading)
                  const SizedBox.square(
                    dimension: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  IconButton(
                    tooltip: LocaleKeys.s3_refresh.tr(),
                    onPressed: context.read<BucketListCubit>().load,
                    icon: const Icon(Icons.refresh),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: LocaleKeys.s3_searchBuckets.tr(),
                prefixIcon: const Icon(Icons.search, size: 16),
                prefixIconConstraints: const BoxConstraints(minWidth: 32),
              ),
            ),
          ),
          const SizedBox(height: 8),
          if (state.failure != null) _OpenByName(onOpen: widget.onOpen),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              itemExtent: 32,
              itemCount: buckets.length,
              itemBuilder: (context, i) => _BucketItem(
                name: buckets[i],
                selected: buckets[i] == widget.selected,
                onTap: () => widget.onOpen(buckets[i]),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BucketItem extends StatelessWidget {
  const _BucketItem({
    required this.name,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: selected ? AppTokens.of(context).rowSelected : Colors.transparent,
      borderRadius: BorderRadius.circular(AppTheme.controlRadius),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.controlRadius),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              Icon(
                Icons.inventory_2_outlined,
                size: 16,
                color: selected
                    ? theme.colorScheme.onSurface
                    : theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  name,
                  overflow: TextOverflow.ellipsis,
                  style: selected
                      ? theme.textTheme.labelLarge
                      : theme.textTheme.bodyMedium,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// When list-buckets is denied, a bucket the user knows can still be opened.
class _OpenByName extends StatefulWidget {
  const _OpenByName({required this.onOpen});

  final ValueChanged<String> onOpen;

  @override
  State<_OpenByName> createState() => _OpenByNameState();
}

class _OpenByNameState extends State<_OpenByName> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _open() {
    final name = _controller.text.trim().replaceFirst('s3://', '');
    final bucket = name.split('/').first;
    if (bucket.isNotEmpty) widget.onOpen(bucket);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            LocaleKeys.s3_bucketsFailed.tr(),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          Text(
            LocaleKeys.s3_openBucket.tr(),
            style: theme.textTheme.labelMedium,
          ),
          const SizedBox(height: 4),
          TextField(
            controller: _controller,
            onSubmitted: (_) => _open(),
            decoration: const InputDecoration(hintText: 'my-bucket'),
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton(
              onPressed: _open,
              child: Text(LocaleKeys.s3_open.tr()),
            ),
          ),
        ],
      ),
    );
  }
}
