import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../logging/app_logging.dart';
import '../logging/log_entry.dart';
import 'settings_repository.dart';
import 'app_settings.dart';

/// Holds the current [AppSettings] and persists every change.
class SettingsCubit extends Cubit<AppSettings> {
  SettingsCubit(this._repository, AppSettings initial) : super(initial);

  final SettingsRepository _repository;

  Future<void> setThemeMode(ThemeMode mode) async {
    emit(state.copyWith(themeMode: mode));
    await _repository.saveThemeMode(mode);
  }

  Future<void> setLanguage(AppLanguage language) async {
    emit(state.copyWith(language: language));
    await _repository.saveLanguage(language);
  }

  Future<void> setCredentialStorage(CredentialStorage storage) async {
    emit(state.copyWith(credentialStorage: storage));
    await _repository.saveCredentialStorage(storage);
    AppLog.app.infoEvent('credential storage changed', {
      'storage': storage.name,
    });
  }

  Future<void> setCliPath(String? path) async {
    emit(state.copyWith(cliPath: () => path));
    await _repository.saveCliPath(path);
  }

  Future<void> setDebugLogging(bool enabled) async {
    emit(state.copyWith(debugLogging: enabled));
    AppLogging.setDebug(enabled);
    await _repository.saveDebugLogging(enabled);
    AppLog.app.infoEvent('debug logging changed', {'enabled': enabled});
  }

  Future<void> setDownloadDir(String? path) async {
    emit(state.copyWith(downloadDir: () => path));
    await _repository.saveDownloadDir(path);
  }

  Future<void> setSessionDuration(Duration duration) async {
    emit(state.copyWith(sessionDuration: duration));
    await _repository.saveSessionDuration(duration);
  }

  /// Back to defaults after the stored data was deleted.
  void reset() {
    AppLogging.setDebug(AppSettings.defaults.debugLogging);
    emit(AppSettings.defaults);
  }
}
