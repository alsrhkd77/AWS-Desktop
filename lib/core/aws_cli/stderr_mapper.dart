import 'cli_exception.dart';

/// Turns CLI stderr output into a [CliException].
abstract final class StderrMapper {
  // "An error occurred (AccessDenied) when calling the ListObjectsV2 operation: ..."
  static final _apiError = RegExp(
    r'An error occurred \(([^)]+)\) when calling the (\w+) operation:?\s*(.*)',
    dotAll: true,
  );

  static const _expired = {
    'ExpiredToken',
    'ExpiredTokenException',
    'RequestExpired',
    'TokenRefreshRequired',
  };
  static const _denied = {
    'AccessDenied',
    'AccessDeniedException',
    'UnauthorizedOperation',
    'AllAccessDisabled',
    '403',
    'Forbidden',
  };
  static const _notFound = {'NoSuchBucket', 'NoSuchKey', '404', 'NotFound'};
  static const _invalidCredentials = {
    'InvalidClientTokenId',
    'SignatureDoesNotMatch',
    'InvalidAccessKeyId',
    'UnrecognizedClientException',
  };

  static CliException map(int exitCode, String stderr) {
    final text = stderr.trim();
    final api = _apiError.firstMatch(text);
    if (api != null) {
      final code = api[1]!;
      final operation = api[2]!;
      final message = api[3]!.trim();
      if (message.contains('MultiFactorAuthentication')) {
        return CliInvalidMfaException(
          code: code,
          operation: operation,
          message: message,
          exitCode: exitCode,
          stderr: text,
        );
      }
      if (_expired.contains(code)) {
        return CliExpiredTokenException(
          code: code,
          operation: operation,
          message: message,
          exitCode: exitCode,
          stderr: text,
        );
      }
      if (_denied.contains(code)) {
        return CliAccessDeniedException(
          code: code,
          operation: operation,
          message: message,
          exitCode: exitCode,
          stderr: text,
        );
      }
      if (_notFound.contains(code)) {
        return CliResourceNotFoundException(
          code: code,
          operation: operation,
          message: message,
          exitCode: exitCode,
          stderr: text,
        );
      }
      if (_invalidCredentials.contains(code)) {
        return CliInvalidCredentialsException(
          code: code,
          operation: operation,
          message: message,
          exitCode: exitCode,
          stderr: text,
        );
      }
      return CliUnknownException(
        code: code,
        operation: operation,
        message: message,
        exitCode: exitCode,
        stderr: text,
      );
    }

    final lower = text.toLowerCase();
    if (lower.contains('could not be found') && lower.contains('profile')) {
      return CliProfileNotFoundException(
        message: _firstLine(text),
        exitCode: exitCode,
        stderr: text,
      );
    }
    if (lower.contains('sso') &&
        (lower.contains('expired') || lower.contains('error loading sso'))) {
      return CliExpiredTokenException(
        code: 'SsoTokenExpired',
        message: _firstLine(text),
        exitCode: exitCode,
        stderr: text,
      );
    }
    if (lower.contains('could not connect to the endpoint') ||
        lower.contains('connect timeout') ||
        lower.contains('name resolution')) {
      return CliNetworkException(
        message: _firstLine(text),
        exitCode: exitCode,
        stderr: text,
      );
    }
    return CliUnknownException(
      message: _firstLine(text),
      exitCode: exitCode,
      stderr: text,
    );
  }

  static String _firstLine(String text) {
    final line = text
        .split('\n')
        .firstWhere((l) => l.trim().isNotEmpty, orElse: () => '');
    return line.trim();
  }
}
