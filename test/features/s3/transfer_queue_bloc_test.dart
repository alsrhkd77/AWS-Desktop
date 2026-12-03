import 'dart:async';

import 'package:aws_desktop/core/aws_cli/cli_exception.dart';
import 'package:aws_desktop/features/s3/data/transfer_runner.dart';
import 'package:aws_desktop/features/s3/domain/s3_location.dart';
import 'package:aws_desktop/features/s3/domain/transfer.dart';
import 'package:aws_desktop/features/s3/presentation/transfer/transfer_queue_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockRunner extends Mock implements TransferRunner {}

/// A transfer the test finishes by hand.
final class _Run {
  final progress = StreamController<TransferProgress>.broadcast();
  final done = Completer<void>();
  bool cancelled = false;

  TransferRun get run => TransferRun(
    progress: progress.stream,
    done: done.future,
    cancel: () {
      cancelled = true;
      done.completeError(const CliCancelledException());
    },
  );
}

TransferRequest _request(String name) => TransferRequest(
  direction: TransferDirection.upload,
  label: name,
  source: '/local/$name',
  destination: 's3://b/$name',
  location: const S3Location('b'),
);

void main() {
  late _MockRunner runner;
  late TransferQueueBloc bloc;
  late Map<String, _Run> runs;

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  List<TransferStatus> statuses() => [
    for (final t in bloc.state.tasks) t.status,
  ];

  setUpAll(() => registerFallbackValue(_request('x')));

  setUp(() {
    runner = _MockRunner();
    runs = {};
    when(() => runner.start(any())).thenAnswer((i) {
      final request = i.positionalArguments.single as TransferRequest;
      return (runs[request.label] = _Run()).run;
    });
    bloc = TransferQueueBloc(runner);
  });

  tearDown(() => bloc.close());

  test('two run at a time; the next starts when one ends', () async {
    bloc.add(TransfersEnqueued([_request('a'), _request('b'), _request('c')]));
    await settle();
    expect(statuses(), [
      TransferStatus.running,
      TransferStatus.running,
      TransferStatus.queued,
    ]);

    runs['a']!.progress.add(
      const TransferProgress(bytesDone: 5, bytesTotal: 10),
    );
    await settle();
    expect(bloc.state.tasks.first.progress?.fraction, 0.5);

    runs['a']!.done.complete();
    await settle();
    expect(statuses(), [
      TransferStatus.succeeded,
      TransferStatus.running,
      TransferStatus.running,
    ]);
    expect(bloc.state.active, 2);
  });

  test('exit code 2 is done with some files skipped', () async {
    bloc.add(TransfersEnqueued([_request('a')]));
    await settle();
    runs['a']!.done.completeError(const CliUnknownException(exitCode: 2));
    await settle();
    expect(bloc.state.tasks.single.status, TransferStatus.succeeded);
    expect(bloc.state.tasks.single.error, 'SomeSkipped');
  });

  test('a failure keeps its code and can be retried', () async {
    bloc.add(TransfersEnqueued([_request('a')]));
    await settle();
    runs['a']!.done.completeError(
      const CliAccessDeniedException(code: 'AccessDenied'),
    );
    await settle();
    expect(bloc.state.tasks.single.status, TransferStatus.failed);
    expect(bloc.state.tasks.single.error, 'AccessDenied');

    bloc.add(TransferRetried(bloc.state.tasks.single.id));
    await settle();
    expect(bloc.state.tasks.single.status, TransferStatus.running);
    expect(bloc.state.tasks.single.error, isNull);
  });

  test('cancel all stops running and queued transfers', () async {
    bloc.add(TransfersEnqueued([_request('a'), _request('b'), _request('c')]));
    await settle();
    bloc.add(const TransfersCancelledAll());
    await settle();
    await settle();
    expect(runs['a']!.cancelled, isTrue);
    expect(runs.containsKey('c'), isFalse);
    expect(statuses(), everyElement(TransferStatus.cancelled));

    bloc.add(const TransfersCleared());
    await settle();
    expect(bloc.state.tasks, isEmpty);
  });

  test('without a session the transfer fails instead of running', () async {
    when(() => runner.start(any())).thenThrow(StateError('not signed in'));
    bloc.add(TransfersEnqueued([_request('a')]));
    await settle();
    expect(bloc.state.tasks.single.status, TransferStatus.failed);
    expect(bloc.state.tasks.single.error, 'NotSignedIn');
  });
}
