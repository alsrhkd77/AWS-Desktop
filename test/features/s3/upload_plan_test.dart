import 'dart:io';

import 'package:aws_desktop/core/aws_cli/cli_exception.dart';
import 'package:aws_desktop/features/s3/data/s3_repository.dart';
import 'package:aws_desktop/features/s3/data/upload_planner.dart';
import 'package:aws_desktop/features/s3/domain/s3_location.dart';
import 'package:aws_desktop/features/s3/domain/upload_plan.dart';
import 'package:aws_desktop/features/s3/presentation/actions/s3_actions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:path/path.dart' as p;

class _MockRepository extends Mock implements S3Repository {}

void main() {
  const target = S3Location('assets', 'images/');

  test('wildcards in names are escaped for --exclude', () {
    expect(escapeGlob('a/b.txt'), 'a/b.txt');
    expect(escapeGlob('사진 [1]*?.png'), '사진 [[]1][*][?].png');
  });

  group('requests', () {
    const plan = UploadPlan(
      location: target,
      items: [
        UploadFile(
          path: r'C:\up\new.png',
          name: 'new.png',
          bytes: 10,
          exists: false,
        ),
        UploadFile(
          path: r'C:\up\old.png',
          name: 'old.png',
          bytes: 20,
          exists: true,
        ),
        UploadFolder(
          path: r'C:\up\originals',
          name: 'originals',
          files: {'a.png': 1, 'sub/b [2].png': 2, 'c.png': 4},
          conflicts: {'sub/b [2].png'},
        ),
      ],
    );

    test('totals count every file and the conflicts', () {
      expect(plan.fileCount, 5);
      expect(plan.bytes, 37);
      expect(plan.conflictCount, 2);
      expect(plan.uploadCount(ConflictPolicy.skip), 3);
      expect(plan.uploadCount(ConflictPolicy.overwrite), 5);
    });

    test('skip leaves out existing files and excludes them in folders', () {
      final requests = plan.requests(ConflictPolicy.skip);
      expect(requests, hasLength(2));
      expect(requests[0].destination, 's3://assets/images/new.png');
      final folder = requests[1];
      expect(folder.recursive, isTrue);
      expect(folder.destination, 's3://assets/images/originals/');
      expect(folder.excludes, ['sub/b [[]2].png']);
      expect(folder.fileCount, 2);
      expect(folder.bytes, 5);
    });

    test('overwrite uploads everything', () {
      final requests = plan.requests(ConflictPolicy.overwrite);
      expect(requests, hasLength(3));
      expect(requests[2].excludes, isEmpty);
    });

    test('a folder whose files all exist is skipped entirely', () {
      const all = UploadPlan(
        location: target,
        items: [
          UploadFolder(
            path: '/up/d',
            name: 'd',
            files: {'x': 1},
            conflicts: {'x'},
          ),
        ],
      );
      expect(all.requests(ConflictPolicy.skip), isEmpty);
    });

    test('too many excludes become one copy per remaining file', () {
      final files = {for (var i = 0; i < 2000; i++) 'dir/file-$i.bin': 1};
      final conflicts = {for (var i = 0; i < 1999; i++) 'dir/file-$i.bin'};
      final big = UploadPlan(
        location: target,
        items: [
          UploadFolder(
            path: '/up/big',
            name: 'big',
            files: files,
            conflicts: conflicts,
          ),
        ],
      );
      final requests = big.requests(ConflictPolicy.skip);
      expect(requests, hasLength(1));
      expect(requests.single.recursive, isFalse);
      expect(
        requests.single.destination,
        's3://assets/images/big/dir/file-1999.bin',
      );
    });
  });

  group('planner', () {
    late Directory temp;
    late _MockRepository repository;

    setUp(() {
      temp = Directory.systemTemp.createTempSync('upload_plan_');
      repository = _MockRepository();
    });

    tearDown(() => temp.deleteSync(recursive: true));

    test('measures files and folders and finds conflicts', () async {
      File(p.join(temp.path, 'banner.png')).writeAsBytesSync(List.filled(7, 0));
      final folder = Directory(p.join(temp.path, '원본'))..createSync();
      File(p.join(folder.path, 'a.png')).writeAsBytesSync(List.filled(3, 0));
      Directory(p.join(folder.path, 'sub')).createSync();
      File(p.join(folder.path, 'sub', 'b.png')).writeAsBytesSync([1]);
      when(() => repository.listNames(target))
          .thenAnswer((_) async => {'banner.png', '원본/'});
      when(() => repository.listKeysUnder(target.child('원본')))
          .thenAnswer((_) async => {'sub/b.png', 'other.png'});

      final plan = await UploadPlanner(repository)
          .plan(target, [p.join(temp.path, 'banner.png'), folder.path]);

      final file = plan.items[0] as UploadFile;
      expect(file.bytes, 7);
      expect(file.exists, isTrue);
      final dir = plan.items[1] as UploadFolder;
      expect(dir.name, '원본');
      expect(dir.files, {'a.png': 3, 'sub/b.png': 1});
      expect(dir.conflicts, {'sub/b.png'});
    });

    test('listing failures reach the dialog', () async {
      when(() => repository.listNames(target))
          .thenThrow(const CliAccessDeniedException());
      expect(
        UploadPlanner(repository).plan(target, [temp.path]),
        throwsA(isA<CliAccessDeniedException>()),
      );
    });
  });

  group('download names', () {
    late Directory temp;

    setUp(() => temp = Directory.systemTemp.createTempSync('download_'));
    tearDown(() => temp.deleteSync(recursive: true));

    test('existing files and earlier picks get a number', () {
      File(p.join(temp.path, 'report.pdf')).writeAsStringSync('x');
      final taken = <String>{};
      expect(
        uniqueLocalPath(temp.path, 'report.pdf', taken),
        p.join(temp.path, 'report (1).pdf'),
      );
      expect(
        uniqueLocalPath(temp.path, 'report.pdf', taken),
        p.join(temp.path, 'report (2).pdf'),
      );
      expect(
        uniqueLocalPath(temp.path, 'photos.v2', taken, folder: true),
        p.join(temp.path, 'photos.v2'),
      );
    });
  });
}
