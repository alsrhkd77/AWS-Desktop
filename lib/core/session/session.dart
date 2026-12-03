import 'package:equatable/equatable.dart';

import '../aws_cli/credential_context.dart';

/// How a profile authenticates.
enum ProfileKind {
  /// IAM user keys plus an MFA code (`sts get-session-token`).
  iamMfa,

  /// A role assumed with an MFA code (`sts assume-role`).
  roleMfa,

  /// IAM Identity Center (`sso login`).
  sso,

  /// Anything the CLI can use directly, such as access keys.
  direct,
}

/// The logged-in profile and the credentials every CLI call uses.
final class Session extends Equatable {
  const Session({
    required this.profile,
    required this.kind,
    required this.credentials,
    this.region,
    this.expiresAt,
    this.duration,
    this.account,
    this.arn,
  });

  /// The profile the user picked, as listed on the login screen.
  final String profile;
  final ProfileKind kind;
  final CredentialContext credentials;
  final String? region;

  /// Null when the credentials do not expire on a known schedule.
  final DateTime? expiresAt;

  /// The session length the user chose, reused when re-authenticating.
  final Duration? duration;
  final String? account;
  final String? arn;

  /// Whether the credentials outlive the app. Memory credentials don't, so
  /// they are never saved.
  bool get persistable => credentials is ProfileCredentials;

  bool isExpiredAt(DateTime now) =>
      expiresAt != null && !expiresAt!.isAfter(now);

  /// Saved form. Holds a profile name, never a secret.
  Map<String, Object?> toJson() => {
    'profile': profile,
    'kind': kind.name,
    'credentialProfile': (credentials as ProfileCredentials).profile,
    'region': ?region,
    'expiresAt': ?expiresAt?.toUtc().toIso8601String(),
    'durationSeconds': ?duration?.inSeconds,
    'account': ?account,
    'arn': ?arn,
  };

  static Session? fromJson(Map<String, Object?> json) {
    final profile = json['profile'];
    final kind = ProfileKind.values.asNameMap()[json['kind']];
    final credentialProfile = json['credentialProfile'];
    if (profile is! String || kind == null || credentialProfile is! String) {
      return null;
    }
    final region = json['region'] as String?;
    final expiresAt = json['expiresAt'];
    final seconds = json['durationSeconds'];
    return Session(
      profile: profile,
      kind: kind,
      credentials: ProfileCredentials(credentialProfile, region: region),
      region: region,
      expiresAt: expiresAt is String ? DateTime.tryParse(expiresAt) : null,
      duration: seconds is int ? Duration(seconds: seconds) : null,
      account: json['account'] as String?,
      arn: json['arn'] as String?,
    );
  }

  @override
  List<Object?> get props => [
    profile,
    kind,
    credentials,
    region,
    expiresAt,
    duration,
    account,
    arn,
  ];
}
