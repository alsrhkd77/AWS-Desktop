import 'package:aws_desktop/core/logging/log_entry.dart';
import 'package:aws_desktop/core/logging/log_sanitizer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const secret = 'wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY';
  final token = 'IQoJb3JpZ2luX2VjE${'A1b2C3d4' * 20}';

  group('LogSanitizer.sanitize', () {
    test('masks configure set arguments', () {
      final out = LogSanitizer.sanitize(
        'aws configure set aws_secret_access_key $secret --profile dev-mfa',
      );
      expect(out, isNot(contains(secret)));
      expect(out, contains('aws_secret_access_key ****'));
      expect(out, contains('--profile dev-mfa'));
    });

    test('masks credentials file lines', () {
      final out = LogSanitizer.sanitize('aws_session_token = $token');
      expect(out, 'aws_session_token = ****');
    });

    test('masks credential environment variables', () {
      final out = LogSanitizer.sanitize(
        'AWS_SECRET_ACCESS_KEY=$secret AWS_SESSION_TOKEN=$token',
      );
      expect(out, isNot(contains(secret)));
      expect(out, isNot(contains(token)));
    });

    test('masks credential fields in JSON output', () {
      final out = LogSanitizer.sanitize(
        '{"Credentials": {"AccessKeyId": "ASIAQWERTYUIOPASDFGH", '
        '"SecretAccessKey": "$secret", "SessionToken": "$token"}}',
      );
      expect(out, isNot(contains(secret)));
      expect(out, isNot(contains(token)));
      expect(out, contains('"SecretAccessKey": "****"'));
    });

    test('masks MFA codes', () {
      final out = LogSanitizer.sanitize(
        'aws sts get-session-token --serial-number arn:aws:iam::1:mfa/me --token-code 123456',
      );
      expect(out, isNot(contains('123456')));
      expect(out, contains('arn:aws:iam::1:mfa/me'));
    });

    test('keeps the ends of access key ids', () {
      final out = LogSanitizer.sanitize('key ASIAQWERTYUIOPASDFGH');
      expect(out, 'key ASIA************DFGH');
    });

    test('masks a bare secret key but keeps ordinary paths', () {
      expect(LogSanitizer.sanitize('value $secret'), 'value ****');
      const path = 'originals/photos/vacation/summer2026abc';
      expect(LogSanitizer.sanitize(path), path);
    });
  });

  group('LogSanitizer.sanitizeEntry', () {
    test('masks values under secret-looking field names', () {
      final entry = LogEntry(
        time: DateTime(2026),
        level: LogLevel.info,
        category: 'auth',
        message: 'login',
        fields: {
          'profile': 'dev',
          'sessionToken': 'abc',
          'nested': {'secretAccessKey': 'x', 'region': 'ap-northeast-2'},
        },
      );
      final out = LogSanitizer.sanitizeEntry(entry);
      expect(out.fields['profile'], 'dev');
      expect(out.fields['sessionToken'], LogSanitizer.mask);
      expect(out.fields['nested'], {
        'secretAccessKey': LogSanitizer.mask,
        'region': 'ap-northeast-2',
      });
    });
  });

  test('maskIdentifiers hides account ids and bucket names', () {
    final out = LogSanitizer.maskIdentifiers(
      'arn:aws:iam::123456789012:user/min s3://my-bucket/a.png '
      'arn:aws:s3:::logs-archive {"bucket": "my-bucket"}',
    );
    expect(out, isNot(contains('123456789012')));
    expect(out, isNot(contains('my-bucket')));
    expect(out, isNot(contains('logs-archive')));
  });
}
