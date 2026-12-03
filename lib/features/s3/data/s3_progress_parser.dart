import '../domain/transfer.dart';

/// Reads the progress lines `aws s3 cp` prints, such as
/// `Completed 114.0 MiB/184.6 MiB (8.2 MiB/s) with 1 file(s) remaining`.
abstract final class S3ProgressParser {
  static const _size = r'([\d.]+) (Bytes?|KiB|MiB|GiB|TiB|PiB|EiB)';
  static final _progress = RegExp(
    'Completed $_size/(~?)$_size '
    r'(?:\('
    '$_size'
    r'/s\) )?'
    r'with (~?)(\d+) file\(s\) remaining',
  );

  static const _units = {
    'Byte': 1,
    'Bytes': 1,
    'KiB': 1 << 10,
    'MiB': 1 << 20,
    'GiB': 1 << 30,
    'TiB': 1 << 40,
    'PiB': 1 << 50,
    'EiB': 1 << 60,
  };

  /// The progress in [line], or null for any other output.
  static TransferProgress? parse(String line) {
    final m = _progress.firstMatch(line);
    if (m == null) return null;
    final speed = m[6] == null ? null : _bytes(m[6]!, m[7]!);
    return TransferProgress(
      bytesDone: _bytes(m[1]!, m[2]!),
      bytesTotal: _bytes(m[4]!, m[5]!),
      totalIsEstimate: m[3] == '~' || m[8] == '~',
      bytesPerSecond: speed,
      filesRemaining: int.tryParse(m[9]!),
    );
  }

  static int _bytes(String value, String unit) =>
      ((double.tryParse(value) ?? 0) * _units[unit]!).round();
}
