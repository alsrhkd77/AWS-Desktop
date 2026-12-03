import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../logging/log_entry.dart';
import 'aws_cli.dart';
import 'cli_command.dart';
import 'cli_exception.dart';
import 'cli_result.dart';
import 'credential_context.dart';
import 'stderr_mapper.dart';

/// [AwsCli] backed by `dart:io` processes.
///
/// Arguments go straight to the executable, never through a shell, so values
/// such as S3 keys need no escaping.
class ProcessAwsCli implements AwsCli {
  ProcessAwsCli({Map<String, String>? environment})
    : _baseEnvironment = environment ?? Platform.environment;

  /// Credential variables from the user's shell that would override ours.
  static const _inheritedCredentialVars = {
    'AWS_PROFILE',
    'AWS_DEFAULT_PROFILE',
    'AWS_ACCESS_KEY_ID',
    'AWS_SECRET_ACCESS_KEY',
    'AWS_SESSION_TOKEN',
    'AWS_SECURITY_TOKEN',
  };

  final Map<String, String> _baseEnvironment;
  final _invocations = StreamController<CliInvocation>.broadcast();
  String? _executable;
  int _nextId = 1;

  @override
  Stream<CliInvocation> get invocations => _invocations.stream;

  @override
  void useExecutable(String? path) => _executable = path;

  @override
  Future<CliResult> run(
    CliCommand command, {
    CredentialContext? credentials,
    Duration timeout = const Duration(seconds: 60),
  }) => _start(command, credentials, timeout).result;

  @override
  CliRun start(CliCommand command, {CredentialContext? credentials}) =>
      _start(command, credentials, null);

  _ProcessRun _start(
    CliCommand command,
    CredentialContext? credentials,
    Duration? timeout,
  ) {
    final run = _ProcessRun();
    run.result = _execute(command, credentials, timeout, run);
    return run;
  }

  Future<CliResult> _execute(
    CliCommand command,
    CredentialContext? credentials,
    Duration? timeout,
    _ProcessRun run,
  ) async {
    final started = CliInvocation(
      id: _nextId++,
      display: command.display,
      startedAt: DateTime.now(),
    );
    final stopwatch = Stopwatch()..start();
    try {
      final executable = _executable;
      if (executable == null) {
        throw const CliNotFoundException(message: 'aws executable not set');
      }
      _invocations.add(started);
      final process = await Process.start(
        executable,
        [...command.processArgs, ...?credentials?.args],
        environment: environmentFor(credentials),
        includeParentEnvironment: false,
      );
      run.attach(process);
      final stdout = StringBuffer();
      final stderr = StringBuffer();
      final output = Future.wait([
        _pump(process.stdout, stdout, run),
        _pump(process.stderr, stderr, run),
      ]);
      var exit = process.exitCode;
      if (timeout != null) {
        exit = exit.timeout(
          timeout,
          onTimeout: () {
            process.kill();
            throw CliTimeoutException(timeout);
          },
        );
      }
      final exitCode = await exit;
      await output;
      if (run.cancelled) throw const CliCancelledException();
      final result = CliResult(
        exitCode: exitCode,
        stdout: stdout.toString(),
        stderr: stderr.toString(),
        duration: stopwatch.elapsed,
      );
      if (exitCode != 0) {
        throw StderrMapper.map(exitCode, result.stderr);
      }
      _finish(started, stopwatch.elapsed, exitCode: exitCode);
      return result;
    } on ProcessException catch (e) {
      final error = CliNotFoundException(message: e.message);
      _finish(started, stopwatch.elapsed, error: error);
      throw error;
    } on CliNotFoundException {
      // No executable: nothing was started, so nothing to report.
      rethrow;
    } on CliException catch (e) {
      _finish(started, stopwatch.elapsed, exitCode: e.exitCode, error: e);
      rethrow;
    } finally {
      run.close();
    }
  }

  static Future<void> _pump(
    Stream<List<int>> stream,
    StringBuffer buffer,
    _ProcessRun run,
  ) => stream.transform(_decoder).transform(const LineSplitter()).forEach((
    line,
  ) {
    buffer.writeln(line);
    run.emit(line);
  });

  /// The child environment: the parent's, minus inherited credentials, plus
  /// UTF-8 output and the call's own credentials.
  Map<String, String> environmentFor(CredentialContext? credentials) => {
    for (final e in _baseEnvironment.entries)
      if (!_inheritedCredentialVars.contains(e.key.toUpperCase()))
        e.key: e.value,
    'AWS_PAGER': '',
    'PYTHONUTF8': '1',
    'PYTHONIOENCODING': 'utf-8',
    ...?credentials?.environment,
  };

  void _finish(
    CliInvocation started,
    Duration duration, {
    int? exitCode,
    CliException? error,
  }) {
    final finished = started.finish(
      state: error == null
          ? CliInvocationState.succeeded
          : CliInvocationState.failed,
      duration: duration,
      exitCode: exitCode,
      errorCode: error == null ? null : (error.code ?? _kind(error)),
      credentialsExpired: error is CliExpiredTokenException,
    );
    if (!_invocations.isClosed) _invocations.add(finished);

    final fields = {
      'command': started.display,
      'exitCode': exitCode,
      'ms': duration.inMilliseconds,
      if (error != null) 'error': finished.errorCode,
    };
    if (error == null) {
      AppLog.cli.infoEvent('aws call finished', fields);
    } else {
      AppLog.cli.warningEvent(
        'aws call failed',
        fields: {...fields, 'stderr': error.stderr},
      );
    }
  }

  static String _kind(CliException e) => switch (e) {
    CliNotFoundException() => 'NotFound',
    CliTimeoutException() => 'Timeout',
    CliCancelledException() => 'Cancelled',
    CliNetworkException() => 'Network',
    CliProfileNotFoundException() => 'ProfileNotFound',
    _ => 'Error',
  };

  static const _decoder = Utf8Decoder(allowMalformed: true);

  @override
  Future<void> dispose() => _invocations.close();
}

final class _ProcessRun implements CliRun {
  final _lines = StreamController<String>.broadcast();
  Process? _process;
  bool cancelled = false;

  @override
  late final Future<CliResult> result;

  @override
  Stream<String> get lines => _lines.stream;

  void attach(Process process) {
    _process = process;
    if (cancelled) process.kill();
  }

  void emit(String line) {
    if (!_lines.isClosed) _lines.add(line);
  }

  void close() => unawaited(_lines.close());

  @override
  void cancel() {
    cancelled = true;
    _process?.kill();
  }
}
