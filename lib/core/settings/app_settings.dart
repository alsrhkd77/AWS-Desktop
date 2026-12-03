import 'package:equatable/equatable.dart';
import 'package:material_ui/material_ui.dart';

/// Where temporary MFA credentials are kept after login.
enum CredentialStorage {
  /// Only in this app's memory, passed to the CLI as environment variables.
  memory,

  /// Written to `~/.aws/credentials` as a `<profile>-mfa` profile, so
  /// terminal `aws` commands can use it too.
  file,
}

/// UI language. [system] follows the OS language.
enum AppLanguage {
  system(null),
  english('en'),
  korean('ko');

  const AppLanguage(this.code);

  final String? code;

  /// The locale to show. The system language falls back to English unless
  /// it is Korean.
  Locale resolve(Locale deviceLocale) => switch (this) {
    english => const Locale('en'),
    korean => const Locale('ko'),
    system =>
      deviceLocale.languageCode == 'ko'
          ? const Locale('ko')
          : const Locale('en'),
  };
}

/// User preferences stored in shared_preferences.
final class AppSettings extends Equatable {
  const AppSettings({
    this.themeMode = ThemeMode.system,
    this.language = AppLanguage.system,
    this.credentialStorage = CredentialStorage.memory,
    this.cliPath,
    this.debugLogging = false,
    this.downloadDir,
    this.sessionDuration = const Duration(hours: 12),
  });

  static const defaults = AppSettings();

  /// Session lengths offered for MFA logins.
  static const sessionDurations = [
    Duration(hours: 1),
    Duration(hours: 12),
    Duration(hours: 36),
  ];

  final ThemeMode themeMode;
  final AppLanguage language;
  final CredentialStorage credentialStorage;

  /// A user-chosen `aws` executable. Null means search automatically.
  final String? cliPath;
  final bool debugLogging;

  /// Default download folder. Null means ask every time.
  final String? downloadDir;
  final Duration sessionDuration;

  AppSettings copyWith({
    ThemeMode? themeMode,
    AppLanguage? language,
    CredentialStorage? credentialStorage,
    String? Function()? cliPath,
    bool? debugLogging,
    String? Function()? downloadDir,
    Duration? sessionDuration,
  }) => AppSettings(
    themeMode: themeMode ?? this.themeMode,
    language: language ?? this.language,
    credentialStorage: credentialStorage ?? this.credentialStorage,
    cliPath: cliPath != null ? cliPath() : this.cliPath,
    debugLogging: debugLogging ?? this.debugLogging,
    downloadDir: downloadDir != null ? downloadDir() : this.downloadDir,
    sessionDuration: sessionDuration ?? this.sessionDuration,
  );

  @override
  List<Object?> get props => [
    themeMode,
    language,
    credentialStorage,
    cliPath,
    debugLogging,
    downloadDir,
    sessionDuration,
  ];
}
