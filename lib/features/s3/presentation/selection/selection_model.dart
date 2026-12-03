import 'package:equatable/equatable.dart';

/// Selected keys, the anchor that Shift ranges start from, and the row the
/// keyboard is on.
final class Selection extends Equatable {
  const Selection({this.keys = const {}, this.anchor, this.focus});

  static const empty = Selection();

  final Set<String> keys;
  final String? anchor;
  final String? focus;

  bool contains(String key) => keys.contains(key);

  @override
  List<Object?> get props => [keys, anchor, focus];
}

/// File-manager selection rules over the rows in display [order].
///
/// | Input              | Result                                   |
/// |--------------------|------------------------------------------|
/// | click              | only that row; it becomes the anchor     |
/// | Ctrl/⌘ + click     | toggles that row; it becomes the anchor  |
/// | Shift + click      | anchor..row, replacing the selection     |
/// | Ctrl + Shift+click | anchor..row added to the selection       |
/// | ↑/↓                | moves to the next row and selects it     |
/// | Shift + ↑/↓        | extends anchor..row                      |
/// | Ctrl+A / Esc       | all rows / none                          |
abstract final class SelectionModel {
  static Selection click(String key) =>
      Selection(keys: {key}, anchor: key, focus: key);

  static Selection toggle(Selection s, String key) => Selection(
    keys: s.keys.contains(key) ? ({...s.keys}..remove(key)) : {...s.keys, key},
    anchor: key,
    focus: key,
  );

  static Selection range(
    Selection s,
    List<String> order,
    String key, {
    bool add = false,
  }) {
    final from = order.indexOf(s.anchor ?? key);
    final to = order.indexOf(key);
    if (to < 0) return s;
    if (from < 0) return click(key);
    final (lo, hi) = from <= to ? (from, to) : (to, from);
    final span = order.sublist(lo, hi + 1);
    return Selection(
      keys: add ? {...s.keys, ...span} : {...span},
      anchor: s.anchor,
      focus: key,
    );
  }

  static Selection all(List<String> order) => Selection(
    keys: {...order},
    anchor: order.isEmpty ? null : order.first,
    focus: order.isEmpty ? null : order.first,
  );

  static Selection move(
    Selection s,
    List<String> order,
    int delta, {
    bool extend = false,
  }) {
    if (order.isEmpty) return s;
    final current = s.focus == null ? -1 : order.indexOf(s.focus!);
    final next = current < 0
        ? (delta > 0 ? 0 : order.length - 1)
        : (current + delta).clamp(0, order.length - 1);
    final key = order[next];
    if (!extend) return click(key);
    return range(
      Selection(keys: s.keys, anchor: s.anchor ?? s.focus ?? key, focus: key),
      order,
      key,
    );
  }

  /// Drops rows that are no longer listed.
  static Selection retain(Selection s, List<String> order) {
    final present = order.toSet();
    return Selection(
      keys: s.keys.where(present.contains).toSet(),
      anchor: present.contains(s.anchor) ? s.anchor : null,
      focus: present.contains(s.focus) ? s.focus : null,
    );
  }
}
