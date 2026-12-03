import 'dart:io';

import '../aws_config/aws_config_files.dart';
import '../logging/app_logging.dart';
import '../logging/log_entry.dart';
import '../session/session_store.dart';
import 'preferences_store.dart';

/// Deletes everything the app stored: preferences, the saved session and
/// log files, and on request the `<profile>-mfa` profiles it created.
///
/// Never touches profiles the user made in `~/.aws`.
class AppDataCleaner {
  AppDataCleaner({
    required this._preferences,
    required this._logging,
    required this._sessionStore,
    required this._awsFiles,
  });

  final PreferencesStore _preferences;
  final AppLogging _logging;
  final SessionStore _sessionStore;
  final AwsConfigFiles _awsFiles;

  Future<Set<String>> createdProfiles() => _sessionStore.createdProfiles();

  /// Returns false if the created profiles could not be removed; they are
  /// then still tracked so a later attempt can remove them.
  Future<bool> deleteAll({bool removeCreatedProfiles = false}) async {
    final created = await _sessionStore.createdProfiles();
    await _preferences.clearAll();
    _logging.deleteAll();
    AppLog.app.infoEvent('all app data deleted');

    var kept = created;
    var ok = true;
    if (removeCreatedProfiles) {
      try {
        await _awsFiles.removeProfiles(created);
        kept = const {};
      } on FileSystemException catch (e) {
        ok = false;
        AppLog.auth.warningEvent('removing app profiles failed', error: e);
      }
    }
    // Still in ~/.aws, so a later login must not mistake them for the
    // user's own profiles.
    if (kept.isNotEmpty) await _sessionStore.saveCreatedProfiles(kept);
    return ok;
  }
}
