import 'dart:async';

import 'package:aws_desktop/app/app.dart';
import 'package:aws_desktop/core/aws_cli/aws_cli.dart';
import 'package:aws_desktop/core/aws_cli/aws_cli_locator.dart';
import 'package:aws_desktop/core/aws_cli/cli_result.dart';
import 'package:aws_desktop/core/aws_cli/cli_status_cubit.dart';
import 'package:aws_desktop/core/session/session_bloc.dart';
import 'package:aws_desktop/core/session/session_store.dart';
import 'package:aws_desktop/core/settings/app_settings.dart';
import 'package:aws_desktop/core/settings/settings_cubit.dart';
import 'package:aws_desktop/core/settings/settings_repository.dart';
import 'package:aws_desktop/core/theme/app_theme.dart';
import 'package:aws_desktop/features/auth/data/auth_repository.dart';
import 'package:aws_desktop/features/auth/data/profile_repository.dart';
import 'package:aws_desktop/features/auth/domain/aws_profile.dart';
import 'package:aws_desktop/features/auth/presentation/login_page.dart';
import 'package:aws_desktop/features/auth/presentation/mfa_code_field.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/localized.dart';

class _MockCli extends Mock implements AwsCli {}

class _MockProfiles extends Mock implements ProfileRepository {}

class _MockAuth extends Mock implements AuthRepository {}

class _MockStore extends Mock implements SessionStore {}

class _MockSettings extends Mock implements SettingsRepository {}

class _MockLocator extends Mock implements AwsCliLocator {}

void main() {
  for (final (locale, loginLabel) in [
    (const Locale('ko'), '로그인'),
    (const Locale('en'), 'Log in'),
  ]) {
    testWidgets('lists profiles and enables login after six digits ($locale)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1024, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final invocations = StreamController<CliInvocation>.broadcast();
      addTearDown(invocations.close);
      final cli = _MockCli();
      when(() => cli.invocations).thenAnswer((_) => invocations.stream);
      final profiles = _MockProfiles();
      when(profiles.load).thenAnswer(
        (_) async => const [
          IamMfaProfile(
            name: 'dev-admin',
            region: 'ap-northeast-2',
            mfaSerial: 'arn:aws:iam::123456789012:mfa/min',
          ),
          SsoProfile(
            name: 'org-sso',
            startUrl: 'https://my-org.awsapps.com/start',
          ),
        ],
      );
      final store = _MockStore();
      when(store.lastProfile).thenAnswer((_) async => null);

      await pumpLocalized(
        tester,
        locale: locale,
        MultiRepositoryProvider(
          providers: [
            RepositoryProvider<ProfileRepository>.value(value: profiles),
            RepositoryProvider<AuthRepository>.value(value: _MockAuth()),
            RepositoryProvider<SessionStore>.value(value: store),
          ],
          child: MultiBlocProvider(
            providers: [
              BlocProvider(
                create: (_) =>
                    SettingsCubit(_MockSettings(), AppSettings.defaults),
              ),
              BlocProvider(
                create: (_) => CliStatusCubit(
                  locator: _MockLocator(),
                  cli: cli,
                  configuredPath: () => null,
                ),
              ),
              BlocProvider(
                create: (_) => SessionBloc(store: store, cli: cli),
              ),
            ],
            child: Builder(
              builder: (context) => MaterialApp(
                theme: AppTheme.light(),
                locale: context.locale,
                supportedLocales: context.supportedLocales,
                localizationsDelegates: appLocalizationDelegates(context),
                home: const LoginPage(),
              ),
            ),
          ),
        ),
      );

      expect(find.text(loginLabel), findsOneWidget);
      expect(find.text('dev-admin'), findsWidgets);
      expect(find.text('org-sso'), findsOneWidget);
      final field = find.descendant(
        of: find.byType(MfaCodeField),
        matching: find.byType(TextField),
      );
      expect(field, findsOneWidget);

      FilledButton loginButton() => tester.widget(find.byType(FilledButton));
      expect(loginButton().onPressed, isNull);
      await tester.enterText(field, '12 34');
      await tester.pump();
      expect(find.text('3'), findsOneWidget, reason: 'digits shown in boxes');
      expect(loginButton().onPressed, isNull);

      await tester.tap(find.text('org-sso'));
      await tester.pumpAndSettle();
      expect(find.byType(MfaCodeField), findsNothing);
      expect(loginButton().onPressed, isNotNull);
    });
  }
}
