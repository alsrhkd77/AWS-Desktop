import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/l10n/locale_keys.g.dart';
import '../../../core/session/session_labels.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_theme.dart';
import '../data/auth_repository.dart';
import '../domain/auth_failure.dart';
import '../domain/aws_profile.dart';

/// What the login screen and dialog say about a failed login.
String authFailureMessage(
  AuthFailure failure, {
  String? conflictProfile,
}) => switch (failure) {
  AuthFailure.invalidMfa => LocaleKeys.auth_failure_invalidMfa.tr(),
  AuthFailure.invalidCredentials =>
    LocaleKeys.auth_failure_invalidCredentials.tr(),
  AuthFailure.accessDenied => LocaleKeys.auth_failure_accessDenied.tr(),
  AuthFailure.durationTooLong => LocaleKeys.auth_failure_durationTooLong.tr(),
  AuthFailure.expired => LocaleKeys.auth_failure_expired.tr(),
  AuthFailure.profileNotFound => LocaleKeys.auth_failure_profileNotFound.tr(),
  AuthFailure.profileConflict => LocaleKeys.auth_failure_profileConflict.tr(
    args: [conflictProfile ?? ''],
  ),
  AuthFailure.network => LocaleKeys.auth_failure_network.tr(),
  AuthFailure.timeout => LocaleKeys.auth_failure_timeout.tr(),
  AuthFailure.cancelled => LocaleKeys.auth_failure_cancelled.tr(),
  AuthFailure.cliMissing => LocaleKeys.auth_failure_cliMissing.tr(),
  AuthFailure.unknown => LocaleKeys.auth_failure_unknown.tr(),
};

/// The second line of a profile in the list.
String profileSubtitle(AwsProfile profile) => switch (profile) {
  RoleMfaProfile(:final sourceProfile, :final roleName) =>
    '$sourceProfile → $roleName',
  SsoProfile(:final host) => host,
  _ => profile.region ?? '—',
};

/// The identifier shown under the profile name in the form.
String? profileDetail(AwsProfile profile) => switch (profile) {
  IamMfaProfile(:final mfaSerial) => mfaSerial,
  RoleMfaProfile(:final roleArn) => roleArn,
  SsoProfile(:final startUrl) => startUrl,
  DirectProfile(:final region) => region,
};

/// Rounded label such as `IAM+MFA`.
class ProfileKindBadge extends StatelessWidget {
  const ProfileKindBadge(this.profile, {super.key, this.onSelected = false});

  final AwsProfile profile;

  /// On a selected row the badge needs the page color to stand out.
  final bool onSelected;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: onSelected
            ? Theme.of(context).colorScheme.surface
            : tokens.neutralChip,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        profileKindLabel(profile.kind),
        style: Theme.of(context).textTheme.labelSmall!
            .copyWith(color: tokens.onNeutralChip),
      ),
    );
  }
}

/// Shown while `aws sso login` waits for the browser.
class SsoWaitingBox extends StatelessWidget {
  const SsoWaitingBox({super.key, this.prompt});

  final SsoPrompt? prompt;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = AppTokens.of(context);
    final code = prompt?.code;
    final url = prompt?.url;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: theme.colorScheme.outline),
        borderRadius: BorderRadius.circular(AppTheme.controlRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const SizedBox.square(
                dimension: 14,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(LocaleKeys.auth_ssoWaiting.tr())),
            ],
          ),
          if (code != null) ...[
            const SizedBox(height: 10),
            Text(
              LocaleKeys.auth_ssoCode.tr(),
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 4),
            SelectableText(
              code,
              style: tokens.mono.copyWith(
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (url != null) ...[
            const SizedBox(height: 6),
            TextButton.icon(
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              onPressed: () => launchUrl(Uri.parse(url)),
              icon: const Icon(Icons.open_in_new, size: 14),
              label: Text(LocaleKeys.auth_ssoOpenAgain.tr()),
            ),
          ],
        ],
      ),
    );
  }
}
