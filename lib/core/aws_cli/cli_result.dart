import 'dart:convert';

/// Output of a successful AWS CLI call.
final class CliResult {
  const CliResult({
    required this.exitCode,
    required this.stdout,
    required this.stderr,
    required this.duration,
  });

  final int exitCode;
  final String stdout;
  final String stderr;
  final Duration duration;

  /// Parses stdout as a JSON object. Empty output gives an empty map.
  Map<String, Object?> json() {
    final text = stdout.trim();
    if (text.isEmpty) return const {};
    final decoded = jsonDecode(text);
    if (decoded is Map<String, Object?>) return decoded;
    throw const FormatException('AWS CLI output is not a JSON object');
  }
}

enum CliInvocationState { running, succeeded, failed }

/// A CLI call as seen by the command history: started, then finished.
///
/// [display] is already masked; it is safe to show and log.
final class CliInvocation {
  const CliInvocation({
    required this.id,
    required this.display,
    required this.startedAt,
    this.state = CliInvocationState.running,
    this.duration,
    this.exitCode,
    this.errorCode,
    this.credentialsExpired = false,
  });

  final int id;
  final String display;
  final DateTime startedAt;
  final CliInvocationState state;
  final Duration? duration;
  final int? exitCode;

  /// AWS error code or exception kind for failed calls.
  final String? errorCode;

  /// The call failed because the session or SSO token expired.
  final bool credentialsExpired;

  CliInvocation finish({
    required CliInvocationState state,
    required Duration duration,
    int? exitCode,
    String? errorCode,
    bool credentialsExpired = false,
  }) => CliInvocation(
    id: id,
    display: display,
    startedAt: startedAt,
    state: state,
    duration: duration,
    exitCode: exitCode,
    errorCode: errorCode,
    credentialsExpired: credentialsExpired,
  );
}
