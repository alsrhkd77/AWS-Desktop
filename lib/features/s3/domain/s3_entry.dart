import 'package:equatable/equatable.dart';

/// One row of a folder listing.
sealed class S3Entry extends Equatable {
  const S3Entry({required this.key});

  /// Full key; folders end with `/`.
  final String key;

  /// The last path part, without the trailing `/` of folders.
  String get name {
    final trimmed = key.endsWith('/') ? key.substring(0, key.length - 1) : key;
    return trimmed.substring(trimmed.lastIndexOf('/') + 1);
  }

  @override
  List<Object?> get props => [key];
}

/// A common prefix. S3 has no real folders.
final class S3Folder extends S3Entry {
  const S3Folder({required super.key});
}

final class S3File extends S3Entry {
  const S3File({
    required super.key,
    required this.size,
    this.lastModified,
    this.storageClass,
  });

  final int size;
  final DateTime? lastModified;
  final String? storageClass;

  @override
  List<Object?> get props => [key, size, lastModified, storageClass];
}

/// One page of `list-objects-v2`. [nextToken] is null on the last page.
final class S3Listing {
  const S3Listing({required this.entries, this.nextToken});

  final List<S3Entry> entries;
  final String? nextToken;
}
