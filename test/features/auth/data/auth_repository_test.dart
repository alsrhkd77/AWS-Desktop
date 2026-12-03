import 'dart:convert';

import 'package:aws_desktop/core/aws_cli/aws_cli.dart';
import 'package:aws_desktop/core/aws_cli/cli_command.dart';
import 'package:aws_desktop/core/aws_cli/cli_exception.dart';
import 'package:aws_desktop/core/aws_cli/cli_result.dart';
import 'package:aws_desktop/core/aws_cli/credential_context.dart';
import 'package:aws_desktop/core/aws_config/aws_config_files.dart';
import 'package:aws_desktop/core/aws_config/ini_document.dart';
import 'package:aws_desktop/core/session/session_store.dart';
import 'package:aws_desktop/core/settings/app_settings.dart';
import 'package:aws_desktop/features/auth/data/auth_repository.dart';
import 'package:aws_desktop/features/auth/domain/auth_failure.dart';
import 'package:aws_desktop/features/auth/domain/aws_profile.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockCli extends Mock implements AwsCli {}

class _MockFiles extends Mock implements AwsConfigFiles {}

class _MockStore extends Mock implements SessionStore {}

void main() {
  late _MockCli cli;
  late _MockFiles files;
  late _MockStore store;
  late AuthRepository auth;

  const iam = IamMfaProfile(
    name: 'dev-admin',
    region: 'ap-northeast-2',
    mfaSerial: 'arn:aws:iam::123456789012:mfa/min',
  );
  const role = RoleMfaProfile(
    name: 'prod-role',
    region: 'ap-northeast-2',
    roleArn: 'arn:aws:iam::210987654321:role/Admin',
    sourceProfile: 'dev-admin',
    mfaSerial: 'arn:aws:iam::123456789012:mfa/min',
    roleSessionName: 'me',
  );

  CliResult output(Map<String, Object?> json) => CliResult(
    exitCode: 0,
    stdout: jsonEncode(json),
    stderr: '',
    duration: Duration.zero,
  );

  const credentials = {
    'AccessKeyId': 'ASIATEMP',
    'SecretAccessKey': 'SECRET',
    'SessionToken': 'TOKEN',
    'Expiration': '2026-12-04T00:00:00+00:00',
  };

  setUpAll(() => registerFallbackValue(const CliCommand([])));

  setUp(() {
    cli = _MockCli();
    files = _MockFiles();
    store = _MockStore();
    auth = AuthRepository(cli: cli, files: files, store: store);
    when(() => store.saveLastProfile(any())).thenAnswer((_) async {});
    when(() => store.createdProfiles()).thenAnswer((_) async => {});
    when(() => store.saveCreatedProfiles(any())).thenAnswer((_) async {});
    when(() => files.read()).thenAnswer(
      (_) async => const AwsConfigSnapshot(config: {}, credentials: {}),
    );
  });

  test('IAM+MFA in memory keeps the code out of the display', () async {
    when(() => cli.run(any(), credentials: any(named: 'credentials')))
        .thenAnswer((_) async => output({'Credentials': credentials}));

    final session = await auth.loginWithMfa(
      iam,
      code: '908172',
      duration: const Duration(hours: 12),
      storage: CredentialStorage.memory,
    );

    final call = verify(
      () =>
          cli.run(captureAny(), credentials: captureAny(named: 'credentials')),
    ).captured;
    final command = call[0] as CliCommand;
    expect(command.args, containsAllInOrder(['--token-code', '908172']));
    expect(command.args, containsAllInOrder(['--duration-seconds', '43200']));
    expect(command.display, isNot(contains('908172')));
    expect(
      call[1],
      const ProfileCredentials('dev-admin', region: 'ap-northeast-2'),
    );

    expect(session.credentials, isA<EnvironmentCredentials>());
    expect(session.persistable, isFalse);
    expect(session.expiresAt, DateTime.utc(2026, 12, 4));
    expect(session.account, '123456789012');
    verify(() => store.saveLastProfile('dev-admin')).called(1);
  });

  test(
    'Role+MFA in file mode writes a -mfa profile with configure set',
    () async {
      final commands = <CliCommand>[];
      when(() => cli.run(any(), credentials: any(named: 'credentials')))
          .thenAnswer((invocation) async {
            final command = invocation.positionalArguments.first as CliCommand;
            commands.add(command);
            return command.args.first == 'sts'
                ? output({
                    'Credentials': credentials,
                    'AssumedRoleUser': {
                      'Arn': 'arn:aws:sts::210987654321:assumed-role/Admin/me',
                    },
                  })
                : output({});
          });

      final session = await auth.loginWithMfa(
        role,
        code: '654321',
        duration: const Duration(hours: 1),
        storage: CredentialStorage.file,
      );

      expect(commands.first.args.take(2), ['sts', 'assume-role']);
      verify(
        () => cli.run(
          any(),
          credentials: const ProfileCredentials(
            'dev-admin',
            region: 'ap-northeast-2',
          ),
        ),
      ).called(1);
      final writes = commands.skip(1).toList();
      expect(writes.map((c) => c.args[2]), [
        'aws_access_key_id',
        'aws_secret_access_key',
        'aws_session_token',
        'region',
      ]);
      expect(writes.every((c) => c.args.last == 'prod-role-mfa'), isTrue);
      expect(
        writes.take(3).every((c) => !c.display.contains('SECRET')),
        isTrue,
      );
      verify(() => store.saveCreatedProfiles({'prod-role-mfa'})).called(1);
      expect(
        session.credentials,
        const ProfileCredentials('prod-role-mfa', region: 'ap-northeast-2'),
      );
      expect(session.account, '210987654321');
    },
  );

  test('file mode never overwrites a -mfa profile the user made', () async {
    when(() => cli.run(any(), credentials: any(named: 'credentials')))
        .thenAnswer((_) async => output({'Credentials': credentials}));
    when(() => files.read()).thenAnswer(
      (_) async => AwsConfigSnapshot(
        config: const {},
        credentials: IniDocument.parse('[dev-admin-mfa]\na = 1\n'),
      ),
    );

    await expectLater(
      auth.loginWithMfa(
        iam,
        code: '908172',
        duration: const Duration(hours: 1),
        storage: CredentialStorage.file,
      ),
      throwsA(isA<ProfileConflictException>()),
    );
    verify(() => cli.run(any(), credentials: any(named: 'credentials')))
        .called(1);
    verifyNever(() => store.saveCreatedProfiles(any()));
  });

  test('failures map to what the login screen explains', () {
    expect(
      AuthFailure.from(
        const CliUnknownException(
          code: 'ValidationError',
          message:
              'The requested DurationSeconds exceeds the MaxSessionDuration',
        ),
      ),
      AuthFailure.durationTooLong,
    );
    expect(
      AuthFailure.from(const CliInvalidMfaException()),
      AuthFailure.invalidMfa,
    );
    expect(AuthFailure.from(StateError('x')), AuthFailure.unknown);
  });
}
