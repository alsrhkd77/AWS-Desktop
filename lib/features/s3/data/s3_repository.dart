import 'dart:convert';

import '../../../core/aws_cli/aws_cli.dart';
import '../../../core/aws_cli/cli_command.dart';
import '../../../core/aws_cli/cli_exception.dart';
import '../../../core/aws_cli/credential_context.dart';
import '../domain/s3_entry.dart';
import '../domain/s3_location.dart';

/// Bucket and object calls, with the current session's credentials.
class S3Repository {
  S3Repository({required this._cli, required this._credentials});

  final AwsCli _cli;

  /// The session's credentials; null when nobody is logged in.
  final CredentialContext? Function() _credentials;

  static const pageSize = 1000;

  Future<List<String>> listBuckets() async {
    final json = await _json(const CliCommand(['s3api', 'list-buckets']));
    final buckets = json['Buckets'] as List<Object?>? ?? const [];
    return [
      for (final b in buckets)
        if (b case {'Name': final String name}) name,
    ]..sort();
  }

  /// One page of the folder at [location]: subfolders and files.
  Future<S3Listing> list(S3Location location, {String? token}) async {
    final json = await _json(
      CliCommand([
        's3api',
        'list-objects-v2',
        '--bucket',
        location.bucket,
        '--prefix',
        location.prefix,
        '--delimiter',
        '/',
        '--max-items',
        '$pageSize',
        if (token != null) ...['--starting-token', token],
      ]),
    );
    return S3Listing(
      entries: [
        for (final p in json['CommonPrefixes'] as List<Object?>? ?? const [])
          if (p case {'Prefix': final String key}) S3Folder(key: key),
        for (final o in json['Contents'] as List<Object?>? ?? const [])
          if (o case {'Key': final String key} when key != location.prefix)
            S3File(
              key: key,
              size: (o['Size'] as num?)?.toInt() ?? 0,
              lastModified: DateTime.tryParse('${o['LastModified']}'),
              storageClass: o['StorageClass'] as String?,
            ),
      ],
      nextToken: json['NextToken'] as String?,
    );
  }

  /// Names directly in [location] (folders end with `/`), all pages.
  Future<Set<String>> listNames(S3Location location) async {
    final names = <String>{};
    String? token;
    do {
      final page = await list(location, token: token);
      for (final e in page.entries) {
        names.add(e is S3Folder ? '${e.name}/' : e.name);
      }
      token = page.nextToken;
    } while (token != null && names.length < _listLimit);
    return names;
  }

  /// Keys under [location] relative to its prefix, in all subfolders.
  /// Stops after [_listLimit] keys.
  Future<Set<String>> listKeysUnder(S3Location location) async {
    final keys = <String>{};
    String? token;
    do {
      final json = await _json(
        CliCommand([
          's3api',
          'list-objects-v2',
          '--bucket',
          location.bucket,
          '--prefix',
          location.prefix,
          '--max-items',
          '$pageSize',
          if (token != null) ...['--starting-token', token],
        ]),
      );
      for (final o in json['Contents'] as List<Object?>? ?? const []) {
        if (o case {'Key': final String key}) {
          keys.add(key.substring(location.prefix.length));
        }
      }
      token = json['NextToken'] as String?;
    } while (token != null && keys.length < _listLimit);
    return keys;
  }

  /// Creates an empty `name/` object, which consoles show as a folder.
  Future<void> createFolder(S3Location location, String name) => _json(
    CliCommand([
      's3api',
      'put-object',
      '--bucket',
      location.bucket,
      '--key',
      '${location.prefix}$name/',
    ]),
  );

  /// Deletes [keys] in batches. Throws if S3 refused any of them.
  Future<void> deleteFiles(String bucket, List<String> keys) async {
    for (final batch in _batches(keys)) {
      final json = await _json(
        CliCommand([
          's3api',
          'delete-objects',
          '--bucket',
          bucket,
          '--delete',
          jsonEncode({
            'Objects': [
              for (final k in batch) {'Key': k},
            ],
            'Quiet': true,
          }),
        ]),
      );
      final errors = json['Errors'] as List<Object?>? ?? const [];
      if (errors.isNotEmpty) {
        final first = errors.first as Map<String, Object?>;
        throw CliAccessDeniedException(
          code: first['Code'] as String?,
          operation: 'DeleteObjects',
          message: '${errors.length} of ${batch.length} objects not deleted',
        );
      }
    }
  }

  /// Deletes everything under [folder].
  Future<void> deleteFolder(S3Location folder) => _cli.run(
    CliCommand(['s3', 'rm', folder.uri, '--recursive'], jsonOutput: false),
    credentials: _require(),
    timeout: const Duration(minutes: 30),
  );

  Future<Map<String, Object?>> _json(CliCommand command) async =>
      (await _cli.run(command, credentials: _require())).json();

  CredentialContext _require() =>
      _credentials() ?? (throw StateError('not signed in'));

  /// Up to 1000 keys per call (the S3 limit), and short enough for the
  /// Windows command line.
  static Iterable<List<String>> _batches(List<String> keys) sync* {
    var batch = <String>[];
    var length = 0;
    for (final key in keys) {
      if (batch.length == 1000 || length + key.length > 20000) {
        yield batch;
        batch = [];
        length = 0;
      }
      batch.add(key);
      length += key.length + 12;
    }
    if (batch.isNotEmpty) yield batch;
  }

  static const _listLimit = 20000;
}
