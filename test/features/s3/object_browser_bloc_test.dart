import 'dart:async';

import 'package:aws_desktop/core/aws_cli/cli_exception.dart';
import 'package:aws_desktop/features/s3/data/s3_repository.dart';
import 'package:aws_desktop/features/s3/domain/s3_entry.dart';
import 'package:aws_desktop/features/s3/domain/s3_failure.dart';
import 'package:aws_desktop/features/s3/domain/s3_location.dart';
import 'package:aws_desktop/features/s3/presentation/browser/object_browser_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockRepository extends Mock implements S3Repository {}

void main() {
  late _MockRepository repository;
  late ObjectBrowserBloc bloc;
  const root = S3Location('assets');

  final first = S3Listing(
    entries: [
      S3File(key: 'b.txt', size: 30, lastModified: DateTime.utc(2026, 1, 2)),
      const S3Folder(key: 'zeta/'),
      S3File(key: 'a.txt', size: 10, lastModified: DateTime.utc(2026, 1, 3)),
    ],
    nextToken: 't1',
  );
  final second = S3Listing(
    entries: [S3File(key: 'c.txt', size: 20, lastModified: DateTime.utc(2026))],
  );

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  setUp(() {
    repository = _MockRepository();
    bloc = ObjectBrowserBloc(repository);
    when(() => repository.list(root)).thenAnswer((_) async => first);
    when(() => repository.list(root, token: 't1'))
        .thenAnswer((_) async => second);
  });

  tearDown(() => bloc.close());

  test('folders come first, then files by name; size sort flips', () async {
    bloc.add(const BrowserOpened(root));
    await settle();
    expect(bloc.state.order, ['zeta/', 'a.txt', 'b.txt']);

    bloc.add(const BrowserSortChanged(S3SortField.size));
    await settle();
    expect(bloc.state.order, ['zeta/', 'a.txt', 'b.txt']);
    bloc.add(const BrowserSortChanged(S3SortField.size));
    await settle();
    expect(bloc.state.order, ['zeta/', 'b.txt', 'a.txt']);
  });

  test('more pages append and the token runs out', () async {
    bloc.add(const BrowserOpened(root));
    await settle();
    bloc.add(const BrowserMoreRequested());
    await settle();
    expect(bloc.state.entries, hasLength(4));
    expect(bloc.state.nextToken, isNull);
  });

  test('Shift ranges follow the visible order and survive a refresh', () async {
    bloc.add(const BrowserOpened(root));
    await settle();
    bloc
      ..add(const BrowserRowClicked('zeta/'))
      ..add(const BrowserRowClicked('b.txt', range: true));
    await settle();
    expect(bloc.state.selection.keys, {'zeta/', 'a.txt', 'b.txt'});

    bloc.add(const BrowserRefreshed());
    await settle();
    expect(bloc.state.selection.keys, {'zeta/', 'a.txt', 'b.txt'});
  });

  test('the search hides rows and drops them from the selection', () async {
    bloc.add(const BrowserOpened(root));
    await settle();
    bloc
      ..add(const BrowserAllChecked(true))
      ..add(const BrowserFilterChanged('A.T'));
    await settle();
    expect(bloc.state.order, ['a.txt']);
    expect(bloc.state.selection.keys, {'a.txt'});
  });

  test('another folder starts clean; a late answer for the old one is '
      'dropped', () async {
    final slow = Completer<S3Listing>();
    const other = S3Location('assets', 'zeta/');
    when(() => repository.list(root)).thenAnswer((_) => slow.future);
    when(() => repository.list(other)).thenAnswer(
      (_) async => const S3Listing(entries: [S3File(key: 'zeta/x', size: 1)]),
    );

    bloc
      ..add(const BrowserOpened(root))
      ..add(const BrowserOpened(other));
    await settle();
    slow.complete(first);
    await settle();

    expect(bloc.state.location, other);
    expect(bloc.state.order, ['zeta/x']);
  });

  test('a denied listing shows why', () async {
    when(() => repository.list(root))
        .thenThrow(const CliAccessDeniedException());
    bloc.add(const BrowserOpened(root));
    await settle();
    expect(bloc.state.failure, S3Failure.accessDenied);
    expect(bloc.state.loading, isFalse);
  });
}
