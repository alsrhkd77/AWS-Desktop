import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/locale_keys.g.dart';
import '../../../core/session/session.dart';
import '../../../core/session/session_bloc.dart';
import '../../../core/session/session_store.dart';
import '../../../core/settings/settings_cubit.dart';
import '../../../core/theme/app_palette.dart';
import '../data/auth_repository.dart';
import '../data/profile_repository.dart';
import '../domain/auth_failure.dart';
import '../domain/aws_profile.dart';
import 'auth_widgets.dart';
import 'login_bloc.dart';
import 'mfa_code_field.dart';

/// Asks for the current profile's login again, without leaving the screen.
///
/// Shown when the session expired, or when the user asks to renew it early.
Future<void> showReauthDialog(BuildContext context) async {
  final session = context.read<SessionBloc>().state.session;
  if (session == null) return;
  final settings = context.read<SettingsCubit>().state;
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => BlocProvider(
      create: (context) => LoginBloc(
        profiles: context.read<ProfileRepository>(),
        auth: context.read<AuthRepository>(),
        store: context.read<SessionStore>(),
        storage: () => settings.credentialStorage,
        defaultDuration: session.duration ?? settings.sessionDuration,
      )..add(LoginProfilesRequested(select: session.profile)),
      child: _ReauthDialog(session: session),
    ),
  );
}

class _ReauthDialog extends StatefulWidget {
  const _ReauthDialog({required this.session});

  final Session session;

  @override
  State<_ReauthDialog> createState() => _ReauthDialogState();
}

class _ReauthDialogState extends State<_ReauthDialog> {
  final _code = TextEditingController();
  bool _closed = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _submit() =>
      context.read<LoginBloc>().add(LoginSubmitted(mfaCode: _code.text));

  /// Listeners may fire again while the dialog animates out; popping twice
  /// would close the page underneath.
  void _close() {
    if (_closed) return;
    _closed = true;
    Navigator.of(context).pop();
  }

  void _logout() {
    context.read<SessionBloc>().add(const SessionLoggedOut());
    _close();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = AppTokens.of(context);
    final expired = context.select<SessionBloc, bool>(
      (b) => b.state.status == SessionStatus.expired,
    );
    final name = widget.session.profile;
    return MultiBlocListener(
      listeners: [
        BlocListener<LoginBloc, LoginState>(
          listenWhen: (a, b) => a.session != b.session && b.session != null,
          listener: (context, state) {
            context.read<SessionBloc>().add(SessionStarted(state.session!));
            _close();
          },
        ),
        BlocListener<LoginBloc, LoginState>(
          listenWhen: (a, b) => b.failure != null && a.failure == null,
          listener: (context, state) => _code.clear(),
        ),
        // Logged out elsewhere, e.g. by deleting all data.
        BlocListener<SessionBloc, SessionState>(
          listenWhen: (a, b) => a.signedIn && !b.signedIn,
          listener: (context, state) => _close(),
        ),
      ],
      child: BlocBuilder<LoginBloc, LoginState>(
        builder: (context, state) {
          final profile = state.profile;
          final missing = state.load != ProfilesLoad.loading && profile == null;
          final usesMfa = profile is IamMfaProfile || profile is RoleMfaProfile;
          final failure = missing ? AuthFailure.profileNotFound : state.failure;
          return Dialog(
            child: SizedBox(
              width: 440,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (expired) ...[
                          _Badge(
                            LocaleKeys.session_expired.tr(),
                            background: tokens.warningContainer,
                            foreground: tokens.onWarningContainer,
                          ),
                          const SizedBox(height: 6),
                        ],
                        Text(
                          (expired
                                  ? LocaleKeys.reauth_title
                                  : LocaleKeys.reauth_titleRenew)
                              .tr(args: [name]),
                          style: theme.textTheme.titleMedium!.copyWith(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _description(widget.session.kind, expired),
                          style: theme.textTheme.bodyMedium!.copyWith(
                            color: tokens.secondaryText,
                            height: 1.6,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (state.load == ProfilesLoad.loading)
                          const LinearProgressIndicator()
                        else if (usesMfa) ...[
                          Text(
                            LocaleKeys.auth_mfaCode.tr(),
                            style: theme.textTheme.bodySmall!.copyWith(
                              color: tokens.secondaryText,
                            ),
                          ),
                          const SizedBox(height: 8),
                          MfaCodeField(
                            controller: _code,
                            enabled: !state.submitting,
                            onCompleted: (_) => _submit(),
                          ),
                        ] else if (profile is SsoProfile && state.submitting)
                          SsoWaitingBox(prompt: state.ssoPrompt),
                        if (failure != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            authFailureMessage(
                              failure,
                              conflictProfile: state.conflictProfile,
                            ),
                            style: theme.textTheme.bodySmall!.copyWith(
                              color: theme.colorScheme.error,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      border: Border(
                        top: BorderSide(color: theme.colorScheme.outline),
                      ),
                    ),
                    child: Row(
                      children: [
                        if (expired)
                          Flexible(
                            child: TextButton(
                              onPressed: _logout,
                              child: Text(
                                LocaleKeys.reauth_otherProfile.tr(),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        const Spacer(),
                        if (!expired) ...[
                          OutlinedButton(
                            onPressed: () {
                              context.read<LoginBloc>().add(
                                const LoginCancelled(),
                              );
                              _close();
                            },
                            child: Text(LocaleKeys.common_cancel.tr()),
                          ),
                          const SizedBox(width: 8),
                        ],
                        _primary(context, state, profile, usesMfa, missing),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _primary(
    BuildContext context,
    LoginState state,
    AwsProfile? profile,
    bool usesMfa,
    bool missing,
  ) {
    if (profile is SsoProfile && state.submitting) {
      return OutlinedButton(
        onPressed: () => context.read<LoginBloc>().add(const LoginCancelled()),
        child: Text(LocaleKeys.common_cancel.tr()),
      );
    }
    return ListenableBuilder(
      listenable: _code,
      builder: (context, _) {
        final ready =
            !missing &&
            profile != null &&
            !state.submitting &&
            (!usesMfa || _code.text.length == MfaCodeField.length);
        return FilledButton(
          onPressed: ready ? _submit : null,
          child: state.submitting
              ? const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(LocaleKeys.reauth_submit.tr()),
        );
      },
    );
  }

  static String _description(ProfileKind kind, bool expired) =>
      switch ((kind, expired)) {
        (ProfileKind.sso, true) => LocaleKeys.reauth_descSso.tr(),
        (ProfileKind.sso, false) => LocaleKeys.reauth_descRenewSso.tr(),
        (ProfileKind.direct, _) => LocaleKeys.reauth_descDirect.tr(),
        (_, true) => LocaleKeys.reauth_descMfa.tr(),
        (_, false) => LocaleKeys.reauth_descRenewMfa.tr(),
      };
}

class _Badge extends StatelessWidget {
  const _Badge(
    this.label, {
    required this.background,
    required this.foreground,
  });

  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      label,
      style: Theme.of(context).textTheme.bodySmall!.copyWith(color: foreground),
    ),
  );
}
