import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/logging/log_entry.dart';
import '../../data/s3_repository.dart';
import '../../domain/s3_failure.dart';

final class BucketListState extends Equatable {
  const BucketListState({
    this.loading = false,
    this.buckets = const [],
    this.failure,
  });

  final bool loading;
  final List<String> buckets;

  /// Set when list-buckets failed; buckets can still be opened by name.
  final S3Failure? failure;

  @override
  List<Object?> get props => [loading, buckets, failure];
}

/// The bucket sidebar.
class BucketListCubit extends Cubit<BucketListState> {
  BucketListCubit(this._repository) : super(const BucketListState());

  final S3Repository _repository;
  int _generation = 0;

  Future<void> load() async {
    final generation = ++_generation;
    emit(BucketListState(loading: true, buckets: state.buckets));
    try {
      final buckets = await _repository.listBuckets();
      if (generation != _generation || isClosed) return;
      emit(BucketListState(buckets: buckets));
    } on Object catch (e) {
      if (generation != _generation || isClosed) return;
      AppLog.s3.warningEvent('list buckets failed', error: e);
      emit(BucketListState(failure: S3Failure.from(e)));
    }
  }
}
