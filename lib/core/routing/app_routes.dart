import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Route paths. Screens navigate only through the helpers below.
abstract final class AppRoutes {
  /// Checks the AWS CLI, then redirects.
  static const startup = '/';

  /// Shown instead of login while no usable AWS CLI is found.
  static const setup = '/setup';

  /// Shown while no one is logged in.
  static const login = '/login';
  static const s3 = '/s3';
  static const settings = '/settings';
  static const logs = '/settings/logs';
}

extension AppNavigation on BuildContext {
  void goS3() => go(AppRoutes.s3);

  /// Opens [bucket] at [prefix] (empty for the root, otherwise ending in /).
  void goS3Folder(String bucket, [String prefix = '']) => go(
    Uri(
      path: AppRoutes.s3,
      queryParameters: {
        'bucket': bucket,
        if (prefix.isNotEmpty) 'prefix': prefix,
      },
    ).toString(),
  );
  void goSettings() => go(AppRoutes.settings);
  void goLogs() => go(AppRoutes.logs);
  void goStartup() => go(AppRoutes.startup);
  void goLogin() => go(AppRoutes.login);
}
