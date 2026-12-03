import 'dart:async';

import '../../../core/aws_cli/aws_cli.dart';
import '../../../core/aws_cli/cli_command.dart';
import '../../../core/aws_cli/credential_context.dart';
import '../../../core/aws_config/aws_config_files.dart';
import '../../../core/logging/log_entry.dart';
import '../../../core/session/session.dart';
import '../../../core/session/session_store.dart';
import '../../../core/settings/app_settings.dart';
import '../domain/auth_failure.dart';
import '../domain/aws_profile.dart';

/// What `aws sso login` asks the user to do in the browser.
final class SsoPrompt {
  const SsoPrompt({this.url, this.code});

  final String? url;

  /// Shown by the device-code flow; the newer browser flow has none.
  final String? code;
}

/// An `aws sso login` waiting for the user to approve in the browser.
final class SsoLogin {
  const SsoLogin({
    required this.prompts,
    required this.session,
    required this.cancel,
  });

  final Stream<SsoPrompt> prompts;
  final Future<Session> session;
  final void Function() cancel;
}

/// Turns a profile plus what the user entered into a [Session].
class AuthRepository {
  AuthRepository({
    required this._cli,
    required this._files,
    required this._store,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final AwsCli _cli;
  final AwsConfigFiles _files;
  final SessionStore _store;
  final DateTime Function() _clock;

  /// Gets temporary credentials for an [IamMfaProfile] or [RoleMfaProfile]
  /// and keeps them where [storage] says.
  Future<Session> loginWithMfa(
    AwsProfile profile, {
    required String code,
    required Duration duration,
    required CredentialStorage storage,
  }) => _logged(profile, storage, () async {
    final (command, credentials) = switch (profile) {
      IamMfaProfile(:final mfaSerial) => (
        CliCommand(
          [
            'sts',
            'get-session-token',
            '--serial-number',
            mfaSerial,
            '--token-code',
            code,
            '--duration-seconds',
            '${duration.inSeconds}',
          ],
          secretArgIndexes: const {5},
        ),
        ProfileCredentials(profile.name, region: profile.region),
      ),
      RoleMfaProfile() => (
        CliCommand(
          [
            'sts',
            'assume-role',
            '--role-arn',
            profile.roleArn,
            '--role-session-name',
            profile.roleSessionName ??
                'aws-desktop-${_clock().millisecondsSinceEpoch}',
            '--serial-number',
            profile.mfaSerial,
            '--token-code',
            code,
            '--duration-seconds',
            '${duration.inSeconds}',
            if (profile.externalId != null) ...[
              '--external-id',
              profile.externalId!,
            ],
          ],
          secretArgIndexes: const {9},
        ),
        ProfileCredentials(profile.sourceProfile, region: profile.region),
      ),
      _ => throw ArgumentError('${profile.kind} does not use MFA'),
    };
    final json = (await _cli.run(command, credentials: credentials)).json();
    final creds = json['Credentials']! as Map<String, Object?>;
    final arn = switch (json['AssumedRoleUser']) {
      {'Arn': final String arn} => arn,
      _ => null,
    };
    return Session(
      profile: profile.name,
      kind: profile.kind,
      credentials: await _keep(
        profile,
        storage,
        accessKeyId: creds['AccessKeyId']! as String,
        secretAccessKey: creds['SecretAccessKey']! as String,
        sessionToken: creds['SessionToken']! as String,
      ),
      region: profile.region,
      expiresAt: DateTime.tryParse('${creds['Expiration']}'),
      duration: duration,
      account: _accountOf(
        arn ??
            switch (profile) {
              IamMfaProfile(:final mfaSerial) => mfaSerial,
              _ => '',
            },
      ),
      arn: arn,
    );
  });

  /// Starts `aws sso login`. The CLI opens the browser and keeps the token.
  SsoLogin loginSso(SsoProfile profile) {
    final run = _cli.start(
      const CliCommand(['sso', 'login'], jsonOutput: false),
      credentials: ProfileCredentials(profile.name),
    );
    final prompts = StreamController<SsoPrompt>();
    String? url;
    String? code;
    final lines = run.lines.listen((line) {
      final text = line.trim();
      url ??= _url.firstMatch(text)?[0];
      if (_userCode.hasMatch(text)) code = text;
      prompts.add(SsoPrompt(url: url, code: code));
    });
    final session = _logged(profile, null, () async {
      try {
        await run.result;
      } finally {
        await lines.cancel();
        await prompts.close();
      }
      return Session(
        profile: profile.name,
        kind: ProfileKind.sso,
        credentials: ProfileCredentials(profile.name, region: profile.region),
        region: profile.region,
        expiresAt: await _files.ssoTokenExpiry(profile.startUrl),
        account: profile.accountId,
      );
    });
    return SsoLogin(
      prompts: prompts.stream,
      session: session,
      cancel: run.cancel,
    );
  }

  /// Checks that a [DirectProfile] works and starts a session with it.
  Future<Session> connect(DirectProfile profile) =>
      _logged(profile, null, () async {
        final credentials = ProfileCredentials(
          profile.name,
          region: profile.region,
        );
        final identity = (await _cli.run(
          const CliCommand(['sts', 'get-caller-identity']),
          credentials: credentials,
        )).json();
        return Session(
          profile: profile.name,
          kind: ProfileKind.direct,
          credentials: credentials,
          region: profile.region,
          account: identity['Account'] as String?,
          arn: identity['Arn'] as String?,
        );
      });

  Future<CredentialContext> _keep(
    AwsProfile profile,
    CredentialStorage storage, {
    required String accessKeyId,
    required String secretAccessKey,
    required String sessionToken,
  }) async {
    if (storage == CredentialStorage.memory) {
      return EnvironmentCredentials(
        accessKeyId: accessKeyId,
        secretAccessKey: secretAccessKey,
        sessionToken: sessionToken,
        region: profile.region,
      );
    }
    final target = '${profile.name}-mfa';
    final created = await _store.createdProfiles();
    if (!created.contains(target) &&
        (await _files.read()).profileNames.contains(target)) {
      throw ProfileConflictException(target);
    }
    // Recorded first, so a partly written profile can still be cleaned up.
    await _store.saveCreatedProfiles({...created, target});
    final values = [
      ('aws_access_key_id', accessKeyId, true),
      ('aws_secret_access_key', secretAccessKey, true),
      ('aws_session_token', sessionToken, true),
      if (profile.region != null) ('region', profile.region!, false),
    ];
    for (final (key, value, secret) in values) {
      await _cli.run(
        CliCommand(
          ['configure', 'set', key, value, '--profile', target],
          secretArgIndexes: secret ? const {3} : const {},
          jsonOutput: false,
        ),
      );
    }
    return ProfileCredentials(target, region: profile.region);
  }

  Future<Session> _logged(
    AwsProfile profile,
    CredentialStorage? storage,
    Future<Session> Function() login,
  ) async {
    try {
      final session = await login();
      await _store.saveLastProfile(profile.name);
      AppLog.auth.infoEvent('login succeeded', {
        'profile': profile.name,
        'kind': profile.kind.name,
        'storage': ?storage?.name,
        'expiresAt': ?session.expiresAt?.toIso8601String(),
      });
      return session;
    } on Object catch (e) {
      AppLog.auth.warningEvent(
        'login failed',
        fields: {
          'profile': profile.name,
          'kind': profile.kind.name,
          'reason': AuthFailure.from(e).name,
        },
      );
      rethrow;
    }
  }

  /// `123456789012` from `arn:aws:iam::123456789012:mfa/name`.
  static String? _accountOf(String arn) {
    final parts = arn.split(':');
    return parts.length > 4 && parts[4].isNotEmpty ? parts[4] : null;
  }

  static final _url = RegExp(r'https://\S+');
  static final _userCode = RegExp(r'^[A-Z0-9]{4}-[A-Z0-9]{4}$');
}
