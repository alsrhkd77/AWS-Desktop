import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'jsonl_file_sink.dart';
import 'log_entry.dart';

/// Reads log entries back from the JSONL files.
///
/// Parsing runs in a background isolate; the files can hold up to 50 MB.
class LogReader {
  LogReader(this.directory);

  final Directory directory;

  /// Entries newer than [since], newest first, at most [limit] of them.
  Future<List<LogEntry>> read({DateTime? since, int limit = 5000}) {
    final path = directory.path;
    return Isolate.run(
      () => readSync(Directory(path), since: since, limit: limit),
    );
  }

  static List<LogEntry> readSync(
    Directory directory, {
    DateTime? since,
    int limit = 5000,
  }) {
    final result = <LogEntry>[];
    final files = JsonlFileSink.listLogFiles(directory).reversed;
    for (final file in files) {
      final List<String> lines;
      try {
        lines = file.readAsLinesSync();
      } on FileSystemException {
        continue;
      }
      for (var i = lines.length - 1; i >= 0; i--) {
        final entry = parseLine(lines[i]);
        if (entry == null) continue;
        if (since != null && entry.time.isBefore(since)) return result;
        result.add(entry);
        if (result.length >= limit) return result;
      }
    }
    return result;
  }

  static LogEntry? parseLine(String line) {
    if (line.isEmpty) return null;
    try {
      final json = jsonDecode(line);
      return json is Map<String, Object?> ? LogEntry.tryParse(json) : null;
    } on FormatException {
      return null;
    }
  }
}
