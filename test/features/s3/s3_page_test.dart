import 'dart:async';

import 'package:aws_desktop/app/app.dart';
import 'package:aws_desktop/core/aws_cli/aws_cli.dart';
import 'package:aws_desktop/core/aws_cli/cli_result.dart';
import 'package:aws_desktop/core/aws_cli/credential_context.dart';
import 'package:aws_desktop/core/session/session.dart';
import 'package:aws_desktop/core/session/session_bloc.dart';
import 'package:aws_desktop/core/session/session_store.dart';
import 'package:aws_desktop/core/theme/app_theme.dart';
import 'package:aws_desktop/features/s3/data/s3_repository.dart';
import 'package:aws_desktop/features/s3/data/transfer_runner.dart';
import 'package:aws_desktop/features/s3/domain/s3_entry.dart';
import 'package:aws_desktop/features/s3/domain/s3_location.dart';
import 'package:aws_desktop/features/s3/domain/transfer.dart';
import 'package:aws_desktop/features/s3/presentation/s3_page.dart';
import 'package:aws_desktop/features/s3/presentation/transfer/transfer_queue_bloc.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/localized.dart';

class _MockCli extends Mock implements AwsCli {}

class _MockStore extends Mock implements SessionStore {}

class _MockRepository extends Mock implements S3Repository {}

class _MockRunner extends Mock implements TransferRunner {}

void main() {
  const images = S3Location('assets', 'images/');
  final session = Session(
    profile: 'dev-admin',
    kind: ProfileKind.iamMfa,
    credentials: const ProfileCredentials('dev-admin-mfa'),
    expiresAt: DateTime.utc(2999),
    duration: const Duration(hours: 1),
  );
  final upload = TransferRequest(
    direction: TransferDirection.upload,
    label: '아주-긴-파일-이름-banner-final-final-v2.png',
    source: r'C:\work\banner.png',
    destination: 's3://assets/images/banner.png',
    location: images,
    bytes: 184 * 1024 * 1024,
  );

  setUpAll(() => registerFallbackValue(upload));

  for (final locale in const [Locale('ko'), Locale('en')]) {
    testWidgets('browse, select, open a folder and see transfers ($locale)', (
      tester,
    ) async {
      // The S3 area of a 1024×640 window: the rail takes 72px.
      tester.view.physicalSize = const Size(952, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('desktop_drop'),
        (_) async => null,
      );

      final invocations = StreamController<CliInvocation>.broadcast();
      addTearDown(invocations.close);
      final cli = _MockCli();
      when(() => cli.invocations).thenAnswer((_) => invocations.stream);
      final sessionBloc = SessionBloc(
        store: _MockStore(),
        cli: cli,
        initial: session,
      );
      addTearDown(sessionBloc.close);

      final repository = _MockRepository();
      when(repository.listBuckets).thenAnswer(
        (_) async => ['assets', 'very-long-bucket-name-for-logs-2026'],
      );
      when(() => repository.list(images)).thenAnswer(
        (_) async => S3Listing(
          entries: [
            const S3Folder(key: 'images/사진/'),
            S3File(
              key: 'images/banner.png',
              size: 2048,
              lastModified: DateTime.utc(2026, 11, 2),
              storageClass: 'STANDARD',
            ),
            const S3File(key: 'images/logo.svg', size: 512),
          ],
        ),
      );
      when(() => repository.list(const S3Location('assets', 'images/사진/')))
          .thenAnswer((_) async => const S3Listing(entries: []));

      final progress = StreamController<TransferProgress>.broadcast();
      addTearDown(progress.close);
      final runner = _MockRunner();
      when(() => runner.start(any())).thenAnswer(
        (_) => TransferRun(
          progress: progress.stream,
          done: Completer<void>().future,
          cancel: () {},
        ),
      );
      final transfers = TransferQueueBloc(runner);
      addTearDown(transfers.close);

      final router = GoRouter(
        initialLocation: '/s3?bucket=assets&prefix=images/',
        routes: [
          GoRoute(
            path: '/s3',
            builder: (_, state) =>
                Scaffold(body: S3Page(location: s3LocationFrom(state.uri))),
          ),
        ],
      );
      addTearDown(router.dispose);

      await pumpLocalized(
        tester,
        locale: locale,
        RepositoryProvider<S3Repository>.value(
          value: repository,
          child: MultiBlocProvider(
            providers: [
              BlocProvider.value(value: sessionBloc),
              BlocProvider.value(value: transfers),
            ],
            child: Builder(
              builder: (context) => MaterialApp.router(
                theme: AppTheme.light(),
                locale: context.locale,
                supportedLocales: context.supportedLocales,
                localizationsDelegates: appLocalizationDelegates(context),
                routerConfig: router,
              ),
            ),
          ),
        ),
      );

      expect(find.text('very-long-bucket-name-for-logs-2026'), findsOneWidget);
      expect(find.text('사진/'), findsOneWidget);
      expect(find.text('banner.png'), findsOneWidget);
      expect(find.text('2.0 KB'), findsOneWidget);

      // Click, then Shift+click selects the range in display order.
      await tester.tap(find.text('banner.png'));
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.tap(find.text('logo.svg'));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
      expect(
        find.text(
          tr('s3.selected', namedArgs: {'total': '3', 'selected': '2'}),
        ),
        findsOneWidget,
      );

      // A running upload in the open panel.
      transfers.add(TransfersEnqueued([upload]));
      await tester.pump();
      progress.add(
        const TransferProgress(
          bytesDone: 114 * 1024 * 1024,
          bytesTotal: 184 * 1024 * 1024,
          bytesPerSecond: 8 * 1024 * 1024,
        ),
      );
      await tester.pump();
      await tester.tap(find.textContaining(tr('transfer.title')).first);
      await tester.pump();
      expect(find.text('114 MB / 184 MB · 8.0 MB/s'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Keyboard: Esc clears, arrows move, Shift extends, Space toggles.
      String count(int n) =>
          tr('s3.selected', namedArgs: {'total': '3', 'selected': '$n'});
      Future<void> key(LogicalKeyboardKey k, {bool shift = false}) async {
        if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(k);
        if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pump();
      }

      await tester.tap(find.text('banner.png'));
      await tester.pump();
      await key(LogicalKeyboardKey.escape);
      expect(find.text(tr('s3.clearSelection')), findsNothing);
      await key(LogicalKeyboardKey.arrowDown);
      await key(LogicalKeyboardKey.arrowDown);
      await key(LogicalKeyboardKey.arrowDown, shift: true);
      expect(find.text(count(2)), findsOneWidget);
      await key(LogicalKeyboardKey.space);
      expect(find.text(count(1)), findsOneWidget);
      await key(LogicalKeyboardKey.escape);

      // Double-click opens the folder. The running transfer spins, so the
      // frames are pumped for a fixed time instead of until settled.
      await tester.tap(find.text('사진/'));
      await tester.tap(find.text('사진/'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        router.routeInformationProvider.value.uri.queryParameters['prefix'],
        'images/사진/',
      );
      expect(find.text(tr('s3.empty')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
