import 'dart:async';

import '../../../core/aws_cli/aws_cli.dart';
import '../../../core/aws_cli/cli_command.dart';
import '../../../core/aws_cli/credential_context.dart';
import '../domain/transfer.dart';
import 's3_progress_parser.dart';

/// A running `aws s3 cp`.
final class TransferRun {
  const TransferRun({
    required this.progress,
    required this.done,
    required this.cancel,
  });

  final Stream<TransferProgress> progress;

  /// Completes when the copy ends; fails with a `CliException`.
  final Future<void> done;
  final void Function() cancel;
}

/// Runs transfers with the session's credentials.
class TransferRunner {
  TransferRunner({required this._cli, required this._credentials});

  final AwsCli _cli;
  final CredentialContext? Function() _credentials;

  static CliCommand commandFor(TransferRequest request) => CliCommand([
    's3',
    'cp',
    request.source,
    request.destination,
    if (request.recursive) '--recursive',
    for (final pattern in request.excludes) ...['--exclude', pattern],
  ], jsonOutput: false);

  TransferRun start(TransferRequest request) {
    final credentials = _credentials();
    if (credentials == null) throw StateError('not signed in');
    final run = _cli.start(commandFor(request), credentials: credentials);
    return TransferRun(
      progress: run.lines
          .map(S3ProgressParser.parse)
          .where((p) => p != null)
          .cast<TransferProgress>(),
      done: run.result,
      cancel: run.cancel,
    );
  }
}
