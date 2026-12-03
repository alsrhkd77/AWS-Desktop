import 'log_entry.dart';

/// Removes secrets from text before it is logged or shown.
///
/// Masked: secret access keys, session tokens, MFA codes, `AWS_*` credential
/// environment variables, credential fields in JSON and `--token-code`
/// arguments. Access key IDs keep their first and last four characters so
/// they can still be told apart.
abstract final class LogSanitizer {
  static const mask = '****';

  static final List<(RegExp, String Function(Match))> _rules = [
    // aws_secret_access_key = x, aws configure set aws_session_token x
    (
      RegExp(
        r'(aws_secret_access_key|aws_session_token|aws_security_token)(\s*[=:]?\s*)(\S+)',
        caseSensitive: false,
      ),
      (m) => '${m[1]}${m[2]}$mask',
    ),
    (
      RegExp(
        r'(AWS_SECRET_ACCESS_KEY|AWS_SESSION_TOKEN|AWS_SECURITY_TOKEN)=\S*',
      ),
      (m) => '${m[1]}=$mask',
    ),
    (
      RegExp(
        r'"(SecretAccessKey|SessionToken|accessToken|clientSecret|refreshToken)"\s*:\s*"[^"]*"',
      ),
      (m) => '"${m[1]}": "$mask"',
    ),
    (RegExp(r'(--token-code)(\s+|=)(\S+)'), (m) => '${m[1]}${m[2]}$mask'),
    (
      RegExp(r'\b(AKIA|ASIA)[A-Z0-9]{12}([A-Z0-9]{4})\b'),
      (m) => '${m[1]}${'*' * 12}${m[2]}',
    ),
    // Session tokens and other long opaque blobs.
    (RegExp(r'[A-Za-z0-9/+=]{100,}'), (m) => mask),
    // 40 character secret access keys: random, so they mix cases and digits.
    (
      RegExp(r'(?<![A-Za-z0-9/+=])[A-Za-z0-9/+]{40}(?![A-Za-z0-9/+=])'),
      (m) => _looksRandom(m[0]!) ? mask : m[0]!,
    ),
  ];

  static final _secretKeyName = RegExp(
    r'secret|token|password|credential|mfa_?code',
    caseSensitive: false,
  );

  static bool _looksRandom(String s) =>
      s.contains(RegExp('[a-z]')) &&
      s.contains(RegExp('[A-Z]')) &&
      s.contains(RegExp('[0-9]'));

  static String sanitize(String input) {
    var out = input;
    for (final (pattern, replace) in _rules) {
      out = out.replaceAllMapped(pattern, replace);
    }
    return out;
  }

  /// Sanitizes a structured value. Values under secret-looking keys are
  /// replaced entirely.
  static Object? sanitizeValue(Object? value, {String? key}) {
    if (key != null && _secretKeyName.hasMatch(key) && value != null) {
      return mask;
    }
    return switch (value) {
      String s => sanitize(s),
      Map<Object?, Object?> m => {
        for (final e in m.entries)
          e.key.toString(): sanitizeValue(e.value, key: e.key.toString()),
      },
      Iterable<Object?> l => [for (final v in l) sanitizeValue(v)],
      num() || bool() || null => value,
      _ => sanitize(value.toString()),
    };
  }

  static LogEntry sanitizeEntry(LogEntry entry) => entry.copyWith(
    message: sanitize(entry.message),
    fields: entry.fields.isEmpty
        ? null
        : sanitizeValue(entry.fields)! as Map<String, Object?>,
    error: entry.error == null ? null : sanitize(entry.error!),
    stackTrace: entry.stackTrace == null ? null : sanitize(entry.stackTrace!),
  );

  static final _accountId = RegExp(r'(?<!\d)\d{12}(?!\d)');
  static final _s3Uri = RegExp(r's3://([^/\s"]+)');
  static final _s3Arn = RegExp(r'arn:aws:s3:::([^/\s"]+)');
  static final _bucketField = RegExp(r'"bucket"\s*:\s*"[^"]*"');

  /// Hides account IDs and bucket names, for exports the user chooses to
  /// share outside their organization.
  static String maskIdentifiers(String input) => input
      .replaceAll(_accountId, '<account>')
      .replaceAll(_s3Uri, 's3://<bucket>')
      .replaceAll(_s3Arn, 'arn:aws:s3:::<bucket>')
      .replaceAll(_bucketField, '"bucket": "<bucket>"');
}
