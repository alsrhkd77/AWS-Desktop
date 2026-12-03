import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/logging/log_entry.dart';
import '../../../core/logging/log_reader.dart';

enum LogPeriod { today, week, all }

enum LogsStatus { loading, ready, failed }

/// Log entries for the selected period plus in-memory filters.
final class LogsState extends Equatable {
  const LogsState({
    this.status = LogsStatus.loading,
    this.entries = const [],
    this.category,
    this.minLevel = LogLevel.info,
    this.period = LogPeriod.today,
    this.query = '',
    this.selected,
  });

  final LogsStatus status;

  /// Loaded entries for [period], newest first.
  final List<LogEntry> entries;

  /// Null shows every category.
  final String? category;
  final LogLevel minLevel;
  final LogPeriod period;
  final String query;
  final LogEntry? selected;

  List<LogEntry> get visible {
    final q = query.trim().toLowerCase();
    return [
      for (final e in entries)
        if (e.level.index >= minLevel.index &&
            (category == null || e.category == category) &&
            (q.isEmpty || _matches(e, q)))
          e,
    ];
  }

  static bool _matches(LogEntry e, String q) =>
      e.message.toLowerCase().contains(q) ||
      e.fields.values.any((v) => '$v'.toLowerCase().contains(q)) ||
      (e.error?.toLowerCase().contains(q) ?? false);

  LogsState copyWith({
    LogsStatus? status,
    List<LogEntry>? entries,
    String? Function()? category,
    LogLevel? minLevel,
    LogPeriod? period,
    String? query,
    LogEntry? Function()? selected,
  }) => LogsState(
    status: status ?? this.status,
    entries: entries ?? this.entries,
    category: category != null ? category() : this.category,
    minLevel: minLevel ?? this.minLevel,
    period: period ?? this.period,
    query: query ?? this.query,
    selected: selected != null ? selected() : this.selected,
  );

  @override
  List<Object?> get props => [
    status,
    entries,
    category,
    minLevel,
    period,
    query,
    selected,
  ];
}

class LogsCubit extends Cubit<LogsState> {
  LogsCubit(this._reader, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now,
      super(const LogsState());

  final LogReader _reader;
  final DateTime Function() _clock;

  Future<void> load() async {
    emit(state.copyWith(status: LogsStatus.loading));
    try {
      final entries = await _reader.read(since: _since(state.period));
      if (isClosed) return;
      emit(
        state.copyWith(
          status: LogsStatus.ready,
          entries: entries,
          selected: () =>
              entries.contains(state.selected) ? state.selected : null,
        ),
      );
    } on Exception catch (e, st) {
      AppLog.app.errorEvent('reading logs failed', error: e, stackTrace: st);
      if (!isClosed) emit(state.copyWith(status: LogsStatus.failed));
    }
  }

  Future<void> setPeriod(LogPeriod period) async {
    emit(state.copyWith(period: period));
    await load();
  }

  void setCategory(String? category) =>
      emit(state.copyWith(category: () => category));

  void setMinLevel(LogLevel level) => emit(state.copyWith(minLevel: level));

  void setQuery(String query) => emit(state.copyWith(query: query));

  void select(LogEntry? entry) => emit(state.copyWith(selected: () => entry));

  DateTime? _since(LogPeriod period) {
    final now = _clock();
    return switch (period) {
      LogPeriod.today => DateTime(now.year, now.month, now.day),
      LogPeriod.week => now.subtract(const Duration(days: 7)),
      LogPeriod.all => null,
    };
  }
}
