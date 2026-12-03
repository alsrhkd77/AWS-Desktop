/// A failed AWS CLI call, classified so the UI can react to the cause.
sealed class CliException implements Exception {
  const CliException({
    this.code,
    this.operation,
    this.message = '',
    this.exitCode,
    this.stderr = '',
  });

  /// AWS error code such as `AccessDenied`, when the CLI reported one.
  final String? code;

  /// API operation such as `ListObjectsV2`.
  final String? operation;
  final String message;
  final int? exitCode;
  final String stderr;

  @override
  String toString() =>
      '$runtimeType(${[?code, ?operation, if (message.isNotEmpty) message].join(', ')})';
}

/// The `aws` executable is missing or could not be started.
final class CliNotFoundException extends CliException {
  const CliNotFoundException({super.message});
}

final class CliTimeoutException extends CliException {
  const CliTimeoutException(this.timeout) : super(message: 'timed out');

  final Duration timeout;
}

final class CliCancelledException extends CliException {
  const CliCancelledException() : super(message: 'cancelled');
}

/// Session or SSO token expired; the user has to log in again.
final class CliExpiredTokenException extends CliException {
  const CliExpiredTokenException({
    super.code,
    super.operation,
    super.message,
    super.exitCode,
    super.stderr,
  });
}

final class CliAccessDeniedException extends CliException {
  const CliAccessDeniedException({
    super.code,
    super.operation,
    super.message,
    super.exitCode,
    super.stderr,
  });
}

/// Bucket or key does not exist.
final class CliResourceNotFoundException extends CliException {
  const CliResourceNotFoundException({
    super.code,
    super.operation,
    super.message,
    super.exitCode,
    super.stderr,
  });
}

/// The MFA one-time code was rejected.
final class CliInvalidMfaException extends CliException {
  const CliInvalidMfaException({
    super.code,
    super.operation,
    super.message,
    super.exitCode,
    super.stderr,
  });
}

/// Access key is wrong, disabled or deleted.
final class CliInvalidCredentialsException extends CliException {
  const CliInvalidCredentialsException({
    super.code,
    super.operation,
    super.message,
    super.exitCode,
    super.stderr,
  });
}

final class CliProfileNotFoundException extends CliException {
  const CliProfileNotFoundException({
    super.message,
    super.exitCode,
    super.stderr,
  });
}

final class CliNetworkException extends CliException {
  const CliNetworkException({super.message, super.exitCode, super.stderr});
}

final class CliUnknownException extends CliException {
  const CliUnknownException({
    super.code,
    super.operation,
    super.message,
    super.exitCode,
    super.stderr,
  });
}
