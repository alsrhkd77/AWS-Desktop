import 'dart:async';
import 'dart:ui';

import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/aws_cli/aws_cli.dart';
import '../core/aws_cli/aws_cli_locator.dart';
import '../core/aws_cli/cli_status_cubit.dart';
import '../core/aws_cli/process_aws_cli.dart';
import '../core/aws_config/aws_config_files.dart';
import '../core/command_history/command_history_cubit.dart';
import '../core/logging/app_logging.dart';
import '../core/logging/crash_marker.dart';
import '../core/logging/log_entry.dart';
import '../core/logging/log_exporter.dart';
import '../core/logging/log_reader.dart';
import '../core/platform/app_environment.dart';
import '../core/session/session.dart';
import '../core/session/session_bloc.dart';
import '../core/session/session_store.dart';
import '../core/settings/app_settings.dart';
import '../core/settings/settings_cubit.dart';
import '../core/settings/settings_repository.dart';
import '../core/storage/app_data_cleaner.dart';
import '../core/storage/preferences_store.dart';
import '../core/theme/app_theme.dart';
import '../features/auth/data/auth_repository.dart';
import '../features/auth/data/profile_repository.dart';
import '../features/s3/data/s3_repository.dart';
import '../features/s3/data/transfer_runner.dart';
import '../features/s3/presentation/transfer/transfer_queue_bloc.dart';
import 'router/app_router.dart';

/// Root widget: app-wide repositories and blocs, theme, locale and router.
class AwsDesktopApp extends StatefulWidget {
  const AwsDesktopApp({
    super.key,
    required this.environment,
    required this.preferences,
    required this.settingsRepository,
    required this.initialSettings,
    required this.sessionStore,
    this.initialSession,
    required this.logging,
    required this.crashMarker,
    this.cli,
    this.locator,
    this.awsFiles,
  });

  final AppEnvironment environment;
  final PreferencesStore preferences;
  final SettingsRepository settingsRepository;
  final AppSettings initialSettings;
  final SessionStore sessionStore;

  /// A saved session still valid at startup.
  final Session? initialSession;
  final AppLogging logging;
  final CrashMarker crashMarker;

  /// Overridable for tests.
  final AwsCli? cli;
  final AwsCliLocator? locator;
  final AwsConfigFiles? awsFiles;

  @override
  State<AwsDesktopApp> createState() => _AwsDesktopAppState();
}

class _AwsDesktopAppState extends State<AwsDesktopApp> {
  late final AwsCli _cli = widget.cli ?? ProcessAwsCli();
  late final SettingsCubit _settings = SettingsCubit(
    widget.settingsRepository,
    widget.initialSettings,
  );
  late final CliStatusCubit _cliStatus = CliStatusCubit(
    locator: widget.locator ?? AwsCliLocator(),
    cli: _cli,
    configuredPath: () => _settings.state.cliPath,
  )..check();
  late final CommandHistoryCubit _history = CommandHistoryCubit(_cli);
  late final AwsConfigFiles _awsFiles = widget.awsFiles ?? AwsConfigFiles();
  late final SessionBloc _session = SessionBloc(
    store: widget.sessionStore,
    cli: _cli,
    initial: widget.initialSession,
  );
  late final S3Repository _s3 = S3Repository(
    cli: _cli,
    credentials: () => _session.state.session?.credentials,
  );
  late final TransferQueueBloc _transfers = TransferQueueBloc(
    TransferRunner(
      cli: _cli,
      credentials: () => _session.state.session?.credentials,
    ),
  );

  /// Transfers stop on logout; they would run with the next user's login.
  late final StreamSubscription<bool> _signedIn = _session.stream
      .map((s) => s.signedIn)
      .distinct()
      .where((signedIn) => !signedIn)
      .listen((_) => _transfers.add(const TransfersCancelledAll()));
  late final GoRouter _router = buildAppRouter(_cliStatus, _session);
  late final AppLifecycleListener _lifecycle = AppLifecycleListener(
    onExitRequested: _onExitRequested,
  );

  @override
  void initState() {
    super.initState();
    _lifecycle;
    _signedIn;
  }

  Future<AppExitResponse> _onExitRequested() async {
    AppLog.app.infoEvent('app exiting');
    widget.crashMarker.end();
    await widget.logging.close();
    return AppExitResponse.exit;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _router.dispose();
    unawaited(_signedIn.cancel());
    unawaited(_transfers.close());
    unawaited(_session.close());
    unawaited(_history.close());
    unawaited(_cliStatus.close());
    unawaited(_settings.close());
    unawaited(_cli.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider.value(value: widget.environment),
        RepositoryProvider.value(value: widget.logging),
        RepositoryProvider.value(value: _cli),
        RepositoryProvider.value(value: _awsFiles),
        RepositoryProvider.value(value: widget.sessionStore),
        RepositoryProvider(
          create: (_) =>
              ProfileRepository(files: _awsFiles, store: widget.sessionStore),
        ),
        RepositoryProvider(
          create: (_) => AuthRepository(
            cli: _cli,
            files: _awsFiles,
            store: widget.sessionStore,
          ),
        ),
        RepositoryProvider.value(value: _s3),
        RepositoryProvider(
          create: (_) => LogReader(widget.environment.logDirectory),
        ),
        RepositoryProvider(
          create: (_) => LogExporter(widget.environment.logDirectory),
        ),
        RepositoryProvider(
          create: (_) => AppDataCleaner(
            preferences: widget.preferences,
            logging: widget.logging,
            sessionStore: widget.sessionStore,
            awsFiles: _awsFiles,
          ),
        ),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider.value(value: _settings),
          BlocProvider.value(value: _cliStatus),
          BlocProvider.value(value: _history),
          BlocProvider.value(value: _session),
          BlocProvider.value(value: _transfers),
        ],
        child: BlocBuilder<SettingsCubit, AppSettings>(
          buildWhen: (a, b) => a.themeMode != b.themeMode,
          builder: (context, settings) => MaterialApp.router(
            title: 'AWS-Desktop',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: settings.themeMode,
            routerConfig: _router,
            locale: context.locale,
            supportedLocales: context.supportedLocales,
            localizationsDelegates: appLocalizationDelegates(context),
          ),
        ),
      ),
    );
  }
}

/// The app's translations plus the Material, widgets and Cupertino strings.
///
/// easy_localization's own list uses flutter_localizations' Material
/// delegate, which material_ui widgets don't read.
List<LocalizationsDelegate<Object?>> appLocalizationDelegates(
  BuildContext context,
) => [
  context.localizationDelegates.first,
  GlobalMaterialLocalizations.delegate,
  GlobalWidgetsLocalizations.delegate,
  GlobalCupertinoLocalizations.delegate,
];
