import 'package:aws_desktop/core/aws_cli/cli_command.dart';
import 'package:aws_desktop/core/aws_cli/credential_context.dart';
import 'package:aws_desktop/core/aws_cli/process_aws_cli.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('display masks secret arguments and quotes spaces', () {
    const command = CliCommand(
      [
        'configure',
        'set',
        'aws_secret_access_key',
        'SECRET',
        '--profile',
        'my profile',
      ],
      secretArgIndexes: {3},
    );
    expect(
      command.display,
      'aws configure set aws_secret_access_key **** --profile "my profile"',
    );
  });

  test('process args disable pager and auto-prompt', () {
    const command = CliCommand(['s3api', 'list-buckets']);
    expect(command.processArgs, [
      's3api',
      'list-buckets',
      '--output',
      'json',
      '--no-cli-pager',
      '--no-cli-auto-prompt',
    ]);
  });

  test('environment drops inherited credentials and adds the call\'s own', () {
    final cli = ProcessAwsCli(
      environment: {
        'PATH': '/usr/bin',
        'AWS_PROFILE': 'from-shell',
        'aws_access_key_id': 'lowercase-on-windows',
      },
    );
    final env = cli.environmentFor(
      const EnvironmentCredentials(
        accessKeyId: 'AKIA',
        secretAccessKey: 'S',
        sessionToken: 'T',
        region: 'ap-northeast-2',
      ),
    );
    expect(env['PATH'], '/usr/bin');
    expect(env.containsKey('AWS_PROFILE'), isFalse);
    expect(env.containsKey('aws_access_key_id'), isFalse);
    expect(env['AWS_ACCESS_KEY_ID'], 'AKIA');
    expect(env['AWS_REGION'], 'ap-northeast-2');
    expect(env['AWS_PAGER'], '');
  });

  test('credential contexts never print secrets', () {
    const creds = EnvironmentCredentials(
      accessKeyId: 'AKIA',
      secretAccessKey: 'S3CRET',
      sessionToken: 'T0KEN',
    );
    expect('$creds', isNot(contains('S3CRET')));
  });
}
