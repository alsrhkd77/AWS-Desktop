import 'package:aws_desktop/core/aws_config/aws_config_files.dart';
import 'package:aws_desktop/core/aws_config/ini_document.dart';
import 'package:aws_desktop/features/auth/data/profile_repository.dart';
import 'package:aws_desktop/features/auth/domain/aws_profile.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final snapshot = AwsConfigSnapshot(
    config: IniDocument.parse('''
[profile dev-admin]
region = ap-northeast-2
mfa_serial = arn:aws:iam::123456789012:mfa/min

[profile prod-role]
role_arn = arn:aws:iam::210987654321:role/team/Admin
source_profile = dev-admin
mfa_serial = arn:aws:iam::123456789012:mfa/min

[profile plain-role]
role_arn = arn:aws:iam::210987654321:role/ReadOnly
source_profile = ci

[profile org-sso]
sso_session = org
sso_account_id = 123456789012
sso_role_name = Dev

[sso-session org]
sso_start_url = https://my-org.awsapps.com/start
'''),
    credentials: IniDocument.parse('''
[dev-admin]
aws_access_key_id = AKIA
aws_secret_access_key = secret

[ci]
aws_access_key_id = AKIA2
aws_secret_access_key = secret2
region = us-east-1
'''),
  );

  AwsProfile classify(String name) =>
      ProfileRepository.classify(snapshot, name);

  test('lists profiles from both files', () {
    expect(snapshot.profileNames, {
      'dev-admin',
      'prod-role',
      'plain-role',
      'org-sso',
      'ci',
    });
  });

  test('keys with mfa_serial need an MFA code', () {
    expect(
      classify('dev-admin'),
      const IamMfaProfile(
        name: 'dev-admin',
        region: 'ap-northeast-2',
        mfaSerial: 'arn:aws:iam::123456789012:mfa/min',
      ),
    );
  });

  test('a role with its own mfa_serial is Role+MFA and inherits region', () {
    final profile = classify('prod-role') as RoleMfaProfile;
    expect(profile.sourceProfile, 'dev-admin');
    expect(profile.roleName, 'Admin');
    expect(profile.region, 'ap-northeast-2');
  });

  test('a role without MFA and plain keys are used directly', () {
    expect(classify('plain-role'), isA<DirectProfile>());
    expect(
      classify('ci'),
      const DirectProfile(name: 'ci', region: 'us-east-1'),
    );
  });

  test('sso_session resolves the start URL', () {
    final profile = classify('org-sso') as SsoProfile;
    expect(profile.startUrl, 'https://my-org.awsapps.com/start');
    expect(profile.host, 'my-org.awsapps.com');
    expect(profile.accountId, '123456789012');
  });
}
