import 'dart:io';

import 'package:aws_desktop/core/aws_cli/aws_cli_locator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  ProcessResult result(String stdout, {String stderr = '', int code = 0}) =>
      ProcessResult(1, code, stdout, stderr);

  AwsCliLocator locator({
    required String os,
    required Map<String, String> env,
    Set<String> existing = const {},
    ProcessResult? version,
    List<String>? ran,
  }) => AwsCliLocator(
    operatingSystem: os,
    environment: env,
    fileExists: existing.contains,
    runProcess: (exe, args) async {
      ran?.add(exe);
      return version ??
          result('aws-cli/2.22.1 Python/3.12.6 Windows/11 exe/AMD64');
    },
  );

  test('finds aws.exe on the Windows PATH first', () async {
    final ran = <String>[];
    final probe = await locator(
      os: 'windows',
      env: {'Path': r'C:\Windows;C:\Tools\aws'},
      existing: {
        r'C:\Tools\aws\aws.exe',
        r'C:\Program Files\Amazon\AWSCLIV2\aws.exe',
      },
      ran: ran,
    ).probe();
    expect(
      probe,
      const CliReady(path: r'C:\Tools\aws\aws.exe', version: '2.22.1'),
    );
    expect(ran, [r'C:\Tools\aws\aws.exe']);
  });

  test('falls back to Homebrew on macOS without PATH', () async {
    final probe = await locator(
      os: 'macos',
      env: {'HOME': '/Users/me', 'PATH': '/usr/bin:/bin'},
      existing: {'/opt/homebrew/bin/aws'},
    ).probe();
    expect(
      probe,
      isA<CliReady>().having((p) => p.path, 'path', '/opt/homebrew/bin/aws'),
    );
  });

  test('reports every searched location when nothing exists', () async {
    final probe = await locator(os: 'linux', env: {'HOME': '/home/me'}).probe();
    expect(
      probe,
      isA<CliMissing>().having((p) => p.searched, 'searched', [
        AwsCliLocator.pathLabel,
        '/usr/local/bin/aws',
        '/usr/bin/aws',
        '/snap/bin/aws',
        '/home/me/.local/bin/aws',
      ]),
    );
  });

  test('v1 prints its version to stderr and is too old', () async {
    final probe = await locator(
      os: 'linux',
      env: {'PATH': '/usr/bin'},
      existing: {'/usr/bin/aws'},
      version: result(
        '',
        stderr: 'aws-cli/1.29.0 Python/3.8.10 Linux/5.15 botocore/1.31',
      ),
    ).probe();
    expect(probe, const CliTooOld(path: '/usr/bin/aws', version: '1.29.0'));
  });

  test(
    'a configured path that does not exist is broken, not searched',
    () async {
      final probe = await locator(
        os: 'linux',
        env: {'PATH': '/usr/bin'},
        existing: {'/usr/bin/aws'},
      ).probe(configuredPath: '/opt/aws');
      expect(probe, isA<CliBroken>().having((p) => p.path, 'path', '/opt/aws'));
    },
  );

  test('non-zero exit is broken', () async {
    final probe = await locator(
      os: 'linux',
      env: {'PATH': '/usr/bin'},
      existing: {'/usr/bin/aws'},
      version: result('', stderr: 'boom', code: 1),
    ).probe();
    expect(probe, const CliBroken(path: '/usr/bin/aws', message: 'boom'));
  });
}
