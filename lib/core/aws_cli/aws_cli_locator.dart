import 'dart:async';
import 'dart:io';

import 'package:equatable/equatable.dart';
import 'package:path/path.dart' as p;

/// Result of looking for a usable AWS CLI.
sealed class CliProbe extends Equatable {
  const CliProbe();
}

/// AWS CLI v2 found and runs.
final class CliReady extends CliProbe {
  const CliReady({required this.path, required this.version});

  final String path;
  final String version;

  @override
  List<Object?> get props => [path, version];
}

/// No `aws` executable in any searched location.
final class CliMissing extends CliProbe {
  const CliMissing(this.searched);

  /// Locations that were checked: `PATH` first, then default install paths.
  final List<String> searched;

  @override
  List<Object?> get props => [searched];
}

/// Only AWS CLI v1 is installed; SSO login and other features need v2.
final class CliTooOld extends CliProbe {
  const CliTooOld({required this.path, required this.version});

  final String path;
  final String version;

  @override
  List<Object?> get props => [path, version];
}

/// An executable was found but `aws --version` failed.
final class CliBroken extends CliProbe {
  const CliBroken({required this.path, required this.message});

  final String path;
  final String message;

  @override
  List<Object?> get props => [path, message];
}

typedef ProcessRunner = Future<ProcessResult> Function(
  String executable,
  List<String> args,
);

/// Finds the `aws` executable and checks its version.
///
/// Apps started from Finder on macOS do not inherit the shell `PATH`, so
/// common install locations are checked directly as well.
class AwsCliLocator {
  AwsCliLocator({
    ProcessRunner? runProcess,
    Map<String, String>? environment,
    String? operatingSystem,
    bool Function(String path)? fileExists,
    this.timeout = const Duration(seconds: 15),
  }) : _run = runProcess ?? _defaultRun,
       _env = environment ?? Platform.environment,
       _os = operatingSystem ?? Platform.operatingSystem,
       _exists = fileExists ?? ((path) => File(path).existsSync());

  /// Label for the `PATH` entry in [CliMissing.searched].
  static const pathLabel = 'PATH';

  final ProcessRunner _run;
  final Map<String, String> _env;
  final String _os;
  final bool Function(String) _exists;
  final Duration timeout;

  static final _version = RegExp(r'aws-cli/(\d+)\.(\d+)\.(\d+)');

  bool get _isWindows => _os == 'windows';

  p.Context get _path => _isWindows
      ? p.Context(style: p.Style.windows)
      : p.Context(style: p.Style.posix);

  /// Default install locations for this OS.
  List<String> get defaultLocations {
    final home = _env[_isWindows ? 'USERPROFILE' : 'HOME'];
    return switch (_os) {
      'windows' => [
        r'C:\Program Files\Amazon\AWSCLIV2\aws.exe',
        if (_env['LOCALAPPDATA'] case final local?)
          _path.join(local, 'Programs', 'Amazon', 'AWSCLIV2', 'aws.exe'),
      ],
      'macos' => [
        '/usr/local/bin/aws',
        '/opt/homebrew/bin/aws',
        '/usr/local/aws-cli/aws',
      ],
      _ => [
        '/usr/local/bin/aws',
        '/usr/bin/aws',
        '/snap/bin/aws',
        if (home != null) _path.join(home, '.local', 'bin', 'aws'),
      ],
    };
  }

  /// Executables named `aws` in the `PATH` directories, in order.
  List<String> pathCandidates() {
    final value = _env.entries
        .firstWhere(
          (e) => e.key.toUpperCase() == 'PATH',
          orElse: () => const MapEntry('PATH', ''),
        )
        .value;
    final name = _isWindows ? 'aws.exe' : 'aws';
    return [
      for (final dir in value.split(_isWindows ? ';' : ':'))
        if (dir.trim().isNotEmpty) _path.join(dir.trim(), name),
    ];
  }

  /// Checks [configuredPath] when given; otherwise searches `PATH` and the
  /// default locations.
  Future<CliProbe> probe({String? configuredPath}) async {
    if (configuredPath != null) {
      if (!_exists(configuredPath)) {
        return CliBroken(path: configuredPath, message: 'file not found');
      }
      return checkVersion(configuredPath);
    }
    final candidates = [...pathCandidates(), ...defaultLocations];
    for (final candidate in candidates) {
      if (_exists(candidate)) return checkVersion(candidate);
    }
    return CliMissing([pathLabel, ...defaultLocations]);
  }

  Future<CliProbe> checkVersion(String path) async {
    try {
      final result = await _run(path, ['--version']).timeout(timeout);
      // v1 prints its version to stderr.
      final output = '${result.stdout}\n${result.stderr}';
      final match = _version.firstMatch(output);
      if (result.exitCode != 0 || match == null) {
        return CliBroken(
          path: path,
          message: output.trim().isEmpty
              ? 'exit code ${result.exitCode}'
              : output.trim(),
        );
      }
      final version = '${match[1]}.${match[2]}.${match[3]}';
      return int.parse(match[1]!) >= 2
          ? CliReady(path: path, version: version)
          : CliTooOld(path: path, version: version);
    } on ProcessException catch (e) {
      return CliBroken(path: path, message: e.message);
    } on TimeoutException {
      return CliBroken(path: path, message: 'aws --version timed out');
    }
  }

  static Future<ProcessResult> _defaultRun(String exe, List<String> args) =>
      Process.run(exe, args);
}
