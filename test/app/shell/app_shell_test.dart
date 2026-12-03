import 'dart:async';

import 'package:aws_desktop/app/shell/app_shell.dart';
import 'package:aws_desktop/core/aws_cli/aws_cli.dart';
import 'package:aws_desktop/core/aws_cli/cli_result.dart';
import 'package:aws_desktop/core/command_history/command_history_cubit.dart';
import 'package:aws_desktop/core/l10n/locale_keys.g.dart';
import 'package:aws_desktop/core/session/session_bloc.dart';
import 'package:aws_desktop/core/session/session_store.dart';
import 'package:aws_desktop/core/theme/app_theme.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

class _MockCli extends Mock implements AwsCli {}

class _MockStore extends Mock implements SessionStore {}

void main() {
  testWidgets('rail selects the current branch and switches branches', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final invocations = StreamController<CliInvocation>.broadcast();
    addTearDown(invocations.close);
    final cli = _MockCli();
    when(() => cli.invocations).thenAnswer((_) => invocations.stream);

    final router = GoRouter(
      initialLocation: '/s3',
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (_, _, shell) => AppShell(navigationShell: shell),
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(path: '/s3', builder: (_, _) => const Text('s3 page')),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/settings',
                  builder: (_, _) => const Text('settings page'),
                ),
              ],
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => CommandHistoryCubit(cli)),
          BlocProvider(
            create: (_) => SessionBloc(store: _MockStore(), cli: cli),
          ),
        ],
        child: MaterialApp.router(
          theme: AppTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final rails = find.byType(NavigationRail);
    expect(rails, findsNWidgets(2));
    NavigationRail rail(int i) => tester.widget(rails.at(i));
    expect(rail(0).selectedIndex, 0);
    expect(rail(1).selectedIndex, isNull);

    // Settings sits at the bottom of the window, below the feature group.
    final settings = find.text(LocaleKeys.nav_settings);
    expect(tester.getTopLeft(settings).dy, greaterThan(600));

    await tester.tap(settings);
    await tester.pumpAndSettle();
    expect(find.text('settings page'), findsOneWidget);
    expect(rail(0).selectedIndex, isNull);
    expect(rail(1).selectedIndex, 0);
  });
}
