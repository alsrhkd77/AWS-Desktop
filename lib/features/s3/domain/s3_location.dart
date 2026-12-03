import 'package:equatable/equatable.dart';

/// A bucket and a folder prefix in it. [prefix] is empty at the bucket root
/// and otherwise ends with `/`.
final class S3Location extends Equatable {
  const S3Location(this.bucket, [this.prefix = '']);

  final String bucket;
  final String prefix;

  /// `s3://bucket/prefix`
  String get uri => 's3://$bucket/$prefix';

  /// Folder names from the root, e.g. `['images', 'thumbs']`.
  List<String> get segments =>
      prefix.split('/').where((s) => s.isNotEmpty).toList();

  S3Location child(String name) => S3Location(bucket, '$prefix$name/');

  /// The location [depth] folders below the bucket root.
  S3Location ancestor(int depth) =>
      S3Location(bucket, segments.take(depth).map((s) => '$s/').join());

  @override
  List<Object?> get props => [bucket, prefix];

  @override
  String toString() => uri;
}

/// The location in an `/s3?bucket=&prefix=` route; null without a bucket.
/// A prefix missing its trailing `/` gets one, and a leading `/` is dropped.
S3Location? s3LocationFrom(Uri uri) {
  final bucket = uri.queryParameters['bucket'];
  if (bucket == null || bucket.isEmpty) return null;
  final p = (uri.queryParameters['prefix'] ?? '').replaceFirst(
    RegExp('^/+'),
    '',
  );
  return S3Location(bucket, p.isEmpty || p.endsWith('/') ? p : '$p/');
}
