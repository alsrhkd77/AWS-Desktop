import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/aws_cli/aws_cli_locator.dart';
import '../../../core/aws_cli/cli_status_cubit.dart';
import '../../../core/l10n/locale_keys.g.dart';
import '../../../core/routing/app_routes.dart';
import '../../../core/session/session_bloc.dart';
import '../../../core/session/session_store.dart';
import '../../../core/settings/app_settings.dart';
import '../../../core/settings/settings_cubit.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_dropdown.dart';
import '../../../core/widgets/app_logo.dart';
import '../../../core/widgets/copyable_command.dart';
import '../data/auth_repository.dart';
import '../data/profile_repository.dart';
import '../domain/aws_profile.dart';
import 'auth_widgets.dart';
import 'login_bloc.dart';
import 'mfa_code_field.dart';

/// Profile list on the left, the selected profile's login form on the right.
class LoginPage extends StatelessWidget {
  const LoginPage({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.read<SettingsCubit>();
    return BlocProvider(
      create: (context) => LoginBloc(
        profiles: context.read<ProfileRepository>(),
        auth: context.read<AuthRepository>(),
        store: context.read<SessionStore>(),
        storage: () => settings.state.credentialStorage,
        defaultDuration: settings.state.sessionDuration,
      )..add(const LoginProfilesRequested()),
      child: BlocListener<LoginBloc, LoginState>(
        listenWhen: (a, b) => a.session != b.session && b.session != null,
        // The router moves on to S3 once the session bloc has a session.
        listener: (context, state) =>
            context.read<SessionBloc>().add(SessionStarted(state.session!)),
        child: const _LoginView(),
      ),
    );
  }
}

class _LoginView extends StatelessWidget {
  const _LoginView();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      backgroundColor: scheme.surfaceContainerLow,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const AppLogo(),
                  const SizedBox(width: 10),
                  Text(
                    LocaleKeys.app_name.tr(),
                    style: theme.textTheme.titleLarge,
                  ),
                ],
              ),
              const SizedBox(height: 20),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Container(
                  height: 460,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: scheme.surface,
                    border: Border.all(color: scheme.outline),
                    borderRadius: BorderRadius.circular(AppTheme.cardRadius),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(width: 280, child: _ProfileList()),
                      VerticalDivider(width: 1, color: scheme.outline),
                      const Expanded(child: _LoginForm()),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              const _CliLine(),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileList extends StatelessWidget {
  const _ProfileList();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return BlocBuilder<LoginBloc, LoginState>(
      builder: (context, state) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      LocaleKeys.auth_profilesCount.tr(
                        args: ['${state.profiles.length}'],
                      ),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  IconButton(
                    tooltip: LocaleKeys.auth_reload.tr(),
                    onPressed: state.submitting
                        ? null
                        : () => context.read<LoginBloc>().add(
                            const LoginProfilesRequested(),
                          ),
                    icon: const Icon(Icons.refresh, size: 16),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: ListView.separated(
                itemCount: state.profiles.length,
                separatorBuilder: (_, _) => const SizedBox(height: 2),
                itemBuilder: (context, i) {
                  final profile = state.profiles[i];
                  return _ProfileTile(
                    profile: profile,
                    selected: profile.name == state.selected,
                    onTap: () => context.read<LoginBloc>().add(
                      LoginProfileSelected(profile.name),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileTile extends StatelessWidget {
  const _ProfileTile({
    required this.profile,
    required this.selected,
    required this.onTap,
  });

  final AwsProfile profile;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = AppTokens.of(context);
    return Semantics(
      selected: selected,
      child: Material(
        color: selected ? theme.colorScheme.outline : Colors.transparent,
        borderRadius: BorderRadius.circular(AppTheme.controlRadius),
        child: InkWell(
          onTap: onTap,
          hoverColor: tokens.rowHover,
          borderRadius: BorderRadius.circular(AppTheme.controlRadius),
          child: SizedBox(
            height: 48,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          profile.name,
                          overflow: TextOverflow.ellipsis,
                          style: selected
                              ? theme.textTheme.bodyMedium!.copyWith(
                                  fontWeight: FontWeight.w500,
                                )
                              : null,
                        ),
                        Text(
                          profileSubtitle(profile),
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall!.copyWith(
                            color: selected ? tokens.secondaryText : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  ProfileKindBadge(profile, onSelected: selected),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LoginForm extends StatefulWidget {
  const _LoginForm();

  @override
  State<_LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends State<_LoginForm> {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _submit() =>
      context.read<LoginBloc>().add(LoginSubmitted(mfaCode: _code.text));

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<LoginBloc, LoginState>(
      listenWhen: (a, b) =>
          a.selected != b.selected || (b.failure != null && a.failure == null),
      // A rejected or used code can't be retried; start over.
      listener: (context, state) => _code.clear(),
      builder: (context, state) {
        final profile = state.profile;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
          child: switch (state.load) {
            ProfilesLoad.loading when state.profiles.isEmpty => const Center(
              child: CircularProgressIndicator(),
            ),
            ProfilesLoad.failed => Center(
              child: Text(
                LocaleKeys.auth_loadFailed.tr(),
                textAlign: TextAlign.center,
              ),
            ),
            _ when state.profiles.isEmpty => const _NoProfiles(),
            _ when profile == null => const SizedBox.shrink(),
            _ => _ProfileForm(
              profile: profile,
              state: state,
              code: _code,
              onSubmit: _submit,
            ),
          },
        );
      },
    );
  }
}

class _ProfileForm extends StatelessWidget {
  const _ProfileForm({
    required this.profile,
    required this.state,
    required this.code,
    required this.onSubmit,
  });

  final AwsProfile profile;
  final LoginState state;
  final TextEditingController code;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = AppTokens.of(context);
    final detail = profileDetail(profile);
    final usesMfa = profile is IamMfaProfile || profile is RoleMfaProfile;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(profile.name, style: theme.textTheme.titleLarge),
        if (detail != null) ...[
          const SizedBox(height: 4),
          SelectableText(
            detail,
            style: tokens.mono.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        const SizedBox(height: 18),
        if (usesMfa)
          ..._mfaFields(context, theme, tokens)
        else if (profile is SsoProfile) ...[
          Text(LocaleKeys.auth_ssoDesc.tr(), style: _secondary(theme, tokens)),
          if (state.submitting) ...[
            const SizedBox(height: 14),
            SsoWaitingBox(prompt: state.ssoPrompt),
          ],
        ] else
          Text(
            LocaleKeys.auth_directDesc.tr(),
            style: _secondary(theme, tokens),
          ),
        const Spacer(),
        if (state.failure case final failure?) ...[
          Text(
            authFailureMessage(failure, conflictProfile: state.conflictProfile),
            style: theme.textTheme.bodySmall!.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
          const SizedBox(height: 10),
        ],
        SizedBox(height: 40, child: _button(context, usesMfa)),
      ],
    );
  }

  List<Widget> _mfaFields(
    BuildContext context,
    ThemeData theme,
    AppTokens tokens,
  ) {
    final storage = context.select<SettingsCubit, CredentialStorage>(
      (c) => c.state.credentialStorage,
    );
    return [
      Text(
        LocaleKeys.auth_mfaCode.tr(),
        style: theme.textTheme.bodySmall!.copyWith(color: tokens.secondaryText),
      ),
      const SizedBox(height: 8),
      Align(
        alignment: Alignment.centerLeft,
        child: MfaCodeField(
          controller: code,
          enabled: !state.submitting,
          onCompleted: (_) => onSubmit(),
        ),
      ),
      const SizedBox(height: 8),
      Text(LocaleKeys.auth_mfaHint.tr(), style: theme.textTheme.bodySmall),
      const SizedBox(height: 18),
      _FieldRow(
        label: LocaleKeys.auth_duration.tr(),
        child: AppDropdown<Duration>(
          semanticLabel: LocaleKeys.auth_duration.tr(),
          value: state.duration,
          items: AppSettings.sessionDurations,
          labelOf: (d) => LocaleKeys.settings_hours.plural(d.inHours),
          onChanged: (d) =>
              context.read<LoginBloc>().add(LoginDurationChanged(d)),
        ),
      ),
      const SizedBox(height: 10),
      _FieldRow(
        label: LocaleKeys.auth_storage.tr(),
        child: Row(
          children: [
            Flexible(
              child: Text(switch (storage) {
                CredentialStorage.memory =>
                  LocaleKeys.settings_storageMemory.tr(),
                CredentialStorage.file => LocaleKeys.settings_storageFile.tr(),
              }, overflow: TextOverflow.ellipsis),
            ),
            const SizedBox(width: 4),
            TextButton(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 6),
              ),
              onPressed: context.goSettings,
              child: Text(LocaleKeys.auth_changeInSettings.tr()),
            ),
          ],
        ),
      ),
    ];
  }

  Widget _button(BuildContext context, bool usesMfa) {
    final bloc = context.read<LoginBloc>();
    if (profile is SsoProfile && state.submitting) {
      return OutlinedButton(
        onPressed: () => bloc.add(const LoginCancelled()),
        child: Text(LocaleKeys.common_cancel.tr()),
      );
    }
    final label = switch (profile) {
      SsoProfile() => LocaleKeys.auth_ssoLogin.tr(),
      DirectProfile() => LocaleKeys.auth_connect.tr(),
      _ => LocaleKeys.auth_login.tr(),
    };
    return ListenableBuilder(
      listenable: code,
      builder: (context, _) {
        final ready =
            !state.submitting &&
            (!usesMfa || code.text.length == MfaCodeField.length);
        return FilledButton(
          onPressed: ready ? onSubmit : null,
          child: state.submitting
              ? const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(label),
        );
      },
    );
  }

  static TextStyle _secondary(ThemeData theme, AppTokens tokens) => theme
      .textTheme
      .bodyMedium!
      .copyWith(color: tokens.secondaryText, height: 1.6);
}

class _FieldRow extends StatelessWidget {
  const _FieldRow({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        SizedBox(
          width: 96,
          child: Text(
            label,
            style: theme.textTheme.bodySmall!.copyWith(
              color: AppTokens.of(context).secondaryText,
            ),
          ),
        ),
        Flexible(child: child),
      ],
    );
  }
}

class _NoProfiles extends StatelessWidget {
  const _NoProfiles();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          LocaleKeys.auth_noProfiles.tr(),
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 6),
        Text(
          LocaleKeys.auth_noProfilesDesc.tr(),
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 14),
        const CopyableCommand('aws configure --profile my-profile'),
        const SizedBox(height: 8),
        const CopyableCommand('aws configure sso'),
      ],
    );
  }
}

class _CliLine extends StatelessWidget {
  const _CliLine();

  @override
  Widget build(BuildContext context) {
    final cli = context.select<CliStatusCubit, CliReady?>((c) => c.state.ready);
    if (cli == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: theme.colorScheme.secondary,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          LocaleKeys.auth_cliLine.tr(args: [cli.version, cli.path]),
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}
