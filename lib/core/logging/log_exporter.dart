import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'log_entry.dart';
import 'log_reader.dart';
import 'log_sanitizer.dart';

/// Environment summary written at the top of an exported log.
final class DiagnosticInfo {
  const DiagnosticInfo({
    required this.appVersion,
    required this.os,
    required this.locale,
    required this.cliPath,
    required this.cliVersion,
    required this.credentialStorage,
    required this.debugLogging,
    required this.previousRunCrashed,
  });

  final String appVersion;
  final String os;
  final String locale;
  final String? cliPath;
  final String? cliVersion;
  final String credentialStorage;
  final bool debugLogging;
  final bool previousRunCrashed;

  List<String> lines(DateTime exportedAt) => [
    '# AWS-Desktop diagnostic log',
    '# exported: ${exportedAt.toIso8601String()}',
    '# app: $appVersion',
    '# os: $os',
    '# locale: $locale',
    '# aws-cli: ${cliVersion ?? 'not found'} (${cliPath ?? '-'})',
    '# credential storage: $credentialStorage',
    '# debug logging: $debugLogging',
    '# previous run crashed: $previousRunCrashed',
    '#',
  ];
}

/// Writes every log entry, oldest first, to one human-readable text file.
class LogExporter {
  LogExporter(this.directory);

  final Directory directory;

  /// Returns the number of entries written.
  Future<int> export({
    required String destination,
    required DiagnosticInfo info,
    required bool maskIdentifiers,
  }) {
    final logDir = directory.path;
    final header = info.lines(DateTime.now());
    return Isolate.run(
      () => _exportSync(logDir, destination, header, maskIdentifiers),
    );
  }

  static int _exportSync(
    String logDir,
    String destination,
    List<String> header,
    bool maskIdentifiers,
  ) {
    final entries = LogReader.readSync(
      Directory(logDir),
      limit: 1 << 30,
    ).reversed;
    final buffer = StringBuffer()..writeAll(header, '\n');
    buffer.writeln();
    var count = 0;
    for (final e in entries) {
      buffer.writeln(formatLine(e));
      count++;
    }
    var text = LogSanitizer.sanitize(buffer.toString());
    if (maskIdentifiers) text = LogSanitizer.maskIdentifiers(text);
    File(destination).writeAsStringSync(text, encoding: utf8, flush: true);
    return count;
  }

  static String formatLine(LogEntry e) {
    final b = StringBuffer()
      ..write(e.time.toIso8601String())
      ..write('  ')
      ..write(e.level.label.padRight(5))
      ..write('  ')
      ..write(e.category.padRight(4))
      ..write('  ')
      ..write(e.message);
    if (e.fields.isNotEmpty) b.write('  ${jsonEncode(e.fields)}');
    if (e.error != null) b.write('\n    error: ${e.error}');
    if (e.stackTrace != null) {
      b.write('\n    ${e.stackTrace!.trimRight().replaceAll('\n', '\n    ')}');
    }
    return b.toString();
  }
}
