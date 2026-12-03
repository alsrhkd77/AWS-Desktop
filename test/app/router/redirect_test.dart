import 'package:aws_desktop/app/router/app_router.dart';
import 'package:aws_desktop/core/aws_cli/aws_cli_locator.dart';
import 'package:aws_desktop/core/aws_cli/cli_status_cubit.dart';
import 'package:aws_desktop/core/routing/app_routes.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const ready = CliStatus(
    probe: CliReady(path: 'aws', version: '2.22.1'),
  );
  const missing = CliStatus(probe: CliMissing(['PATH']));

  String? go(CliStatus status, String location, {bool signedIn = false}) =>
      redirectFor(status, location: location, signedIn: signedIn);

  test('waits on the startup screen until the first check ends', () {
    expect(go(const CliStatus(), AppRoutes.startup), isNull);
    expect(go(const CliStatus(), AppRoutes.s3), AppRoutes.startup);
  });

  test('missing CLI goes to setup but keeps settings and logs reachable', () {
    expect(go(missing, AppRoutes.startup), AppRoutes.setup);
    expect(go(missing, AppRoutes.s3), AppRoutes.setup);
    expect(go(missing, AppRoutes.login), AppRoutes.setup);
    expect(go(missing, AppRoutes.setup), isNull);
    expect(go(missing, AppRoutes.settings), isNull);
    expect(go(missing, AppRoutes.logs), isNull);
  });

  test('ready CLI without a session goes to login, settings stay open', () {
    expect(go(ready, AppRoutes.startup), AppRoutes.login);
    expect(go(ready, AppRoutes.setup), AppRoutes.login);
    expect(go(ready, AppRoutes.s3), AppRoutes.login);
    expect(go(ready, AppRoutes.login), isNull);
    expect(go(ready, AppRoutes.settings), isNull);
  });

  test('a session leaves the gate screens for S3', () {
    for (final gate in [AppRoutes.startup, AppRoutes.setup, AppRoutes.login]) {
      expect(go(ready, gate, signedIn: true), AppRoutes.s3);
    }
    expect(go(ready, AppRoutes.s3, signedIn: true), isNull);
    expect(go(ready, AppRoutes.logs, signedIn: true), isNull);
  });

  test('a re-check in progress never moves the user', () {
    const rechecking = CliStatus(probe: CliMissing(['PATH']), checking: true);
    expect(go(rechecking, AppRoutes.settings), isNull);
    expect(go(rechecking, AppRoutes.s3), isNull);
  });
}
