import 'cli_command.dart';
import 'cli_result.dart';
import 'credential_context.dart';

/// Runs AWS CLI commands. Tests replace it with a mock.
abstract interface class AwsCli {
  /// Every call as it starts and finishes, already masked.
  Stream<CliInvocation> get invocations;

  /// Uses [path] as the `aws` executable for later calls.
  void useExecutable(String? path);

  /// Runs [command] and waits for it to finish.
  ///
  /// Throws a `CliException` when the CLI fails or exceeds [timeout].
  Future<CliResult> run(
    CliCommand command, {
    CredentialContext? credentials,
    Duration timeout = const Duration(seconds: 60),
  });

  /// Starts [command] for calls that report progress or wait on the user,
  /// such as `sso login` and `s3 cp`. There is no timeout; cancel instead.
  CliRun start(CliCommand command, {CredentialContext? credentials});

  Future<void> dispose();
}

/// A CLI call in progress.
abstract interface class CliRun {
  /// Output lines from stdout and stderr as they arrive.
  Stream<String> get lines;

  /// The result, or a `CliException` as with [AwsCli.run].
  Future<CliResult> get result;

  /// Stops the process. [result] then fails with `CliCancelledException`.
  void cancel();
}
