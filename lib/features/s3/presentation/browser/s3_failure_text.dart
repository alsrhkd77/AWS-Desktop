import 'package:easy_localization/easy_localization.dart';

import '../../../../core/l10n/locale_keys.g.dart';
import '../../domain/s3_failure.dart';

String s3FailureMessage(S3Failure failure) => switch (failure) {
  S3Failure.accessDenied => LocaleKeys.s3_failure_accessDenied.tr(),
  S3Failure.notFound => LocaleKeys.s3_failure_notFound.tr(),
  S3Failure.expired => LocaleKeys.s3_failure_expired.tr(),
  S3Failure.network => LocaleKeys.s3_failure_network.tr(),
  S3Failure.unknown => LocaleKeys.s3_failure_unknown.tr(),
};
