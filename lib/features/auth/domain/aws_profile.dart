import 'package:equatable/equatable.dart';

import '../../../core/session/session.dart';

/// A profile from `~/.aws`, classified by how it logs in.
sealed class AwsProfile extends Equatable {
  const AwsProfile({required this.name, this.region});

  final String name;
  final String? region;

  ProfileKind get kind;

  @override
  List<Object?> get props => [name, region];
}

/// Long-term IAM keys that need an MFA code.
final class IamMfaProfile extends AwsProfile {
  const IamMfaProfile({
    required super.name,
    super.region,
    required this.mfaSerial,
  });

  final String mfaSerial;

  @override
  ProfileKind get kind => ProfileKind.iamMfa;

  @override
  List<Object?> get props => [...super.props, mfaSerial];
}

/// A role assumed with the keys of [sourceProfile] and an MFA code.
final class RoleMfaProfile extends AwsProfile {
  const RoleMfaProfile({
    required super.name,
    super.region,
    required this.roleArn,
    required this.sourceProfile,
    required this.mfaSerial,
    this.roleSessionName,
    this.externalId,
  });

  final String roleArn;
  final String sourceProfile;
  final String mfaSerial;
  final String? roleSessionName;
  final String? externalId;

  /// `Admin` for `arn:aws:iam::123456789012:role/path/Admin`.
  String get roleName => roleArn.split('/').last;

  @override
  ProfileKind get kind => ProfileKind.roleMfa;

  @override
  List<Object?> get props => [
    ...super.props,
    roleArn,
    sourceProfile,
    mfaSerial,
    roleSessionName,
    externalId,
  ];
}

/// IAM Identity Center. The CLI keeps the token after `aws sso login`.
final class SsoProfile extends AwsProfile {
  const SsoProfile({
    required super.name,
    super.region,
    required this.startUrl,
    this.accountId,
    this.roleName,
  });

  final String startUrl;
  final String? accountId;
  final String? roleName;

  /// `my-org.awsapps.com` for display.
  String get host => Uri.tryParse(startUrl)?.host ?? startUrl;

  @override
  ProfileKind get kind => ProfileKind.sso;

  @override
  List<Object?> get props => [...super.props, startUrl, accountId, roleName];
}

/// Usable as is: access keys, a role without MFA, a credential process.
final class DirectProfile extends AwsProfile {
  const DirectProfile({required super.name, super.region});

  @override
  ProfileKind get kind => ProfileKind.direct;
}
