import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/logging/log_entry.dart';
import '../../../core/session/session.dart';
import '../../../core/session/session_store.dart';
import '../../../core/settings/app_settings.dart';
import '../data/auth_repository.dart';
import '../data/profile_repository.dart';
import '../domain/auth_failure.dart';
import '../domain/aws_profile.dart';

enum ProfilesLoad { loading, ready, failed }

final class LoginState extends Equatable {
  const LoginState({
    this.load = ProfilesLoad.loading,
    this.profiles = const [],
    this.selected,
    required this.duration,
    this.submitting = false,
    this.ssoPrompt,
    this.failure,
    this.conflictProfile,
    this.session,
  });

  final ProfilesLoad load;
  final List<AwsProfile> profiles;
  final String? selected;
  final Duration duration;
  final bool submitting;

  /// What `aws sso login` showed, while it waits for the browser.
  final SsoPrompt? ssoPrompt;
  final AuthFailure? failure;

  /// The existing profile behind [AuthFailure.profileConflict].
  final String? conflictProfile;

  /// Set once the login succeeds.
  final Session? session;

  AwsProfile? get profile {
    for (final p in profiles) {
      if (p.name == selected) return p;
    }
    return null;
  }

  LoginState _copy({
    ProfilesLoad? load,
    List<AwsProfile>? profiles,
    String? Function()? selected,
    Duration? duration,
    bool? submitting,
    SsoPrompt? Function()? ssoPrompt,
    AuthFailure? Function()? failure,
    String? Function()? conflictProfile,
    Session? Function()? session,
  }) => LoginState(
    load: load ?? this.load,
    profiles: profiles ?? this.profiles,
    selected: selected != null ? selected() : this.selected,
    duration: duration ?? this.duration,
    submitting: submitting ?? this.submitting,
    ssoPrompt: ssoPrompt != null ? ssoPrompt() : this.ssoPrompt,
    failure: failure != null ? failure() : this.failure,
    conflictProfile: conflictProfile != null
        ? conflictProfile()
        : this.conflictProfile,
    session: session != null ? session() : this.session,
  );

  @override
  List<Object?> get props => [
    load,
    profiles,
    selected,
    duration,
    submitting,
    ssoPrompt?.url,
    ssoPrompt?.code,
    failure,
    conflictProfile,
    session,
  ];
}

sealed class LoginEvent {
  const LoginEvent();
}

/// Reads `~/.aws`. Selects [select], else the current or last used profile.
final class LoginProfilesRequested extends LoginEvent {
  const LoginProfilesRequested({this.select});

  final String? select;
}

final class LoginProfileSelected extends LoginEvent {
  const LoginProfileSelected(this.name);

  final String name;
}

final class LoginDurationChanged extends LoginEvent {
  const LoginDurationChanged(this.duration);

  final Duration duration;
}

/// Logs in with the selected profile. [mfaCode] is used by MFA profiles.
final class LoginSubmitted extends LoginEvent {
  const LoginSubmitted({this.mfaCode = ''});

  final String mfaCode;
}

/// Stops a waiting `aws sso login`.
final class LoginCancelled extends LoginEvent {
  const LoginCancelled();
}

/// The login screen and the re-authentication dialog.
class LoginBloc extends Bloc<LoginEvent, LoginState> {
  LoginBloc({
    required this._profiles,
    required this._auth,
    required this._store,
    required this._storage,
    required Duration defaultDuration,
  }) : super(LoginState(duration: defaultDuration)) {
    on<LoginProfilesRequested>(
      _onProfilesRequested,
      transformer: restartable(),
    );
    on<LoginProfileSelected>(_onSelected);
    on<LoginDurationChanged>(
      (e, emit) => emit(state._copy(duration: e.duration)),
    );
    on<LoginSubmitted>(_onSubmitted, transformer: droppable());
    on<LoginCancelled>((_, _) => _cancelSso?.call());
  }

  final ProfileRepository _profiles;
  final AuthRepository _auth;
  final SessionStore _store;
  final CredentialStorage Function() _storage;
  void Function()? _cancelSso;

  Future<void> _onProfilesRequested(
    LoginProfilesRequested event,
    Emitter<LoginState> emit,
  ) async {
    emit(state._copy(load: ProfilesLoad.loading));
    try {
      final profiles = await _profiles.load();
      final names = {for (final p in profiles) p.name};
      final wanted = [
        event.select,
        state.selected,
        await _store.lastProfile(),
      ].firstWhere(names.contains, orElse: () => null);
      emit(
        state._copy(
          load: ProfilesLoad.ready,
          profiles: profiles,
          selected: () =>
              wanted ?? (profiles.isEmpty ? null : profiles.first.name),
        ),
      );
    } on Object catch (e, st) {
      AppLog.auth.warningEvent(
        'reading aws profiles failed',
        error: e,
        stackTrace: st,
      );
      emit(state._copy(load: ProfilesLoad.failed));
    }
  }

  void _onSelected(LoginProfileSelected event, Emitter<LoginState> emit) {
    if (state.submitting) return;
    emit(
      state._copy(
        selected: () => event.name,
        failure: () => null,
        conflictProfile: () => null,
      ),
    );
  }

  Future<void> _onSubmitted(
    LoginSubmitted event,
    Emitter<LoginState> emit,
  ) async {
    final profile = state.profile;
    if (profile == null) return;
    emit(
      state._copy(
        submitting: true,
        failure: () => null,
        conflictProfile: () => null,
        ssoPrompt: () => null,
      ),
    );
    try {
      final session = switch (profile) {
        IamMfaProfile() || RoleMfaProfile() => await _auth.loginWithMfa(
          profile,
          code: event.mfaCode,
          duration: state.duration,
          storage: _storage(),
        ),
        SsoProfile() => await _loginSso(profile, emit),
        DirectProfile() => await _auth.connect(profile),
      };
      emit(
        state._copy(
          submitting: false,
          ssoPrompt: () => null,
          session: () => session,
        ),
      );
    } on Object catch (e) {
      emit(
        state._copy(
          submitting: false,
          ssoPrompt: () => null,
          failure: () => AuthFailure.from(e),
          conflictProfile: () =>
              e is ProfileConflictException ? e.profile : null,
        ),
      );
    }
  }

  Future<Session> _loginSso(
    SsoProfile profile,
    Emitter<LoginState> emit,
  ) async {
    final login = _auth.loginSso(profile);
    _cancelSso = login.cancel;
    final prompts = login.prompts.listen(
      (prompt) => emit(state._copy(ssoPrompt: () => prompt)),
    );
    try {
      return await login.session;
    } finally {
      _cancelSso = null;
      await prompts.cancel();
    }
  }

  @override
  Future<void> close() {
    _cancelSso?.call();
    return super.close();
  }
}
