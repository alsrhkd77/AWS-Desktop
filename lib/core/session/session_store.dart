import 'dart:convert';

import '../storage/preferences_store.dart';
import 'session.dart';

/// Remembers the session, the last profile used and the profiles the app
/// created, across restarts. Never stores a secret.
class SessionStore {
  SessionStore(this._prefs);

  final PreferencesStore _prefs;

  /// The saved session, or null if there is none or it has expired.
  Future<Session?> load({DateTime? now}) async {
    final text = await _prefs.getString(PrefKeys.session);
    if (text == null) return null;
    try {
      final json = jsonDecode(text);
      final session = json is Map<String, Object?>
          ? Session.fromJson(json)
          : null;
      if (session == null || session.isExpiredAt(now ?? DateTime.now())) {
        await clear();
        return null;
      }
      return session;
    } on FormatException {
      await clear();
      return null;
    }
  }

  /// Saves [session] if its credentials outlive the app; otherwise forgets
  /// any saved one.
  Future<void> save(Session session) => session.persistable
      ? _prefs.setString(PrefKeys.session, jsonEncode(session.toJson()))
      : clear();

  Future<void> clear() => _prefs.setString(PrefKeys.session, null);

  Future<String?> lastProfile() => _prefs.getString(PrefKeys.lastProfile);

  Future<void> saveLastProfile(String profile) =>
      _prefs.setString(PrefKeys.lastProfile, profile);

  Future<Set<String>> createdProfiles() async => {
    ...?await _prefs.getStringList(PrefKeys.createdProfiles),
  };

  Future<void> saveCreatedProfiles(Set<String> profiles) =>
      _prefs.setStringList(PrefKeys.createdProfiles, profiles.toList()..sort());
}
