import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/aws_cli/cli_status_cubit.dart';
import '../../core/logging/log_entry.dart';
import '../../core/session/session_bloc.dart';
import '../../features/auth/presentation/login_page.dart';
import '../../features/cli_setup/presentation/cli_setup_page.dart';
import '../../features/cli_setup/presentation/startup_page.dart';
import '../../features/logs/presentation/logs_page.dart';
import '../../features/s3/domain/s3_location.dart';
import '../../features/s3/presentation/s3_page.dart';
import '../../features/settings/presentation/settings_page.dart';
import '../shell/app_shell.dart';
import '../../core/routing/app_routes.dart';

/// Builds the app's [GoRouter].
///
/// Until a usable AWS CLI is found every location redirects to the setup
/// screen, and until someone logs in, to the login screen. While a check
/// runs, nothing redirects, so re-checking from settings keeps the user
/// where they are.
GoRouter buildAppRouter(CliStatusCubit cliStatus, SessionBloc session) {
  final router = GoRouter(
    initialLocation: AppRoutes.startup,
    refreshListenable: Listenable.merge([
      _StreamListenable(cliStatus.stream),
      // Only signing in or out moves the user; expiry shows a dialog.
      _StreamListenable(session.stream.map((s) => s.signedIn).distinct()),
    ]),
    redirect: (context, state) => redirectFor(
      cliStatus.state,
      location: state.matchedLocation,
      signedIn: session.state.signedIn,
    ),
    routes: [
      GoRoute(
        path: AppRoutes.startup,
        pageBuilder: (context, state) =>
            const NoTransitionPage(child: StartupPage()),
      ),
      GoRoute(
        path: AppRoutes.setup,
        pageBuilder: (context, state) =>
            const NoTransitionPage(child: CliSetupPage()),
      ),
      GoRoute(
        path: AppRoutes.login,
        pageBuilder: (context, state) =>
            const NoTransitionPage(child: LoginPage()),
      ),
      StatefulShellRoute.indexedStack(
        pageBuilder: (context, state, shell) =>
            NoTransitionPage(child: AppShell(navigationShell: shell)),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.s3,
                // One route for every folder, so the page and its state
                // stay while the user moves between buckets and folders.
                pageBuilder: (context, state) => NoTransitionPage(
                  child: S3Page(location: s3LocationFrom(state.uri)),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.settings,
                pageBuilder: (context, state) =>
                    const NoTransitionPage(child: SettingsPage()),
                routes: [
                  GoRoute(
                    path: 'logs',
                    pageBuilder: (context, state) =>
                        const NoTransitionPage(child: LogsPage()),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
  router.routeInformationProvider.addListener(() {
    final uri = router.routeInformationProvider.value.uri;
    AppLog.ui.debugEvent('navigate', {'to': uri.path});
  });
  return router;
}

/// Where to go for [location]; null means stay.
@visibleForTesting
String? redirectFor(
  CliStatus status, {
  required String location,
  required bool signedIn,
}) {
  if (status.probe == null) {
    return location == AppRoutes.startup ? null : AppRoutes.startup;
  }
  if (status.checking) return null;
  // Settings and logs work without the CLI or a login, so changing options
  // and reporting a problem stay possible.
  final open = location.startsWith(AppRoutes.settings);
  if (!status.isReady) {
    return open || location == AppRoutes.setup ? null : AppRoutes.setup;
  }
  if (!signedIn) {
    return open || location == AppRoutes.login ? null : AppRoutes.login;
  }
  const gates = {AppRoutes.startup, AppRoutes.setup, AppRoutes.login};
  return gates.contains(location) ? AppRoutes.s3 : null;
}

/// Lets [GoRouter] re-run redirects whenever a bloc emits.
final class _StreamListenable extends ChangeNotifier {
  _StreamListenable(Stream<Object?> stream) {
    _subscription = stream.listen((_) => notifyListeners());
  }

  late final StreamSubscription<Object?> _subscription;

  @override
  void dispose() {
    unawaited(_subscription.cancel());
    super.dispose();
  }
}
