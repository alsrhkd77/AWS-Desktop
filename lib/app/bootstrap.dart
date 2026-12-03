import 'dart:async';
import 'dart:ui';

import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/window_manager.dart';

import '../core/logging/app_logging.dart';
import '../core/logging/crash_marker.dart';
import '../core/logging/log_entry.dart';
import '../core/platform/app_environment.dart';
import '../core/session/session_store.dart';
import '../core/settings/settings_repository.dart';
import '../core/storage/preferences_store.dart';
import 'app.dart';

/// Initializes the window, settings and logging, then starts the app.
Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();
  _configureWindow();

  await EasyLocalization.ensureInitialized();
  _routeEasyLocalizationLogs();

  final (supportDir, logDir) = await AppEnvironment.resolveDirectories();
  final preferences = PreferencesStore(SharedPreferencesAsync());
  final settingsRepository = SettingsRepository(preferences);
  final settings = await settingsRepository.load();

  final logging = AppLogging.start(
    directory: logDir,
    debug: settings.debugLogging,
  );
  final crashMarker = CrashMarker(supportDir);
  final previousRunCrashed = crashMarker.begin();
  _installErrorHandlers();

  final environment = AppEnvironment(
    appVersion: await AppEnvironment.loadVersion(),
    os: AppEnvironment.describeOs(),
    supportDirectory: supportDir,
    logDirectory: logDir,
    previousRunCrashed: previousRunCrashed,
  );
  AppLog.app.infoEvent('app started', {
    'version': environment.appVersion,
    'os': environment.os,
  });
  if (previousRunCrashed) {
    AppLog.app.warningEvent('previous run did not exit cleanly');
  }
  final sessionStore = SessionStore(preferences);
  final session = await sessionStore.load();
  if (session != null) {
    AppLog.auth.infoEvent('session restored', {'profile': session.profile});
  }

  final deviceLocale = PlatformDispatcher.instance.locale;
  runApp(
    EasyLocalization(
      supportedLocales: const [Locale('en'), Locale('ko')],
      fallbackLocale: const Locale('en'),
      startLocale: settings.language.resolve(deviceLocale),
      useOnlyLangCode: true,
      saveLocale: false,
      path: 'assets/translations',
      child: AwsDesktopApp(
        environment: environment,
        preferences: preferences,
        settingsRepository: settingsRepository,
        initialSettings: settings,
        sessionStore: sessionStore,
        initialSession: session,
        logging: logging,
        crashMarker: crashMarker,
      ),
    ),
  );
}

void _configureWindow() {
  try {
    final window = WindowManager.instance.getCurrent();
    if (window == null) return;
    window.minimumSize = const Size(1024, 640).toNative();
    window.setSize(const Size(1280, 800).toNative(), false);
    window.center();
  } on Object catch (e) {
    // The app still works at the runner's default size.
    debugPrint('window setup failed: $e');
  }
}

/// easy_localization prints to the console by default; keep only warnings
/// and errors, in our own log.
void _routeEasyLocalizationLogs() {
  EasyLocalization.logger.printer = (object, {name, stackTrace, level}) {
    if (level?.name == 'warning' || level?.name == 'error') {
      AppLog.app.warningEvent('localization: $object', stackTrace: stackTrace);
    }
  };
}

void _installErrorHandlers() {
  final presentError = FlutterError.onError;
  FlutterError.onError = (details) {
    AppLog.ui.errorEvent(
      'flutter error',
      error: details.exception,
      stackTrace: details.stack,
    );
    presentError?.call(details);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    AppLog.app.errorEvent('uncaught error', error: error, stackTrace: stack);
    return true;
  };
}
