import 'package:easy_localization/easy_localization.dart';

import '../l10n/locale_keys.g.dart';
import 'session.dart';

/// Short badge text for a profile kind: `IAM+MFA`, `SSO`, …
String profileKindLabel(ProfileKind kind) => switch (kind) {
  ProfileKind.iamMfa => LocaleKeys.auth_kindIamMfa.tr(),
  ProfileKind.roleMfa => LocaleKeys.auth_kindRoleMfa.tr(),
  ProfileKind.sso => LocaleKeys.auth_kindSso.tr(),
  ProfileKind.direct => LocaleKeys.auth_kindDirect.tr(),
};

/// `42분 남음` or `3시간 남음`; null when the session has no expiry.
String? timeLeftLabel(Session session, DateTime now) {
  final expiresAt = session.expiresAt;
  if (expiresAt == null) return null;
  final left = expiresAt.difference(now);
  if (left <= Duration.zero) return LocaleKeys.session_expired.tr();
  if (left >= const Duration(hours: 1)) {
    return LocaleKeys.session_hoursLeft.tr(args: ['${left.inHours}']);
  }
  // Rounded up, so the last minute still reads "1 min".
  final minutes = (left.inSeconds + 59) ~/ 60;
  return LocaleKeys.session_minutesLeft.tr(args: ['$minutes']);
}
