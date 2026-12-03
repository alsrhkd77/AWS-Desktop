import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';

import 'jsonl_file_sink.dart';
import 'log_entry.dart';
import 'log_sanitizer.dart';

/// Connects `package:logging` to the JSONL file sink.
///
/// Every record is sanitized before it is written, so no secret reaches the
/// disk even if a caller forgets to mask it.
final class AppLogging {
  AppLogging._(this._sink);

  final JsonlFileSink _sink;
  StreamSubscription<LogRecord>? _subscription;

  Directory get directory => _sink.directory;

  static AppLogging start({
    required Directory directory,
    required bool debug,
    DateTime Function()? clock,
  }) {
    final logging = AppLogging._(
      JsonlFileSink(directory: directory, clock: clock),
    );
    logging._sink.open();
    setDebug(debug);
    logging._subscription = Logger.root.onRecord.listen(logging._write);
    return logging;
  }

  /// DEBUG records are kept only while debug logging is on.
  static void setDebug(bool enabled) {
    Logger.root.level = enabled ? Level.ALL : Level.INFO;
  }

  void _write(LogRecord record) {
    final entry = LogSanitizer.sanitizeEntry(LogEntry.fromRecord(record));
    _sink.write(entry);
    if (kDebugMode) {
      debugPrint(
        '${entry.level.label} ${entry.category} ${entry.message}'
        '${entry.fields.isEmpty ? '' : ' ${entry.fields}'}'
        '${entry.error == null ? '' : ' ${entry.error}'}',
      );
    }
  }

  /// Number of log files and their total size, for the delete-all dialog.
  (int count, int bytes) usage() {
    var bytes = 0;
    final files = _sink.files();
    for (final f in files) {
      try {
        bytes += f.lengthSync();
      } on FileSystemException {
        // Removed while counting.
      }
    }
    return (files.length, bytes);
  }

  /// Closes the current file, deletes every log file, then starts a new one.
  void deleteAll() {
    _sink.close();
    for (final f in _sink.files()) {
      try {
        f.deleteSync();
      } on FileSystemException {
        // Locked by another process; it will be pruned later.
      }
    }
    _sink.open();
  }

  Future<void> close() async {
    await _subscription?.cancel();
    _subscription = null;
    _sink.close();
  }
}
