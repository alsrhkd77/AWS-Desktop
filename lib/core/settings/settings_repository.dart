import 'package:material_ui/material_ui.dart';

import '../storage/preferences_store.dart';
import 'app_settings.dart';

/// Loads and saves [AppSettings]. Unknown stored values fall back to defaults.
class SettingsRepository {
  SettingsRepository(this._store);

  final PreferencesStore _store;

  Future<AppSettings> load() async {
    const d = AppSettings.defaults;
    final seconds = await _store.getInt(PrefKeys.sessionDurationSeconds);
    final duration = seconds == null ? null : Duration(seconds: seconds);
    return AppSettings(
      themeMode: _byName(
        ThemeMode.values,
        await _store.getString(PrefKeys.themeMode),
        d.themeMode,
      ),
      language: _byName(
        AppLanguage.values,
        await _store.getString(PrefKeys.language),
        d.language,
      ),
      credentialStorage: _byName(
        CredentialStorage.values,
        await _store.getString(PrefKeys.credentialStorage),
        d.credentialStorage,
      ),
      cliPath: await _store.getString(PrefKeys.cliPath),
      debugLogging:
          await _store.getBool(PrefKeys.debugLogging) ?? d.debugLogging,
      downloadDir: await _store.getString(PrefKeys.downloadDir),
      sessionDuration: AppSettings.sessionDurations.contains(duration)
          ? duration!
          : d.sessionDuration,
    );
  }

  Future<void> saveThemeMode(ThemeMode mode) =>
      _store.setString(PrefKeys.themeMode, mode.name);

  Future<void> saveLanguage(AppLanguage language) =>
      _store.setString(PrefKeys.language, language.name);

  Future<void> saveCredentialStorage(CredentialStorage storage) =>
      _store.setString(PrefKeys.credentialStorage, storage.name);

  Future<void> saveCliPath(String? path) =>
      _store.setString(PrefKeys.cliPath, path);

  Future<void> saveDebugLogging(bool enabled) =>
      _store.setBool(PrefKeys.debugLogging, enabled);

  Future<void> saveDownloadDir(String? path) =>
      _store.setString(PrefKeys.downloadDir, path);

  Future<void> saveSessionDuration(Duration duration) =>
      _store.setInt(PrefKeys.sessionDurationSeconds, duration.inSeconds);

  static T _byName<T extends Enum>(List<T> values, String? name, T fallback) =>
      values.firstWhere((v) => v.name == name, orElse: () => fallback);
}
