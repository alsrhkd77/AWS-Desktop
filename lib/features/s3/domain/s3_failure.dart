import '../../../core/aws_cli/cli_exception.dart';

/// Why an S3 call failed, as far as the screen cares.
enum S3Failure {
  accessDenied,
  notFound,
  expired,
  network,
  unknown;

  static S3Failure from(Object error) => switch (error) {
    CliAccessDeniedException() => accessDenied,
    CliResourceNotFoundException() => notFound,
    CliExpiredTokenException() || CliInvalidCredentialsException() => expired,
    CliNetworkException() || CliTimeoutException() => network,
    _ => unknown,
  };
}
