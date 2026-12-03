import 'dart:io';

import 'package:path/path.dart' as p;

/// A file that exists while the app runs. Finding it at startup means the
/// previous run did not exit cleanly.
final class CrashMarker {
  CrashMarker(Directory directory)
    : _file = File(p.join(directory.path, '.running'));

  final File _file;

  /// Creates the marker. Returns true when the previous run left it behind.
  bool begin() {
    final previousRunCrashed = _file.existsSync();
    try {
      _file.writeAsStringSync(DateTime.now().toIso8601String());
    } on FileSystemException {
      // Not fatal; crash detection is best effort.
    }
    return previousRunCrashed;
  }

  void end() {
    try {
      if (_file.existsSync()) _file.deleteSync();
    } on FileSystemException {
      // Next start reports a false crash at worst.
    }
  }
}
