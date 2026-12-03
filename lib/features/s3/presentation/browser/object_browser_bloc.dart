import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/logging/log_entry.dart';
import '../../data/s3_repository.dart';
import '../../domain/s3_entry.dart';
import '../../domain/s3_failure.dart';
import '../../domain/s3_location.dart';
import '../selection/selection_model.dart';

enum S3SortField { name, size, modified }

final class S3Sort extends Equatable {
  const S3Sort(this.field, {this.ascending = true});

  final S3SortField field;
  final bool ascending;

  /// The same field flips the direction; another field starts ascending.
  S3Sort toggled(S3SortField f) =>
      f == field ? S3Sort(f, ascending: !ascending) : S3Sort(f);

  @override
  List<Object?> get props => [field, ascending];
}

final class ObjectBrowserState extends Equatable {
  ObjectBrowserState({
    this.location,
    this.loading = false,
    this.loadingMore = false,
    this.entries = const [],
    this.nextToken,
    this.failure,
    this.sort = const S3Sort(S3SortField.name),
    this.filter = '',
    this.selection = Selection.empty,
  });

  final S3Location? location;

  /// The first page is loading; [entries] are from the previous location.
  final bool loading;
  final bool loadingMore;

  /// Every page loaded so far, in S3 order.
  final List<S3Entry> entries;
  final String? nextToken;
  final S3Failure? failure;
  final S3Sort sort;
  final String filter;
  final Selection selection;

  /// [entries] filtered and sorted, folders first.
  late final List<S3Entry> visible = _visible();

  /// Keys of [visible], the order selection ranges follow.
  late final List<String> order = [for (final e in visible) e.key];

  late final List<S3Entry> selectedEntries = [
    for (final e in visible)
      if (selection.contains(e.key)) e,
  ];

  ObjectBrowserState copyWith({
    S3Location? location,
    bool? loading,
    bool? loadingMore,
    List<S3Entry>? entries,
    String? Function()? nextToken,
    S3Failure? Function()? failure,
    S3Sort? sort,
    String? filter,
    Selection? selection,
  }) => ObjectBrowserState(
    location: location ?? this.location,
    loading: loading ?? this.loading,
    loadingMore: loadingMore ?? this.loadingMore,
    entries: entries ?? this.entries,
    nextToken: nextToken != null ? nextToken() : this.nextToken,
    failure: failure != null ? failure() : this.failure,
    sort: sort ?? this.sort,
    filter: filter ?? this.filter,
    selection: selection ?? this.selection,
  );

  List<S3Entry> _visible() {
    final query = filter.trim().toLowerCase();
    final list = [
      for (final e in entries)
        if (query.isEmpty || e.name.toLowerCase().contains(query)) e,
    ];
    int byName(S3Entry a, S3Entry b) =>
        a.name.toLowerCase().compareTo(b.name.toLowerCase());
    int compare(S3Entry a, S3Entry b) => switch ((sort.field, a, b)) {
      (S3SortField.size, S3File(size: final x), S3File(size: final y)) =>
        x.compareTo(y),
      (
        S3SortField.modified,
        S3File(lastModified: final x?),
        S3File(lastModified: final y?),
      ) =>
        x.compareTo(y),
      _ => byName(a, b),
    };
    list.sort((a, b) {
      // Folders stay on top whichever way the files are sorted.
      if (a is S3Folder != b is S3Folder) return a is S3Folder ? -1 : 1;
      final c = compare(a, b);
      return sort.ascending ? c : -c;
    });
    return list;
  }

  @override
  List<Object?> get props => [
    location,
    loading,
    loadingMore,
    entries,
    nextToken,
    failure,
    sort,
    filter,
    selection,
  ];
}

sealed class ObjectBrowserEvent {
  const ObjectBrowserEvent();
}

/// Shows [location] from its first page.
final class BrowserOpened extends ObjectBrowserEvent {
  const BrowserOpened(this.location);

  final S3Location location;
}

/// Reloads the current location, keeping the selection where possible.
final class BrowserRefreshed extends ObjectBrowserEvent {
  const BrowserRefreshed();
}

final class BrowserMoreRequested extends ObjectBrowserEvent {
  const BrowserMoreRequested();
}

final class BrowserSortChanged extends ObjectBrowserEvent {
  const BrowserSortChanged(this.field);

  final S3SortField field;
}

final class BrowserFilterChanged extends ObjectBrowserEvent {
  const BrowserFilterChanged(this.filter);

  final String filter;
}

/// A click on a row, with the modifier keys held.
final class BrowserRowClicked extends ObjectBrowserEvent {
  const BrowserRowClicked(this.key, {this.toggle = false, this.range = false});

  final String key;

  /// Ctrl (⌘ on macOS) was held.
  final bool toggle;

  /// Shift was held.
  final bool range;
}

/// The row's checkbox: adds or removes it without touching the rest.
final class BrowserRowChecked extends ObjectBrowserEvent {
  const BrowserRowChecked(this.key);

