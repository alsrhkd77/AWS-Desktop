import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../logging/log_entry.dart';
import 'aws_cli.dart';
import 'aws_cli_locator.dart';

/// Whether a usable AWS CLI was found. The router sends the user to the
/// setup screen until it is [CliStatus.isReady].
final class CliStatus extends Equatable {
  const CliStatus({this.probe, this.checking = false, this.checkedAt});

  /// Null until the first check finishes.
  final CliProbe? probe;
  final bool checking;
  final DateTime? checkedAt;

  bool get isReady => probe is CliReady;

  CliReady? get ready => switch (probe) {
    final CliReady r => r,
    _ => null,
  };

  @override
  List<Object?> get props => [probe, checking, checkedAt];
}

class CliStatusCubit extends Cubit<CliStatus> {
  CliStatusCubit({
    required this._locator,
    required this._cli,
    required this._configuredPath,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now,
       super(const CliStatus());

  final AwsCliLocator _locator;
  final AwsCli _cli;
  final String? Function() _configuredPath;
  final DateTime Function() _clock;

  Future<void> check() async {
    if (state.checking) return;
    emit(
      CliStatus(probe: state.probe, checking: true, checkedAt: state.checkedAt),
    );
    final probe = await _locator.probe(configuredPath: _configuredPath());
    _cli.useExecutable(switch (probe) {
      CliReady(:final path) => path,
      _ => null,
    });
    _log(probe);
    emit(CliStatus(probe: probe, checkedAt: _clock()));
  }

  static void _log(CliProbe probe) {
    switch (probe) {
      case CliReady(:final path, :final version):
        AppLog.cli.infoEvent('aws cli found', {
          'path': path,
          'version': version,
        });
      case CliTooOld(:final path, :final version):
        AppLog.cli.warningEvent(
          'aws cli v1 found, v2 required',
          fields: {'path': path, 'version': version},
        );
      case CliMissing(:final searched):
        AppLog.cli.warningEvent(
          'aws cli not found',
          fields: {'searched': searched},
        );
      case CliBroken(:final path, :final message):
        AppLog.cli.warningEvent(
          'aws cli failed to run',
          fields: {'path': path, 'message': message},
        );
    }
  }
}
