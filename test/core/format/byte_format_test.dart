import 'package:aws_desktop/core/format/byte_format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('sizes use 1024 steps', () {
    expect(formatBytes(0), '0 B');
    expect(formatBytes(1023), '1023 B');
    expect(formatBytes(1536), '1.5 KB');
    expect(formatBytes(184 * 1024 * 1024), '184 MB');
    expect(formatBytes(3 * 1024 * 1024 * 1024), '3.0 GB');
  });
}