  final String key;
}

/// The header checkbox: everything visible, or nothing.
final class BrowserAllChecked extends ObjectBrowserEvent {
  const BrowserAllChecked(this.selectAll);

  final bool selectAll;
}

final class BrowserFocusMoved extends ObjectBrowserEvent {
  const BrowserFocusMoved(this.delta, {this.extend = false});

  final int delta;
  final bool extend;
}

/// A page of the list call started for [generation] arrived.
final class _BrowserPageLoaded extends ObjectBrowserEvent {
  const _BrowserPageLoaded(this.generation, this.page, {required this.append});

  final int generation;
  final S3Listing page;
  final bool append;
}

final class _BrowserLoadFailed extends ObjectBrowserEvent {
  const _BrowserLoadFailed(this.generation, this.failure);

  final int generation;
  final S3Failure failure;
}

/// The object list of one folder: pages, sorting, filtering and selection.
///
/// Selection only covers loaded pages, so ranges never reach rows the user
/// hasn't seen.
class ObjectBrowserBloc extends Bloc<ObjectBrowserEvent, ObjectBrowserState> {
  ObjectBrowserBloc(this._repository) : super(ObjectBrowserState()) {
    on<BrowserOpened>((e, emit) {
      final same = e.location == state.location;
      emit(
        ObjectBrowserState(
          location: e.location,
          loading: true,
          sort: state.sort,
          // Another folder starts with an empty search and selection.
          filter: same ? state.filter : '',
          selection: same ? state.selection : Selection.empty,
          entries: same ? state.entries : const [],
        ),
      );
      _load(e.location, append: false);
    });
    on<BrowserRefreshed>((_, emit) {
      final location = state.location;
      if (location == null) return;
      emit(state.copyWith(loading: true, loadingMore: false));
      _load(location, append: false);
    });
    on<BrowserMoreRequested>((_, emit) {
      final location = state.location;
      final token = state.nextToken;
      if (location == null || token == null || state.loading) return;
      if (state.loadingMore) return;
      emit(state.copyWith(loadingMore: true));
      _load(location, append: true, token: token);
    });
    on<_BrowserPageLoaded>((e, emit) {
      if (e.generation != _generation) return;
      final entries = e.append
          ? [...state.entries, ...e.page.entries]
          : e.page.entries;
      final next = state.copyWith(
        loading: false,
        loadingMore: false,
        entries: entries,
        nextToken: () => e.page.nextToken,
        failure: () => null,
      );
      emit(
        next.copyWith(
          selection: SelectionModel.retain(next.selection, next.order),
        ),
      );
    });
    on<_BrowserLoadFailed>((e, emit) {
      if (e.generation != _generation) return;
      emit(
        state.copyWith(
          loading: false,
          loadingMore: false,
          failure: () => e.failure,
        ),
      );
    });
    on<BrowserSortChanged>(
      (e, emit) => emit(state.copyWith(sort: state.sort.toggled(e.field))),
    );
    on<BrowserFilterChanged>((e, emit) {
      final next = state.copyWith(filter: e.filter);
      // Hidden rows leave the selection so actions only touch what's shown.
      emit(
        next.copyWith(
          selection: SelectionModel.retain(next.selection, next.order),
        ),
      );
    });
    on<BrowserRowClicked>((e, emit) {
      final s = state.selection;
      final selection = switch ((e.toggle, e.range)) {
        (_, true) => SelectionModel.range(s, state.order, e.key, add: e.toggle),
        (true, false) => SelectionModel.toggle(s, e.key),
        _ => SelectionModel.click(e.key),
      };
      emit(state.copyWith(selection: selection));
    });
    on<BrowserRowChecked>(
      (e, emit) => emit(
        state.copyWith(
          selection: SelectionModel.toggle(state.selection, e.key),
        ),
      ),
    );
    on<BrowserAllChecked>(
      (e, emit) => emit(
        state.copyWith(
          selection: e.selectAll
              ? SelectionModel.all(state.order)
              : Selection.empty,
        ),
      ),
    );
    on<BrowserFocusMoved>(
      (e, emit) => emit(
        state.copyWith(
          selection: SelectionModel.move(
            state.selection,
            state.order,
            e.delta,
            extend: e.extend,
          ),
        ),
      ),
    );
  }

  final S3Repository _repository;

  /// Results of calls started before the latest load are dropped.
  int _generation = 0;

  void _load(S3Location location, {required bool append, String? token}) {
    final generation = append ? _generation : ++_generation;
    Future.sync(() => _repository.list(location, token: token)).then(
      (page) {
        if (!isClosed) {
          add(_BrowserPageLoaded(generation, page, append: append));
        }
      },
      onError: (Object e) {
        AppLog.s3.warningEvent(
          'list objects failed',
          fields: {'more': append},
          error: e,
        );
        if (!isClosed) {
          add(_BrowserLoadFailed(generation, S3Failure.from(e)));
        }
      },
    );
  }
}
