import 'package:equatable/equatable.dart';

/// One AWS CLI call: its arguments and which of them must never be shown.
final class CliCommand extends Equatable {
  const CliCommand(
    this.args, {
    this.secretArgIndexes = const {},
    this.jsonOutput = true,
  });

  /// Arguments after `aws`, e.g. `['s3api', 'list-buckets']`.
  final List<String> args;

  /// Positions in [args] whose values are secrets (keys, tokens, MFA codes).
  final Set<int> secretArgIndexes;

  /// Adds `--output json`. Off for commands whose output is not an API
  /// response, such as `s3 cp` progress.
  final bool jsonOutput;

  /// Arguments actually passed to the process. Disables the pager and the
  /// auto-prompt so the CLI never waits for terminal input.
  List<String> get processArgs => [
    ...args,
    if (jsonOutput) ...['--output', 'json'],
    '--no-cli-pager',
    '--no-cli-auto-prompt',
  ];

  /// The command as shown in the UI and logs, with secrets masked.
  String get display {
    final parts = <String>['aws'];
    for (var i = 0; i < args.length; i++) {
      parts.add(secretArgIndexes.contains(i) ? '****' : _quote(args[i]));
    }
    return parts.join(' ');
  }

  static String _quote(String arg) =>
      arg.isEmpty || arg.contains(RegExp(r'[\s"]'))
      ? '"${arg.replaceAll('"', r'\"')}"'
      : arg;

  @override
  List<Object?> get props => [args, secretArgIndexes, jsonOutput];

  @override
  String toString() => display;
}
