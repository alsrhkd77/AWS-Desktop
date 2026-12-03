import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../aws_cli/aws_cli.dart';
import '../aws_cli/cli_result.dart';

/// The most recent CLI calls for the shell's bottom panel, newest first.
///
/// Kept in memory only; the log file is the permanent record.
class CommandHistoryCubit extends Cubit<List<CliInvocation>> {
  CommandHistoryCubit(AwsCli cli, {this.capacity = 3}) : super(const []) {
    _subscription = cli.invocations.listen(_onInvocation);
  }

  final int capacity;
  late final StreamSubscription<CliInvocation> _subscription;

  void _onInvocation(CliInvocation invocation) {
    final index = state.indexWhere((i) => i.id == invocation.id);
    if (index >= 0) {
      emit([...state]..[index] = invocation);
    } else {
      emit([invocation, ...state].take(capacity).toList());
    }
  }

  void clear() => emit(const []);

  @override
  Future<void> close() async {
    await _subscription.cancel();
    return super.close();
  }
}
