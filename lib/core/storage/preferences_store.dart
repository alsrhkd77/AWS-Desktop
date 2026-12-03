import 'package:shared_preferences/shared_preferences.dart';

/// A stored preference name tied to its value type.
final class PrefKey<T> {
  const PrefKey(this.name);

  final String name;
}

/// All preference keys the app writes. Delete-all clears every one of them.
abstract final class PrefKeys {
  static const themeMode = PrefKey<String>('settings.theme_mode');
  static const language = PrefKey<String>('settings.language');
  static const credentialStorage = PrefKey<String>(
    'settings.credential_storage',
  );
  static const cliPath = PrefKey<String>('settings.cli_path');
  static const debugLogging = PrefKey<bool>('settings.debug_logging');
  static const downloadDir = PrefKey<String>('settings.download_dir');
  static const sessionDurationSeconds = PrefKey<int>(
    'settings.session_duration_seconds',
  );

  /// The last session whose credentials outlive the app, as JSON.
  static const session = PrefKey<String>('auth.session');
  static const lastProfile = PrefKey<String>('auth.last_profile');

  /// `<profile>-mfa` profiles this app wrote to `~/.aws/credentials`.
  static const createdProfiles = PrefKey<List<String>>('auth.created_profiles');
}

/// Typed access to shared_preferences.
class PreferencesStore {
  PreferencesStore(this._prefs);

  final SharedPreferencesAsync _prefs;

  Future<String?> getString(PrefKey<String> key) => _prefs.getString(key.name);

  Future<bool?> getBool(PrefKey<bool> key) => _prefs.getBool(key.name);

  Future<int?> getInt(PrefKey<int> key) => _prefs.getInt(key.name);

  Future<List<String>?> getStringList(PrefKey<List<String>> key) =>
      _prefs.getStringList(key.name);

  /// A null [value] removes the key.
  Future<void> setString(PrefKey<String> key, String? value) => value == null
      ? _prefs.remove(key.name)
      : _prefs.setString(key.name, value);

  Future<void> setBool(PrefKey<bool> key, bool value) =>
      _prefs.setBool(key.name, value);

  Future<void> setInt(PrefKey<int> key, int value) =>
      _prefs.setInt(key.name, value);

  Future<void> setStringList(PrefKey<List<String>> key, List<String> value) =>
      _prefs.setStringList(key.name, value);

  /// Removes everything this app stored.
  Future<void> clearAll() => _prefs.clear();
}
