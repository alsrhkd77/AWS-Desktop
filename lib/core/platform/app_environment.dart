import 'dart:io';

import 'package:package_info_plus/package_info_plus.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Facts about this installation that do not change while the app runs.
final class AppEnvironment {
  const AppEnvironment({
    required this.appVersion,
    required this.os,
    required this.supportDirectory,
    required this.logDirectory,
    required this.previousRunCrashed,
  });

  /// `1.0.0+1` style version from the build.
  final String appVersion;

  /// OS name and version, for diagnostics.
  final String os;

  /// Where settings and logs live; the user can open it from settings.
  final Directory supportDirectory;
  final Directory logDirectory;
  final bool previousRunCrashed;

  static Future<(Directory support, Directory logs)>
  resolveDirectories() async {
    final support = await getApplicationSupportDirectory();
    return (support, Directory(p.join(support.path, 'logs')));
  }

  static Future<String> loadVersion() async {
    final info = await PackageInfo.fromPlatform();
    return '${info.version}+${info.buildNumber}';
  }

  static String describeOs() =>
      '${Platform.operatingSystem} ${Platform.operatingSystemVersion}';
}
