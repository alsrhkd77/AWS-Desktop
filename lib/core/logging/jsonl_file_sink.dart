import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'log_entry.dart';

/// Appends log entries as JSON lines to `app-YYYYMMDD-NNN.jsonl` files.
///
/// Starts a new file each day or when the current one reaches [maxBytes].
/// Keeps files for [maxAge] and at most [maxFiles] of them. Writes are
/// synchronous so entries reach the OS even if the app crashes right after.
final class JsonlFileSink {
  JsonlFileSink({
    required this.directory,
    DateTime Function()? clock,
    this.maxBytes = 5 * 1024 * 1024,
    this.maxFiles = 10,
    this.maxAge = const Duration(days: 7),
  }) : _clock = clock ?? DateTime.now;

  static final fileNamePattern = RegExp(r'^app-(\d{8})-(\d{3})\.jsonl$');

  final Directory directory;
  final int maxBytes;
  final int maxFiles;
  final Duration maxAge;
  final DateTime Function() _clock;

  RandomAccessFile? _file;
  String? _day;
  int _bytes = 0;

  bool get isOpen => _file != null;

  void open() {
    directory.createSync(recursive: true);
    _openFor(_clock());
    // After opening, so the new file counts toward maxFiles.
    prune();
  }

  void write(LogEntry entry) {
    final file = _file;
    if (file == null) return;
    final now = _clock();
    if (_dayKey(now) != _day || _bytes >= maxBytes) {
      _rotate(now);
    }
    final bytes = utf8.encode('${jsonEncode(entry.toJson())}\n');
    try {
      _file!.writeFromSync(bytes);
      _bytes += bytes.length;
    } on FileSystemException {
      // Nowhere left to report a logging failure; drop the entry.
    }
  }

  void close() {
    try {
      _file?.closeSync();
    } on FileSystemException {
      // Already closed or the file is gone.
    }
    _file = null;
  }

  /// Log files, oldest first.
  List<File> files() => listLogFiles(directory);

  static List<File> listLogFiles(Directory directory) {
    if (!directory.existsSync()) return const [];
    final files =
        directory
            .listSync()
            .whereType<File>()
            .where((f) => fileNamePattern.hasMatch(p.basename(f.path)))
            .toList()
          ..sort((a, b) => p.basename(a.path).compareTo(p.basename(b.path)));
    return files;
  }

  /// Deletes files older than [maxAge], then the oldest beyond [maxFiles].
  void prune() {
    final cutoff = _dayKey(_clock().subtract(maxAge));
    final remaining = <File>[];
    for (final f in files()) {
      final day = fileNamePattern.firstMatch(p.basename(f.path))![1]!;
      if (day.compareTo(cutoff) < 0 && f.path != _currentPath) {
        _tryDelete(f);
      } else {
        remaining.add(f);
      }
    }
    final excess = remaining.length - maxFiles;
    for (var i = 0; i < excess; i++) {
      if (remaining[i].path != _currentPath) _tryDelete(remaining[i]);
    }
  }

  String? get _currentPath => _file?.path;

  void _rotate(DateTime now) {
    close();
    _openFor(now, forceNew: _dayKey(now) == _day);
    prune();
  }

  void _openFor(DateTime now, {bool forceNew = false}) {
    final day = _dayKey(now);
    final sameDay = files()
        .map((f) => fileNamePattern.firstMatch(p.basename(f.path))!)
        .where((m) => m[1] == day)
        .map((m) => int.parse(m[2]!))
        .fold<int>(0, (a, b) => b > a ? b : a);
    var index = sameDay == 0 ? 1 : sameDay;
    var file = File(_pathFor(day, index));
    if (forceNew || (file.existsSync() && file.lengthSync() >= maxBytes)) {
      index = sameDay + 1;
      file = File(_pathFor(day, index));
    }
    try {
      _file = file.openSync(mode: FileMode.append);
      _bytes = _file!.lengthSync();
      _day = day;
    } on FileSystemException {
      _file = null;
    }
  }

  String _pathFor(String day, int index) => p.join(
    directory.path,
    'app-$day-${index.toString().padLeft(3, '0')}.jsonl',
  );

  static String _dayKey(DateTime t) =>
      '${t.year.toString().padLeft(4, '0')}'
      '${t.month.toString().padLeft(2, '0')}'
      '${t.day.toString().padLeft(2, '0')}';

  static void _tryDelete(File f) {
    try {
      f.deleteSync();
    } on FileSystemException {
      // Locked or already removed; the next prune tries again.
    }
  }
}
