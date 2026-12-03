import 'package:equatable/equatable.dart';

import 's3_location.dart';

enum TransferDirection { upload, download }

enum TransferStatus {
  queued,
  running,
  succeeded,
  failed,
  cancelled;

  bool get finished => index >= succeeded.index;
}

/// One `aws s3 cp` to run.
final class TransferRequest extends Equatable {
  const TransferRequest({
    required this.direction,
    required this.label,
    required this.source,
    required this.destination,
    required this.location,
    this.recursive = false,
    this.excludes = const [],
    this.fileCount = 1,
    this.bytes,
  });

  final TransferDirection direction;

  /// Name shown in the panel, e.g. `banner.png` or `originals/`.
  final String label;

  /// A local path or an `s3://` URI, matching [direction].
  final String source;
  final String destination;

  /// The S3 folder this transfer reads from or writes into.
  final S3Location location;
  final bool recursive;

  /// `--exclude` patterns relative to [source], for skipped files.
  final List<String> excludes;
  final int fileCount;

  /// Known size, when the app measured it before starting.
  final int? bytes;

  @override
  List<Object?> get props => [
    direction,
    label,
    source,
    destination,
    location,
    recursive,
    excludes,
    fileCount,
    bytes,
  ];
}

/// A progress line of `aws s3 cp`.
final class TransferProgress extends Equatable {
  const TransferProgress({
    required this.bytesDone,
    required this.bytesTotal,
    this.totalIsEstimate = false,
    this.bytesPerSecond,
    this.filesRemaining,
  });

  final int bytesDone;
  final int bytesTotal;

  /// The CLI is still counting the files of a folder.
  final bool totalIsEstimate;
  final int? bytesPerSecond;
  final int? filesRemaining;

  double get fraction =>
      bytesTotal <= 0 ? 0 : (bytesDone / bytesTotal).clamp(0, 1).toDouble();

  @override
  List<Object?> get props => [
    bytesDone,
    bytesTotal,
    totalIsEstimate,
    bytesPerSecond,
    filesRemaining,
  ];
}

final class TransferTask extends Equatable {
  const TransferTask({
    required this.id,
    required this.request,
    this.status = TransferStatus.queued,
    this.progress,
    this.error,
  });

  final int id;
  final TransferRequest request;
  final TransferStatus status;
  final TransferProgress? progress;

  /// AWS error code or a short reason when [status] is failed.
  final String? error;

  TransferTask copyWith({
    TransferStatus? status,
    TransferProgress? progress,
    String? Function()? error,
  }) => TransferTask(
    id: id,
    request: request,
    status: status ?? this.status,
    progress: progress ?? this.progress,
    error: error != null ? error() : this.error,
  );

  @override
  List<Object?> get props => [id, request, status, progress, error];
}
