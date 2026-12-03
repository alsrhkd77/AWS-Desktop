import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/aws_cli/cli_exception.dart';
import '../../../../core/logging/log_entry.dart';
import '../../data/transfer_runner.dart';
import '../../domain/transfer.dart';

final class TransferQueueState extends Equatable {
  const TransferQueueState({this.tasks = const []});

  /// In the order they were added.
  final List<TransferTask> tasks;

  int get active => tasks.where((t) => !t.status.finished).length;

  bool get hasFinished => tasks.any((t) => t.status.finished);

  @override
  List<Object?> get props => [tasks];
}

sealed class TransferQueueEvent {
  const TransferQueueEvent();
}

final class TransfersEnqueued extends TransferQueueEvent {
  const TransfersEnqueued(this.requests);

  final List<TransferRequest> requests;
}

final class TransferCancelled extends TransferQueueEvent {
  const TransferCancelled(this.id);

  final int id;
}

/// Runs a failed or cancelled transfer again.
final class TransferRetried extends TransferQueueEvent {
  const TransferRetried(this.id);

  final int id;
}

/// Removes finished transfers from the list.
final class TransfersCleared extends TransferQueueEvent {
  const TransfersCleared();
}

/// Cancels everything, e.g. on logout.
final class TransfersCancelledAll extends TransferQueueEvent {
  const TransfersCancelledAll();
}

final class _TransferProgressed extends TransferQueueEvent {
  const _TransferProgressed(this.id, this.progress);

  final int id;
  final TransferProgress progress;
}

final class _TransferEnded extends TransferQueueEvent {
  const _TransferEnded(this.id, this.status, [this.error]);

  final int id;
  final TransferStatus status;
  final String? error;
}

/// Transfers for the whole app, [concurrency] at a time. Lives above the
/// router so transfers keep going on other screens.
class TransferQueueBloc extends Bloc<TransferQueueEvent, TransferQueueState> {
  TransferQueueBloc(this._runner, {this.concurrency = 2})
    : super(const TransferQueueState()) {
    on<TransfersEnqueued>(_onEnqueued);
    on<TransferCancelled>(_onCancelled);
    on<TransferRetried>(_onRetried);
    on<TransfersCleared>(
      (_, emit) => emit(
        TransferQueueState(
          tasks: [
            for (final t in state.tasks)
              if (!t.status.finished) t,
          ],
        ),
      ),
    );
    on<TransfersCancelledAll>(_onCancelledAll);
    on<_TransferProgressed>(
      (e, emit) => _update(emit, e.id, (t) => t.copyWith(progress: e.progress)),
    );
    on<_TransferEnded>(_onEnded);
  }

  final TransferRunner _runner;
  final int concurrency;
  final _runs = <int, TransferRun>{};
  final _subscriptions = <int, StreamSubscription<TransferProgress>>{};
  int _nextId = 1;

  void _onEnqueued(TransfersEnqueued event, Emitter<TransferQueueState> emit) {
    emit(
      TransferQueueState(
        tasks: [
          ...state.tasks,
          for (final r in event.requests)
            TransferTask(id: _nextId++, request: r),
        ],
      ),
    );
    _startWaiting(emit);
  }

  void _onCancelled(TransferCancelled event, Emitter<TransferQueueState> emit) {
    final run = _runs[event.id];
    if (run != null) {
      // Ends through _TransferEnded once the process stops.
      run.cancel();
      return;
    }
    _update(
      emit,
      event.id,
      (t) => t.status == TransferStatus.queued
          ? t.copyWith(status: TransferStatus.cancelled)
          : t,
    );
  }

  void _onRetried(TransferRetried event, Emitter<TransferQueueState> emit) {
    _update(
      emit,
      event.id,
      (t) =>
          t.status == TransferStatus.failed ||
              t.status == TransferStatus.cancelled
          ? TransferTask(id: t.id, request: t.request)
          : t,
    );
    _startWaiting(emit);
  }

  void _onCancelledAll(
    TransfersCancelledAll event,
    Emitter<TransferQueueState> emit,
  ) {
    for (final run in [..._runs.values]) {
      run.cancel();
    }
    emit(
      TransferQueueState(
        tasks: [
          for (final t in state.tasks)
            t.status == TransferStatus.queued
                ? t.copyWith(status: TransferStatus.cancelled)
                : t,
        ],
      ),
    );
  }

  void _onEnded(_TransferEnded event, Emitter<TransferQueueState> emit) {
    _runs.remove(event.id);
    unawaited(_subscriptions.remove(event.id)?.cancel());
    _update(
      emit,
      event.id,
      (t) => t.copyWith(status: event.status, error: () => event.error),
    );
    final task = state.tasks.firstWhere((t) => t.id == event.id);
    final fields = {
      'direction': task.request.direction.name,
      'files': task.request.fileCount,
      'status': event.status.name,
      'error': ?event.error,
    };
    if (event.status == TransferStatus.failed) {
      AppLog.s3.warningEvent('transfer ended', fields: fields);
    } else {
      AppLog.s3.infoEvent('transfer ended', fields);
    }
    _startWaiting(emit);
  }

  void _startWaiting(Emitter<TransferQueueState> emit) {
    for (final task in state.tasks) {
      if (_runs.length >= concurrency) return;
      if (task.status != TransferStatus.queued) continue;
      _start(task, emit);
    }
  }

  void _start(TransferTask task, Emitter<TransferQueueState> emit) {
    final TransferRun run;
    try {
      run = _runner.start(task.request);
    } on StateError {
      _update(
        emit,
        task.id,
        (t) => t.copyWith(
          status: TransferStatus.failed,
          error: () => 'NotSignedIn',
        ),
      );
      return;
    }
    _runs[task.id] = run;
    _update(emit, task.id, (t) => t.copyWith(status: TransferStatus.running));
    _subscriptions[task.id] = run.progress.listen(
      (p) => add(_TransferProgressed(task.id, p)),
    );
    run.done.then(
      (_) => add(_TransferEnded(task.id, TransferStatus.succeeded)),
      onError: (Object e) => add(switch (e) {
        CliCancelledException() => _TransferEnded(
          task.id,
          TransferStatus.cancelled,
        ),
        // Some files were skipped (e.g. unreadable); the rest copied.
        CliException(exitCode: 2) => _TransferEnded(
          task.id,
          TransferStatus.succeeded,
          'SomeSkipped',
        ),
        CliException(:final code) => _TransferEnded(
          task.id,
          TransferStatus.failed,
          code ?? e.runtimeType.toString().replaceFirst('Cli', ''),
        ),
        _ => _TransferEnded(task.id, TransferStatus.failed, 'Error'),
      }),
    );
  }

  void _update(
    Emitter<TransferQueueState> emit,
    int id,
    TransferTask Function(TransferTask) change,
  ) => emit(
    TransferQueueState(
      tasks: [for (final t in state.tasks) t.id == id ? change(t) : t],
    ),
  );

  @override
  Future<void> close() async {
    // Copies: ending runs remove themselves while this loops.
    for (final run in [..._runs.values]) {
      run.cancel();
    }
    for (final s in [..._subscriptions.values]) {
      await s.cancel();
    }
    return super.close();
  }
}
