import 'package:equatable/equatable.dart';
import 'package:logging/logging.dart';

/// Area of the app a log entry comes from. The logger name is
/// `aws_desktop.<category>`.
enum LogCategory { app, cli, auth, s3, ui }

/// Severity shown to users. Maps the finer `package:logging` levels onto four.
enum LogLevel {
  debug('DEBUG'),
  info('INFO'),
  warning('WARN'),
  error('ERROR');

  const LogLevel(this.label);

  final String label;

  static LogLevel fromLevel(Level level) {
    if (level.value >= Level.SEVERE.value) return LogLevel.error;
    if (level.value >= Level.WARNING.value) return LogLevel.warning;
    if (level.value >= Level.INFO.value) return LogLevel.info;
    return LogLevel.debug;
  }

  static LogLevel fromLabel(String label) =>
      values.firstWhere((l) => l.label == label, orElse: () => LogLevel.info);
}

/// Structured message passed to a [Logger]: a short message plus fields.
///
/// `toString()` returns [message] so plain listeners still read well.
final class LogEvent {
  const LogEvent(this.message, [this.fields = const {}]);

  final String message;
  final Map<String, Object?> fields;

  @override
  String toString() => message;
}

/// Logging helpers that attach structured fields.
extension StructuredLogger on Logger {
  void debugEvent(String message, [Map<String, Object?> fields = const {}]) =>
      fine(LogEvent(message, fields));

  void infoEvent(String message, [Map<String, Object?> fields = const {}]) =>
      info(LogEvent(message, fields));

  void warningEvent(
    String message, {
    Map<String, Object?> fields = const {},
    Object? error,
    StackTrace? stackTrace,
  }) => warning(LogEvent(message, fields), error, stackTrace);

  void errorEvent(
    String message, {
    Map<String, Object?> fields = const {},
    Object? error,
    StackTrace? stackTrace,
  }) => severe(LogEvent(message, fields), error, stackTrace);
}

/// Loggers per [LogCategory].
abstract final class AppLog {
  static const _prefix = 'aws_desktop.';

  static final app = Logger('${_prefix}app');
  static final cli = Logger('${_prefix}cli');
  static final auth = Logger('${_prefix}auth');
  static final s3 = Logger('${_prefix}s3');
  static final ui = Logger('${_prefix}ui');

  static String categoryOf(String loggerName) => loggerName.startsWith(_prefix)
      ? loggerName.substring(_prefix.length)
      : loggerName;
}

/// One line of the JSONL log file.
final class LogEntry extends Equatable {
  const LogEntry({
    required this.time,
    required this.level,
    required this.category,
    required this.message,
    this.fields = const {},
    this.error,
    this.stackTrace,
  });

  factory LogEntry.fromRecord(LogRecord record) {
    final object = record.object;
    return LogEntry(
      time: record.time,
      level: LogLevel.fromLevel(record.level),
      category: AppLog.categoryOf(record.loggerName),
      message: object is LogEvent ? object.message : record.message,
      fields: object is LogEvent ? object.fields : const {},
      error: record.error?.toString(),
      stackTrace: record.stackTrace?.toString(),
    );
  }

  /// Returns null for a line that is not a valid entry.
  static LogEntry? tryParse(Map<String, Object?> json) {
    final time = DateTime.tryParse(json['t'] as String? ?? '');
    final message = json['msg'];
    if (time == null || message is! String) return null;
    final fields = json['f'];
    return LogEntry(
      time: time,
      level: LogLevel.fromLabel(json['l'] as String? ?? ''),
      category: json['c'] as String? ?? 'app',
      message: message,
      fields: fields is Map<String, Object?> ? fields : const {},
      error: json['err'] as String?,
      stackTrace: json['st'] as String?,
    );
  }

  final DateTime time;
  final LogLevel level;
  final String category;
  final String message;
  final Map<String, Object?> fields;
  final String? error;
  final String? stackTrace;

  Map<String, Object?> toJson() => {
    't': time.toIso8601String(),
    'l': level.label,
    'c': category,
    'msg': message,
    if (fields.isNotEmpty) 'f': fields,
    'err': ?error,
    'st': ?stackTrace,
  };

  LogEntry copyWith({
    String? message,
    Map<String, Object?>? fields,
    String? error,
    String? stackTrace,
  }) => LogEntry(
    time: time,
    level: level,
    category: category,
    message: message ?? this.message,
    fields: fields ?? this.fields,
    error: error ?? this.error,
    stackTrace: stackTrace ?? this.stackTrace,
  );

  @override
  List<Object?> get props => [
    time,
    level,
    category,
    message,
    fields,
    error,
    stackTrace,
  ];
}
