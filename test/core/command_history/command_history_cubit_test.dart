import 'dart:async';

import 'package:aws_desktop/core/aws_cli/aws_cli.dart';
import 'package:aws_desktop/core/aws_cli/cli_result.dart';
import 'package:aws_desktop/core/command_history/command_history_cubit.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockCli extends Mock implements AwsCli {}

void main() {
  late StreamController<CliInvocation> invocations;
  late _MockCli cli;

  setUp(() {
    invocations = StreamController<CliInvocation>.broadcast();
    cli = _MockCli();
    when(() => cli.invocations).thenAnswer((_) => invocations.stream);
  });

  tearDown(() => invocations.close());

  CliInvocation started(int id) =>
      CliInvocation(id: id, display: 'aws call $id', startedAt: DateTime(2026));

  blocTest<CommandHistoryCubit, List<CliInvocation>>(
    'keeps the newest three and updates finished calls in place',
    build: () => CommandHistoryCubit(cli),
    act: (_) async {
      for (var id = 1; id <= 4; id++) {
        invocations.add(started(id));
        await Future<void>.delayed(Duration.zero);
      }
      invocations.add(
        started(3).finish(
          state: CliInvocationState.succeeded,
          duration: const Duration(seconds: 1),
        ),
      );
    },
    skip: 4,
    expect: () => [
      isA<List<CliInvocation>>()
          .having((l) => l.map((i) => i.id), 'ids', [4, 3, 2])
          .having(
            (l) => l[1].state,
            'second state',
            CliInvocationState.succeeded,
          ),
    ],
  );
}
