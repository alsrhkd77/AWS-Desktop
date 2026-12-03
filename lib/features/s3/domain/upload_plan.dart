import 'package:path/path.dart' as p;

import 's3_location.dart';
import 'transfer.dart';

enum ConflictPolicy { skip, overwrite }

/// A dropped or chosen file or folder.
sealed class UploadItem {
  const UploadItem({required this.path, required this.name});

  final String path;
  final String name;

  int get fileCount;
  int get bytes;

  /// Files that already exist at the destination.
  int get conflictCount;
}

final class UploadFile extends UploadItem {
  const UploadFile({
    required super.path,
    required super.name,
    required this.bytes,
    required this.exists,
  });

  @override
  final int bytes;
  final bool exists;

  @override
  int get fileCount => 1;

  @override
  int get conflictCount => exists ? 1 : 0;
}

final class UploadFolder extends UploadItem {
  const UploadFolder({
    required super.path,
    required super.name,
    required this.files,
    required this.conflicts,
  });

  /// Sizes by `/`-separated path relative to the folder.
  final Map<String, int> files;

  /// Relative paths that already exist under the destination folder.
  final Set<String> conflicts;

  @override
  int get fileCount => files.length;

  @override
  int get bytes => files.values.fold(0, (a, b) => a + b);

  @override
  int get conflictCount => conflicts.length;
}

/// What an upload would do, before the user confirms it.
final class UploadPlan {
  const UploadPlan({required this.location, required this.items});

  final S3Location location;
  final List<UploadItem> items;

  int get fileCount => items.fold(0, (a, i) => a + i.fileCount);
  int get bytes => items.fold(0, (a, i) => a + i.bytes);
  int get conflictCount => items.fold(0, (a, i) => a + i.conflictCount);

  /// Files that [policy] would upload.
  int uploadCount(ConflictPolicy policy) => policy == ConflictPolicy.overwrite
      ? fileCount
      : fileCount - conflictCount;

  /// The `aws s3 cp` calls for [policy]. Skipped files of a folder become
  /// `--exclude` patterns, or separate copies when the patterns would make
  /// the command line too long.
  List<TransferRequest> requests(ConflictPolicy policy) {
    final skip = policy == ConflictPolicy.skip;
    final requests = <TransferRequest>[];
    for (final item in items) {
      switch (item) {
        case UploadFile(:final exists) when skip && exists:
          break;
        case UploadFile():
          requests.add(_file(item.path, item.name, item.name, item.bytes));
        case UploadFolder(:final files, :final conflicts):
          final skipped = skip ? conflicts : const <String>{};
          final remaining = item.fileCount - skipped.length;
          if (remaining <= 0) break;
          final excludes = [for (final k in skipped) escapeGlob(k)];
          final length = excludes.fold(0, (a, e) => a + e.length + 12);
          if (length <= _maxExcludeLength) {
            requests.add(
              TransferRequest(
                direction: TransferDirection.upload,
                label: '${item.name}/',
                source: item.path,
                destination: '${location.uri}${item.name}/',
                location: location,
                recursive: true,
                excludes: excludes,
                fileCount: remaining,
                bytes: item.bytes - skipped.fold(0, (a, k) => a + files[k]!),
              ),
            );
          } else {
            for (final MapEntry(key: relative, value: size) in files.entries) {
              if (skipped.contains(relative)) continue;
              requests.add(
                _file(
                  p.joinAll([item.path, ...relative.split('/')]),
                  '${item.name}/$relative',
                  relative.split('/').last,
                  size,
                ),
              );
            }
          }
      }
    }
    return requests;
  }

  TransferRequest _file(String path, String key, String label, int bytes) =>
      TransferRequest(
        direction: TransferDirection.upload,
        label: label,
        source: path,
        destination: '${location.uri}$key',
        location: location,
        bytes: bytes,
      );

  /// Keeps the command line well under the Windows limit of 32767.
  static const _maxExcludeLength = 16000;
}

/// [path] as an `--exclude` pattern that matches only itself: the CLI reads
/// `*`, `?` and `[` as wildcards.
String escapeGlob(String path) =>
    path.replaceAllMapped(RegExp(r'[\[*?]'), (m) => '[${m[0]}]');
