import 'dart:io';

import 'package:path/path.dart' as p;

import '../domain/s3_location.dart';
import '../domain/upload_plan.dart';
import 's3_repository.dart';

/// Measures local files and folders and finds what already exists at the
/// destination.
class UploadPlanner {
  UploadPlanner(this._repository);

  final S3Repository _repository;

  Future<UploadPlan> plan(S3Location location, List<String> paths) async {
    final existing = await _repository.listNames(location);
    final items = <UploadItem>[];
    for (final path in paths) {
      final type = await FileSystemEntity.type(path, followLinks: true);
      final name = p.basename(p.normalize(path));
      if (type == FileSystemEntityType.file) {
        items.add(
          UploadFile(
            path: path,
            name: name,
            bytes: await File(path).length(),
            exists: existing.contains(name),
          ),
        );
      } else if (type == FileSystemEntityType.directory) {
        final files = await _walk(Directory(path));
        final conflicts = existing.contains('$name/')
            ? (await _repository.listKeysUnder(location.child(name)))
                  .intersection(files.keys.toSet())
            : <String>{};
        items.add(
          UploadFolder(
            path: path,
            name: name,
            files: files,
            conflicts: conflicts,
          ),
        );
      }
    }
    return UploadPlan(location: location, items: items);
  }

  /// Files under [dir] by `/`-separated path relative to it, with sizes.
  static Future<Map<String, int>> _walk(Directory dir) async {
    final files = <String, int>{};
    await for (final entity in dir.list(recursive: true, followLinks: false)) {
      if (entity is! File) continue;
      final relative = p.split(p.relative(entity.path, from: dir.path));
      files[relative.join('/')] = await entity.length();
    }
    return files;
  }
}
