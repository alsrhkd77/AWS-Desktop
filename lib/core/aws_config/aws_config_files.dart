import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../logging/log_entry.dart';
import 'ini_document.dart';

/// The parsed contents of the user's AWS config and credentials files.
final class AwsConfigSnapshot {
  const AwsConfigSnapshot({required this.config, required this.credentials});

  /// `~/.aws/config` sections, named as written (`default`, `profile x`,
  /// `sso-session y`).
  final Map<String, Map<String, String>> config;

  /// `~/.aws/credentials` sections, named by profile.
  final Map<String, Map<String, String>> credentials;

  /// Every profile name defined in either file.
  Set<String> get profileNames => {
    for (final name in config.keys)
      if (name == 'default')
        name
      else if (name.startsWith('profile '))
        name.substring('profile '.length).trim(),
    ...credentials.keys,
  };

  /// Config and credentials values of [profile] merged; credentials win.
  Map<String, String> profile(String profile) => {
    ...?config[profile == 'default' ? 'default' : 'profile $profile'],
    ...?credentials[profile],
  };

  Map<String, String>? ssoSession(String name) => config['sso-session $name'];
}

/// Locates and reads the AWS CLI's files. The app only reads them, except
/// for removing profiles it created itself.
class AwsConfigFiles {
  AwsConfigFiles({Map<String, String>? environment})
    : _env = environment ?? Platform.environment;

  final Map<String, String> _env;

  String get _home =>
      _env['USERPROFILE'] ?? _env['HOME'] ?? Directory.current.path;

  String get configPath =>
      _expand(_env['AWS_CONFIG_FILE']) ?? p.join(_home, '.aws', 'config');

  String get credentialsPath =>
      _expand(_env['AWS_SHARED_CREDENTIALS_FILE']) ??
      p.join(_home, '.aws', 'credentials');

  String get _ssoCacheDir => p.join(_home, '.aws', 'sso', 'cache');

  Future<AwsConfigSnapshot> read() async => AwsConfigSnapshot(
    config: IniDocument.parse(await _readOrEmpty(configPath)),
    credentials: IniDocument.parse(await _readOrEmpty(credentialsPath)),
  );

  /// When the cached SSO token for [startUrl] expires, or null if the CLI
  /// has no token for it.
  Future<DateTime?> ssoTokenExpiry(String startUrl) async {
    final dir = Directory(_ssoCacheDir);
    if (!await dir.exists()) return null;
    DateTime? latest;
    await for (final entry in dir.list()) {
      if (entry is! File || !entry.path.endsWith('.json')) continue;
      try {
        final json = jsonDecode(await entry.readAsString());
        if (json is! Map ||
            json['startUrl'] != startUrl ||
            json['accessToken'] == null) {
          continue;
        }
        final expiry = _parseExpiry(json['expiresAt']);
        if (expiry != null && (latest == null || expiry.isAfter(latest))) {
          latest = expiry;
        }
      } on Object {
        // Not a token file, or one being written right now.
      }
    }
    return latest;
  }

  /// Deletes [profiles] from both files and leaves everything else as is.
  Future<void> removeProfiles(Set<String> profiles) async {
    if (profiles.isEmpty) return;
    await _rewrite(credentialsPath, profiles);
    await _rewrite(configPath, {for (final name in profiles) 'profile $name'});
    AppLog.auth.infoEvent('app profiles removed', {
      'profiles': profiles.toList(),
    });
  }

  Future<void> _rewrite(String path, Set<String> sections) async {
    final file = File(path);
    if (!await file.exists()) return;
    final text = await file.readAsString();
    final updated = IniDocument.removeSections(text, sections);
    if (updated == text) return;
    // Write next to the file first so a failure never leaves it half written.
    final temp = File('$path.aws-desktop.tmp');
    await temp.writeAsString(updated, flush: true);
    await temp.rename(path);
  }

  static Future<String> _readOrEmpty(String path) async {
    final file = File(path);
    return await file.exists() ? file.readAsString() : '';
  }

  String? _expand(String? path) {
    if (path == null || path.isEmpty) return null;
    return path.startsWith('~') ? p.join(_home, path.substring(2)) : path;
  }

  /// The CLI writes `2026-12-03T10:00:00Z`; older versions end in `UTC`.
  static DateTime? _parseExpiry(Object? value) => value is String
      ? DateTime.tryParse(value.replaceFirst(RegExp(r'UTC$'), 'Z'))
      : null;
}
