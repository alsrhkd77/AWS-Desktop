import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../../../core/l10n/locale_keys.g.dart';
import '../../../../core/logging/log_entry.dart';
import '../../../../core/settings/settings_cubit.dart';
import '../../data/s3_repository.dart';
import '../../data/upload_planner.dart';
import '../../domain/s3_entry.dart';
import '../../domain/s3_location.dart';
import '../../domain/transfer.dart';
import '../transfer/transfer_queue_bloc.dart';
import '../upload/upload_confirm_dialog.dart';
import 'delete_dialog.dart';
import 'new_folder_dialog.dart';

/// Toolbar and drop actions of the S3 screen. Each one asks what it needs,
/// then queues transfers or calls S3; the page refreshes afterwards.
abstract final class S3Actions {
  static Future<bool> pickFiles(BuildContext context, S3Location target) async {
    final files = await openFiles();
    if (files.isEmpty || !context.mounted) return false;
    return upload(context, target, [for (final f in files) f.path]);
  }

  static Future<bool> pickFolder(
    BuildContext context,
    S3Location target,
  ) async {
    final dir = await getDirectoryPath();
    if (dir == null || !context.mounted) return false;
    return upload(context, target, [dir]);
  }

  /// Confirms and queues uploading [paths] into [target]. True when queued.
  static Future<bool> upload(
    BuildContext context,
    S3Location target,
    List<String> paths,
  ) async {
    final planner = UploadPlanner(context.read<S3Repository>());
    final plan = planner.plan(target, paths);
    // The dialog shows the failure; this keeps it from going unhandled.
    plan.ignore();
    final requests = await showUploadConfirmDialog(
      context,
      location: target,
      plan: plan,
    );
    if (requests == null || requests.isEmpty || !context.mounted) return false;
    context.read<TransferQueueBloc>().add(TransfersEnqueued(requests));
    return true;
  }

  /// Queues downloads of [entries] into the download folder from settings,
  /// or one the user picks. True when queued.
  static Future<bool> download(
    BuildContext context,
    S3Location from,
    List<S3Entry> entries,
  ) async {
    final dir =
        context.read<SettingsCubit>().state.downloadDir ??
        await getDirectoryPath();
    if (dir == null || !context.mounted) return false;
    final taken = <String>{};
    final requests = [
      for (final e in entries)
        switch (e) {
          S3Folder() => TransferRequest(
            direction: TransferDirection.download,
            label: '${e.name}/',
            source: 's3://${from.bucket}/${e.key}',
            destination: uniqueLocalPath(dir, e.name, taken, folder: true),
            location: from,
            recursive: true,
            fileCount: 0,
          ),
          S3File(:final size) => TransferRequest(
            direction: TransferDirection.download,
            label: e.name,
            source: 's3://${from.bucket}/${e.key}',
            destination: uniqueLocalPath(dir, e.name, taken),
            location: from,
            bytes: size,
          ),
        },
    ];
    context.read<TransferQueueBloc>().add(TransfersEnqueued(requests));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          LocaleKeys.s3_downloadTo.plural(
            entries.length,
            name: 'n',
            namedArgs: {'dir': dir},
          ),
        ),
      ),
    );
    return true;
  }

  /// Confirms and deletes [entries]. True when something was deleted.
  static Future<bool> delete(
    BuildContext context,
    S3Location from,
    List<S3Entry> entries,
  ) async {
    final confirmed = await showDeleteDialog(context, entries);
    if (!confirmed || !context.mounted) return false;
    final repository = context.read<S3Repository>();
    final messenger = ScaffoldMessenger.of(context);
    final files = [for (final e in entries.whereType<S3File>()) e.key];
    final folders = entries.whereType<S3Folder>().toList();
    try {
      if (files.isNotEmpty) await repository.deleteFiles(from.bucket, files);
      for (final f in folders) {
        await repository.deleteFolder(S3Location(from.bucket, f.key));
      }
      AppLog.s3.infoEvent('deleted', {
        'files': files.length,
        'folders': folders.length,
      });
      messenger.showSnackBar(
        SnackBar(content: Text(LocaleKeys.s3_deleted.plural(entries.length))),
      );
    } on Object catch (e) {
      AppLog.s3.warningEvent('delete failed', error: e);
      messenger.showSnackBar(
        SnackBar(content: Text(LocaleKeys.s3_operationFailed.tr())),
      );
    }
    return true;
  }

  /// Asks for a name and creates the folder. True when created.
  static Future<bool> newFolder(
    BuildContext context,
    S3Location parent,
    Set<String> existing,
  ) async {
    final name = await showNewFolderDialog(context, existing);
    if (name == null || !context.mounted) return false;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<S3Repository>().createFolder(parent, name);
      return true;
    } on Object catch (e) {
      AppLog.s3.warningEvent('create folder failed', error: e);
      messenger.showSnackBar(
        SnackBar(content: Text(LocaleKeys.s3_operationFailed.tr())),
      );
      return false;
    }
  }
}

/// A path in [dir] for [name] that is neither on disk nor in [taken], such
/// as `report (1).pdf`. Adds the result to [taken].
String uniqueLocalPath(
  String dir,
  String name,
  Set<String> taken, {
  bool folder = false,
}) {
  final ext = folder ? '' : p.extension(name);
  final base = name.substring(0, name.length - ext.length);
  var candidate = p.join(dir, name);
  for (var i = 1; _used(candidate, taken); i++) {
    candidate = p.join(dir, '$base ($i)$ext');
  }
  taken.add(candidate.toLowerCase());
  return candidate;
}

bool _used(String path, Set<String> taken) =>
    taken.contains(path.toLowerCase()) ||
    FileSystemEntity.typeSync(path, followLinks: false) !=
        FileSystemEntityType.notFound;
