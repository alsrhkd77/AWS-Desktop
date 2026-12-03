import 'package:aws_desktop/core/aws_config/ini_document.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const config = '''
# comment
[default]
region = ap-northeast-2

[profile dev]
Region=us-east-1
s3 =
  max_concurrent_requests = 20
mfa_serial = arn:aws:iam::123456789012:mfa/min
; another comment
[sso-session org]
sso_start_url = https://my-org.awsapps.com/start
''';

  test('reads top-level values and skips nested blocks and comments', () {
    final sections = IniDocument.parse(config);
    expect(sections.keys, ['default', 'profile dev', 'sso-session org']);
    expect(sections['profile dev'], {
      'region': 'us-east-1',
      's3': '',
      'mfa_serial': 'arn:aws:iam::123456789012:mfa/min',
    });
  });

  test('removes only the named sections and keeps the rest verbatim', () {
    const text =
        '[keep]\na = 1\n\n[drop-mfa]\nb = 2\n# note\n[profile keep2]\nc = 3\n';
    expect(
      IniDocument.removeSections(text, {'drop-mfa'}),
      '[keep]\na = 1\n\n[profile keep2]\nc = 3\n',
    );
  });
}
