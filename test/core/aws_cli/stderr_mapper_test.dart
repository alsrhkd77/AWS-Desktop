import 'package:aws_desktop/core/aws_cli/cli_exception.dart';
import 'package:aws_desktop/core/aws_cli/stderr_mapper.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  CliException map(String stderr) => StderrMapper.map(254, '\n$stderr\n');

  test('access denied keeps code and operation', () {
    final e = map(
      'An error occurred (AccessDenied) when calling the ListObjectsV2 '
      'operation: User is not authorized',
    );
    expect(e, isA<CliAccessDeniedException>());
    expect(e.code, 'AccessDenied');
    expect(e.operation, 'ListObjectsV2');
    expect(e.exitCode, 254);
  });

  test('wrong MFA code', () {
    final e = map(
      'An error occurred (AccessDenied) when calling the GetSessionToken '
      'operation: MultiFactorAuthentication failed with invalid MFA one time pass code.',
    );
    expect(e, isA<CliInvalidMfaException>());
  });

  test('expired session token', () {
    final e = map(
      'An error occurred (ExpiredToken) when calling the ListBuckets '
      'operation: The provided token has expired.',
    );
    expect(e, isA<CliExpiredTokenException>());
  });

  test('missing key from s3 cp', () {
    final e = map(
      'fatal error: An error occurred (404) when calling the HeadObject '
      'operation: Key "a.png" does not exist',
    );
    expect(e, isA<CliResourceNotFoundException>());
  });

  test('invalid access key', () {
    final e = map(
      'An error occurred (InvalidClientTokenId) when calling the '
      'GetCallerIdentity operation: The security token included in the request is invalid.',
    );
    expect(e, isA<CliInvalidCredentialsException>());
  });

  test('unknown profile', () {
    expect(
      map('The config profile (nope) could not be found'),
      isA<CliProfileNotFoundException>(),
    );
  });

  test('expired SSO session', () {
    expect(
      map(
        'Error when retrieving token from sso: Token has expired and refresh failed',
      ),
      isA<CliExpiredTokenException>(),
    );
  });

  test('network failure', () {
    expect(
      map(
        'Could not connect to the endpoint URL: "https://sts.amazonaws.com/"',
      ),
      isA<CliNetworkException>(),
    );
  });

  test('anything else is unknown with the first line as message', () {
    final e = map('something odd\nsecond line');
    expect(e, isA<CliUnknownException>());
    expect(e.message, 'something odd');
  });
}
