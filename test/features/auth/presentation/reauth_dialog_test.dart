import 'dart:async';

import 'package:aws_desktop/app/app.dart';
import 'package:aws_desktop/core/aws_cli/aws_cli.dart';
import 'package:aws_desktop/core/aws_cli/cli_result.dart';
import 'package:aws_desktop/core/aws_cli/credential_context.dart';
import 'package:aws_desktop/core/session/session.dart';
import 'package:aws_desktop/core/session/session_bloc.dart';
import 'package:aws_desktop/core/session/session_store.dart';
import 'package:aws_desktop/core/settings/app_settings.dart';
import 'package:aws_desktop/core/settings/settings_cubit.dart';
import 'package:aws_desktop/core/settings/settings_repository.dart';
import 'package:aws_desktop/core/theme/app_theme.dart';
import 'package:aws_desktop/features/auth/data/auth_repository.dart';
import 'package:aws_desktop/features/auth/data/profile_repository.dart';
import 'package:aws_desktop/features/auth/domain/aws_profile.dart';
import 'package:aws_desktop/features/auth/presentation/mfa_code_field.dart';
import 'package:aws_desktop/features/auth/presentation/reauth_dialog.dart';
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

void main() {
  const profile = IamMfaProfile(
    name: 'dev-admin',
    mfaSerial: 'arn:aws:iam::123456789012:mfa/min',
  );
  final expired = Session(
    profile: 'dev-admin',
    kind: ProfileKind.iamMfa,
    credentials: const ProfileCredentials('dev-admin-mfa'),
    expiresAt: DateTime.utc(2020),
    duration: const Duration(hours: 1),
  );
  final renewed = Session(
    profile: 'dev-admin',
    kind: ProfileKind.iamMfa,
    credentials: const ProfileCredentials('dev-admin-mfa'),
    expiresAt: DateTime.utc(2999),
    duration: const Duration(hours: 1),
  );

  setUpAll(() => registerFallbackValue(profile));

  for (final locale in const [Locale('ko'), Locale('en')]) {
    testWidgets('an expired session is renewed with an MFA code ($locale)', (
      tester,
    ) async {
      final invocations = StreamController<CliInvocation>.broadcast();
      addTearDown(invocations.close);
      final cli = _MockCli();
      when(() => cli.invocations).thenAnswer((_) => invocations.stream);
      final profiles = _MockProfiles();
      when(profiles.load).thenAnswer((_) async => const [profile]);
      final store = _MockStore();
      when(store.lastProfile).thenAnswer((_) async => null);
      when(() => store.save(renewed)).thenAnswer((_) async {});
      final auth = _MockAuth();
      when(
        () => auth.loginWithMfa(
          any(),
          code: '908172',
          duration: const Duration(hours: 1),
          storage: CredentialStorage.memory,
        ),
      ).thenAnswer((_) async => renewed);
      final session = SessionBloc(store: store, cli: cli, initial: expired);
      addTearDown(session.close);

      await pumpLocalized(
        tester,
        locale: locale,
        MultiRepositoryProvider(
          providers: [
            RepositoryProvider<ProfileRepository>.value(value: profiles),
            RepositoryProvider<AuthRepository>.value(value: auth),
            RepositoryProvider<SessionStore>.value(value: store),
          ],
          child: MultiBlocProvider(
            providers: [
              BlocProvider(
                create: (_) =>
                    SettingsCubit(_MockSettings(), AppSettings.defaults),
              ),
              BlocProvider.value(value: session),
            ],
            child: Builder(
              builder: (context) => MaterialApp(
                theme: AppTheme.light(),
                locale: context.locale,
                supportedLocales: context.supportedLocales,
                localizationsDelegates: appLocalizationDelegates(context),
                home: Builder(
                  builder: (context) => Scaffold(
                    body: TextButton(
                      onPressed: () => showReauthDialog(context),
                      child: const Text('open'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsOneWidget);

      await tester.enterText(
        find.descendant(
          of: find.byType(MfaCodeField),
          matching: find.byType(TextField),
        ),
        '908172',
      );
      await tester.pumpAndSettle();

      expect(find.byType(Dialog), findsNothing);
      expect(find.text('open'), findsOneWidget, reason: 'page kept');
      expect(session.state.session, renewed);
      expect(session.state.status, SessionStatus.active);
    });
  }
}
