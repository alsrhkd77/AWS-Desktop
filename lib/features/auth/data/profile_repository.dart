import '../../../core/aws_config/aws_config_files.dart';
import '../../../core/session/session_store.dart';
import '../domain/aws_profile.dart';

/// Lists the profiles in `~/.aws`, leaving out the ones this app created.
class ProfileRepository {
  ProfileRepository({required this._files, required this._store});

  final AwsConfigFiles _files;
  final SessionStore _store;

  Future<List<AwsProfile>> load() async {
    final snapshot = await _files.read();
    final created = await _store.createdProfiles();
    final names = snapshot.profileNames.difference(created).toList()..sort();
    return [for (final name in names) classify(snapshot, name)];
  }

  /// Decides how [name] logs in, following the CLI's own rules: a profile
  /// with `role_arn` assumes that role, and only its own `mfa_serial` makes
  /// the CLI ask for a code.
  static AwsProfile classify(AwsConfigSnapshot snapshot, String name) {
    final values = snapshot.profile(name);
    final region = values['region'];
    final sessionName = values['sso_session'];
    final session = sessionName == null
        ? null
        : snapshot.ssoSession(sessionName);
    final startUrl = values['sso_start_url'] ?? session?['sso_start_url'];
    if (startUrl != null) {
      return SsoProfile(
        name: name,
        region: region,
        startUrl: startUrl,
        accountId: values['sso_account_id'],
        roleName: values['sso_role_name'],
      );
    }
    final mfaSerial = values['mfa_serial'];
    final roleArn = values['role_arn'];
    final source = values['source_profile'];
    if (roleArn != null) {
      if (mfaSerial != null && source != null) {
        return RoleMfaProfile(
          name: name,
          region: region ?? snapshot.profile(source)['region'],
          roleArn: roleArn,
          sourceProfile: source,
          mfaSerial: mfaSerial,
          roleSessionName: values['role_session_name'],
          externalId: values['external_id'],
        );
      }
      return DirectProfile(name: name, region: region);
    }
    if (mfaSerial != null) {
      return IamMfaProfile(name: name, region: region, mfaSerial: mfaSerial);
    }
    return DirectProfile(name: name, region: region);
  }
}
