import 'dart:async';

import 'package:aws_desktop/core/aws_cli/aws_cli.dart';
import 'package:aws_desktop/core/aws_cli/cli_result.dart';
import 'package:aws_desktop/core/aws_cli/credential_context.dart';
import 'package:aws_desktop/core/session/session.dart';
import 'package:aws_desktop/core/session/session_bloc.dart';
import 'package:aws_desktop/core/session/session_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockCli extends Mock implements AwsCli {}

class _MockStore extends Mock implements SessionStore {}

class _FakeTimer implements Timer {
  _FakeTimer(this.callback);

  final void Function(Timer) callback;
  bool cancelled = false;

  void fire() => callback(this);

  @override
  void cancel() => cancelled = true;

  @override
  bool get isActive => !cancelled;

  @override
  int get tick => 0;
}

void main() {
  late StreamController<CliInvocation> invocations;
  late _MockCli cli;
  late _MockStore store;
  late DateTime now;
  _FakeTimer? timer;

  final session = Session(
    profile: 'dev-admin',
    kind: ProfileKind.iamMfa,
    credentials: const ProfileCredentials('dev-admin-mfa'),
    expiresAt: DateTime.utc(2026, 12, 3, 12),
    duration: const Duration(hours: 12),
  );

  setUp(() {
    invocations = StreamController<CliInvocation>.broadcast();
    cli = _MockCli();
    store = _MockStore();
    now = DateTime.utc(2026, 12, 3, 11);
    timer = null;
    when(() => cli.invocations).thenAnswer((_) => invocations.stream);
    when(() => store.save(session)).thenAnswer((_) async {});
    when(() => store.clear()).thenAnswer((_) async {});
  });

  tearDown(() => invocations.close());

  SessionBloc build({Session? initial}) => SessionBloc(
    store: store,
    cli: cli,
    initial: initial,
    clock: () => now,
    periodicTimer: (_, callback) => timer = _FakeTimer(callback),
  );

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('starts, warns before expiry, then expires', () async {
    final bloc = build();
    bloc.add(SessionStarted(session));
    await settle();
    expect(bloc.state.status, SessionStatus.active);
    verify(() => store.save(session)).called(1);

    now = DateTime.utc(2026, 12, 3, 11, 56);
    timer!.fire();
    await settle();
    expect(bloc.state.status, SessionStatus.expiringSoon);

    now = DateTime.utc(2026, 12, 3, 12);
    timer!.fire();
    await settle();
    expect(bloc.state.status, SessionStatus.expired);
    expect(bloc.state.session, session, reason: 'kept for re-authentication');
    await bloc.close();
  });

  test('a restored session is signed in from the first frame', () async {
    final bloc = build(initial: session);
    expect(bloc.state.signedIn, isTrue);
    expect(bloc.state.status, SessionStatus.active);
    await bloc.close();
  });

  test('an expired-token CLI failure expires the session', () async {
    final bloc = build(initial: session);
    invocations.add(
      CliInvocation(
        id: 1,
        display: 'aws s3api list-buckets',
        startedAt: now,
      ).finish(
        state: CliInvocationState.failed,
        duration: Duration.zero,
        credentialsExpired: true,
      ),
    );
    await settle();
    await settle();
    expect(bloc.state.status, SessionStatus.expired);
    await bloc.close();
  });

  test('logging out forgets the saved session and stops the timer', () async {
    final bloc = build(initial: session);
    bloc.add(const SessionLoggedOut());
    await settle();
    expect(bloc.state.signedIn, isFalse);
    expect(timer!.cancelled, isTrue);
    verify(() => store.clear()).called(1);
    await bloc.close();
  });

  test('saved form round-trips without secrets', () {
    final json = session.toJson();
    expect(json.toString(), isNot(contains('SECRET')));
    expect(Session.fromJson(json), session);
  });
}
