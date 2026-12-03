import 'package:equatable/equatable.dart';

/// How a CLI call gets its AWS credentials.
sealed class CredentialContext extends Equatable {
  const CredentialContext();

  /// Extra arguments for the call.
  List<String> get args => const [];

  /// Environment variables for the call. Credential-related variables from
  /// the parent environment are removed first.
  Map<String, String> get environment => const {};
}

/// Uses a named profile from `~/.aws`.
final class ProfileCredentials extends CredentialContext {
  const ProfileCredentials(this.profile, {this.region});

  final String profile;
  final String? region;

  @override
  List<String> get args => [
    '--profile',
    profile,
    if (region != null) ...['--region', region!],
  ];

  @override
  List<Object?> get props => [profile, region];

  @override
  String toString() => 'ProfileCredentials($profile)';
}

/// Uses temporary credentials kept only in this app's memory.
final class EnvironmentCredentials extends CredentialContext {
  const EnvironmentCredentials({
    required this.accessKeyId,
    required this.secretAccessKey,
    required this.sessionToken,
    this.region,
  });

  final String accessKeyId;
  final String secretAccessKey;
  final String sessionToken;
  final String? region;

  @override
  Map<String, String> get environment => {
    'AWS_ACCESS_KEY_ID': accessKeyId,
    'AWS_SECRET_ACCESS_KEY': secretAccessKey,
    'AWS_SESSION_TOKEN': sessionToken,
    if (region != null) ...{
      'AWS_REGION': region!,
      'AWS_DEFAULT_REGION': region!,
    },
  };

  @override
  List<Object?> get props => [
    accessKeyId,
    secretAccessKey,
    sessionToken,
    region,
  ];

  /// Never prints the secret values.
  @override
  String toString() => 'EnvironmentCredentials(****)';
}
