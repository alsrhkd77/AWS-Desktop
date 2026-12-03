import 'package:aws_desktop/features/s3/data/s3_progress_parser.dart';
import 'package:aws_desktop/features/s3/domain/transfer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reads bytes, speed and remaining files', () {
    final p = S3ProgressParser.parse(
      'Completed 114.0 MiB/184.6 MiB (8.2 MiB/s) with 1 file(s) remaining   ',
    )!;
    expect(p.bytesDone, 114 * 1024 * 1024);
    expect(p.bytesTotal, (184.6 * 1024 * 1024).round());
    expect(p.bytesPerSecond, (8.2 * 1024 * 1024).round());
    expect(p.filesRemaining, 1);
    expect(p.totalIsEstimate, isFalse);
    expect(p.fraction, closeTo(0.617, 0.001));
  });

  test('folder totals still being counted are estimates', () {
    final p = S3ProgressParser.parse(
      'Completed 256.0 KiB/~1.2 MiB (512.0 KiB/s) with ~12 file(s) remaining '
      '(calculating...)',
    )!;
    expect(p.totalIsEstimate, isTrue);
    expect(p.filesRemaining, 12);
  });

  test('small sizes in bytes and no speed yet', () {
    final p = S3ProgressParser.parse(
      'Completed 1 Byte/512 Bytes with 1 file(s) remaining',
    )!;
    expect(
      p,
      const TransferProgress(bytesDone: 1, bytesTotal: 512, filesRemaining: 1),
    );
  });

  test('other output is ignored', () {
    expect(
      S3ProgressParser.parse('upload: ./a.png to s3://b/images/a.png'),
      isNull,
    );
    expect(S3ProgressParser.parse(''), isNull);
  });
}
