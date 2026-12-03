import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../aws_cli/aws_cli.dart';
import '../logging/log_entry.dart';
import 'session.dart';
import 'session_store.dart';

enum SessionStatus {
  signedOut,
  active,

  /// Less than [SessionBloc.warningBefore] left.
  expiringSoon,

  /// Expired or rejected by AWS. The screen stays; a dialog asks to
  /// re-authenticate.
  expired,
}

final class SessionState extends Equatable {
  const SessionState({
    this.session,
    this.status = SessionStatus.signedOut,
    this.reauthRequests = 0,
  });

  final Session? session;
  final SessionStatus status;

  /// Goes up each time the user asks to re-authenticate before expiry.
  final int reauthRequests;

  bool get signedIn => session != null;

  @override
  List<Object?> get props => [session, status, reauthRequests];
}

sealed class SessionEvent {
  const SessionEvent();
}

/// A login or re-authentication succeeded.
final class SessionStarted extends SessionEvent {
  const SessionStarted(this.session);

  final Session session;
}

final class SessionLoggedOut extends SessionEvent {
  const SessionLoggedOut();
}

final class SessionReauthRequested extends SessionEvent {
  const SessionReauthRequested();
}

final class _SessionClockTicked extends SessionEvent {
  const _SessionClockTicked();
}

final class _SessionCredentialsRejected extends SessionEvent {
  const _SessionCredentialsRejected();
}

typedef PeriodicTimerFactory = Timer Function(
  Duration period,
  void Function(Timer) callback,
);

/// The current session and how close it is to expiry.
///
/// A periodic check, rather than one timer at the expiry time, keeps the
/// status right after the computer wakes from sleep.
class SessionBloc extends Bloc<SessionEvent, SessionState> {
  SessionBloc({
    required this._store,
    required AwsCli cli,
    Session? initial,
    DateTime Function()? clock,
    PeriodicTimerFactory? periodicTimer,
  }) : _clock = clock ?? DateTime.now,
       _periodicTimer = periodicTimer ?? Timer.periodic,
       super(
         initial == null
             ? const SessionState()
             : SessionState(
                 session: initial,
                 status: _statusAt(initial, (clock ?? DateTime.now)()),
               ),
       ) {
    on<SessionStarted>(_onStarted);
    on<SessionLoggedOut>(_onLoggedOut);
    on<SessionReauthRequested>(
      (_, emit) => emit(
        SessionState(
          session: state.session,
          status: state.status,
          reauthRequests: state.reauthRequests + 1,
        ),
      ),
    );
    on<_SessionClockTicked>((_, emit) => _refresh(emit));
    on<_SessionCredentialsRejected>(_onRejected);
    _rejections = cli.invocations
        .where((i) => i.credentialsExpired)
        .listen((_) => add(const _SessionCredentialsRejected()));
    if (initial != null) _startTicker(initial);
  }

  static const warningBefore = Duration(minutes: 5);
  static const checkEvery = Duration(seconds: 30);

  final SessionStore _store;
  final DateTime Function() _clock;
  final PeriodicTimerFactory _periodicTimer;
  late final StreamSubscription<Object?> _rejections;
  Timer? _ticker;

  Future<void> _onStarted(
    SessionStarted event,
    Emitter<SessionState> emit,
  ) async {
    final session = event.session;
    _startTicker(session);
    emit(
      SessionState(
        session: session,
        status: _statusOf(session),
        reauthRequests: state.reauthRequests,
      ),
    );
    await _store.save(session);
  }

  Future<void> _onLoggedOut(
    SessionLoggedOut event,
    Emitter<SessionState> emit,
  ) async {
    _ticker?.cancel();
    _ticker = null;
    final profile = state.session?.profile;
    emit(const SessionState());
    await _store.clear();
    if (profile != null) {
      AppLog.auth.infoEvent('logged out', {'profile': profile});
    }
  }

  void _onRejected(
    _SessionCredentialsRejected event,
    Emitter<SessionState> emit,
  ) {
    final session = state.session;
    if (session == null || state.status == SessionStatus.expired) return;
    AppLog.auth.warningEvent(
      'session rejected by aws',
      fields: {'profile': session.profile},
    );
    emit(
      SessionState(
        session: session,
        status: SessionStatus.expired,
        reauthRequests: state.reauthRequests,
      ),
    );
  }

  void _refresh(Emitter<SessionState> emit) {
    final session = state.session;
    if (session == null || state.status == SessionStatus.expired) return;
    final status = _statusOf(session);
    if (status == state.status) return;
    if (status == SessionStatus.expired) {
      AppLog.auth.infoEvent('session expired', {'profile': session.profile});
    }
    emit(
      SessionState(
        session: session,
        status: status,
        reauthRequests: state.reauthRequests,
      ),
    );
  }

  void _startTicker(Session session) {
    _ticker?.cancel();
    _ticker = session.expiresAt == null
        ? null
        : _periodicTimer(checkEvery, (_) => add(const _SessionClockTicked()));
  }

  SessionStatus _statusOf(Session session) => _statusAt(session, _clock());

  static SessionStatus _statusAt(Session session, DateTime now) {
    final expiresAt = session.expiresAt;
    if (expiresAt == null) return SessionStatus.active;
    final left = expiresAt.difference(now);
    if (left <= Duration.zero) return SessionStatus.expired;
    if (left <= warningBefore) return SessionStatus.expiringSoon;
    return SessionStatus.active;
  }

  @override
  Future<void> close() async {
    _ticker?.cancel();
    await _rejections.cancel();
    return super.close();
  }
}
