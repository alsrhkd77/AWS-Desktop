import '../../../core/aws_cli/cli_exception.dart';

/// Why a login failed, in terms the login screen can explain.
enum AuthFailure {
  invalidMfa,
  invalidCredentials,
  accessDenied,

  /// The role does not allow a session that long.
  durationTooLong,
  expired,
  profileNotFound,

  /// A `<profile>-mfa` profile the user made already exists.
  profileConflict,
  network,
  timeout,
  cancelled,
  cliMissing,
  unknown;

  static AuthFailure from(Object error) => switch (error) {
    ProfileConflictException() => profileConflict,
    CliInvalidMfaException() => invalidMfa,
    CliInvalidCredentialsException() => invalidCredentials,
    CliAccessDeniedException() => accessDenied,
    CliExpiredTokenException() => expired,
    CliProfileNotFoundException() => profileNotFound,
    CliNetworkException() => network,
    CliTimeoutException() => timeout,
    CliCancelledException() => cancelled,
    CliNotFoundException() => cliMissing,
    CliException(code: 'ValidationError', :final message)
        when message.contains('DurationSeconds') =>
      durationTooLong,
    _ => unknown,
  };
}

/// File storage would overwrite a profile the app did not create.
final class ProfileConflictException implements Exception {
  const ProfileConflictException(this.profile);

  final String profile;

  @override
  String toString() => 'ProfileConflictException($profile)';
}
