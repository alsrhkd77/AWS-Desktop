import 'dart:convert';

import 'package:aws_desktop/core/aws_cli/aws_cli.dart';
import 'package:aws_desktop/core/aws_cli/cli_command.dart';
import 'package:aws_desktop/core/aws_cli/cli_exception.dart';
import 'package:aws_desktop/core/aws_cli/cli_result.dart';
import 'package:aws_desktop/core/aws_cli/credential_context.dart';
import 'package:aws_desktop/features/s3/data/s3_repository.dart';
import 'package:aws_desktop/features/s3/domain/s3_entry.dart';
import 'package:aws_desktop/features/s3/domain/s3_location.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockCli extends Mock implements AwsCli {}

void main() {
  late _MockCli cli;
  late S3Repository repository;
  const credentials = ProfileCredentials('dev');

  CliResult output(Object json) => CliResult(
    exitCode: 0,
    stdout: jsonEncode(json),
    stderr: '',
    duration: Duration.zero,
  );

  List<CliCommand> calls() => verify(
    () => cli.run(
      captureAny(),
      credentials: any(named: 'credentials'),
      timeout: any(named: 'timeout'),
    ),
  ).captured.cast<CliCommand>();

  setUpAll(() {
    registerFallbackValue(const CliCommand([]));
    registerFallbackValue(Duration.zero);
  });

  setUp(() {
    cli = _MockCli();
    repository = S3Repository(cli: cli, credentials: () => credentials);
  });

  test('a folder page has folders, files and the next token', () async {
    when(
      () => cli.run(
        any(),
        credentials: credentials,
        timeout: any(named: 'timeout'),
      ),
    ).thenAnswer(
      (_) async => output({
        'CommonPrefixes': [
          {'Prefix': 'images/사진/'},
        ],
        'Contents': [
          // The folder's own marker object is not a row.
          {'Key': 'images/', 'Size': 0},
          {
            'Key': 'images/banner.png',
            'Size': 2048,
            'LastModified': '2026-11-02T03:04:05+00:00',
            'StorageClass': 'STANDARD',
          },
        ],
        'NextToken': 'abc',
      }),
    );

    final page = await repository.list(const S3Location('assets', 'images/'));

    expect(page.entries, [
      const S3Folder(key: 'images/사진/'),
      S3File(
        key: 'images/banner.png',
        size: 2048,
        lastModified: DateTime.utc(2026, 11, 2, 3, 4, 5),
        storageClass: 'STANDARD',
      ),
    ]);
    expect(page.nextToken, 'abc');
    expect(
      calls().single.args,
      containsAllInOrder([
        'list-objects-v2',
        '--bucket',
        'assets',
        '--prefix',
        'images/',
        '--delimiter',
        '/',
      ]),
    );
  });

  test('deletes go in batches of at most 1000 keys', () async {
    when(
      () => cli.run(
        any(),
        credentials: credentials,
        timeout: any(named: 'timeout'),
      ),
    ).thenAnswer((_) async => output({}));

    await repository.deleteFiles('assets', [
      for (var i = 0; i < 2500; i++) 'k$i',
    ]);

    final batches = [
      for (final c in calls())
        (jsonDecode(c.args.last) as Map)['Objects'] as List,
    ];
    expect(batches.map((b) => b.length), [1000, 1000, 500]);
  });

  test('objects S3 refused to delete raise an error', () async {
    when(
      () => cli.run(
        any(),
        credentials: credentials,
        timeout: any(named: 'timeout'),
      ),
    ).thenAnswer(
      (_) async => output({
        'Errors': [
          {'Key': 'a', 'Code': 'AccessDenied'},
        ],
      }),
    );

    expect(
      repository.deleteFiles('assets', ['a', 'b']),
      throwsA(isA<CliAccessDeniedException>()),
    );
  });

  test('nothing runs without a session', () {
    final signedOut = S3Repository(cli: cli, credentials: () => null);
    expect(signedOut.listBuckets, throwsStateError);
  });
}
