import 'package:aws_desktop/features/s3/presentation/selection/selection_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const order = ['a', 'b', 'c', 'd', 'e'];

  test('click selects one row and anchors there', () {
    final s = SelectionModel.click('c');
    expect(s.keys, {'c'});
    expect(s.anchor, 'c');
  });

  test('Ctrl+click toggles and moves the anchor', () {
    var s = SelectionModel.click('a');
    s = SelectionModel.toggle(s, 'c');
    expect(s.keys, {'a', 'c'});
    s = SelectionModel.toggle(s, 'a');
    expect(s.keys, {'c'});
    expect(s.anchor, 'a');
  });

  test('Shift+click replaces the selection with the range', () {
    var s = SelectionModel.click('b');
    s = SelectionModel.toggle(s, 'e');
    s = SelectionModel.range(s, order, 'c');
    expect(s.keys, {'c', 'd', 'e'}, reason: 'anchor is e, range e..c');
    s = SelectionModel.range(s, order, 'a');
    expect(s.keys, {'a', 'b', 'c', 'd', 'e'});
    expect(s.anchor, 'e', reason: 'Shift keeps the anchor');
  });

  test('Ctrl+Shift+click adds the range', () {
    var s = SelectionModel.click('a');
    s = SelectionModel.toggle(s, 'd');
    s = SelectionModel.range(s, order, 'e', add: true);
    expect(s.keys, {'a', 'd', 'e'});
  });

  test('Shift+click without an anchor acts like a click', () {
    final s = SelectionModel.range(Selection.empty, order, 'b');
    expect(s.keys, {'b'});
  });

  test('arrows move, Shift+arrows extend from the anchor', () {
    var s = SelectionModel.move(Selection.empty, order, 1);
    expect(s.keys, {'a'});
    s = SelectionModel.move(s, order, 1);
    expect(s.keys, {'b'});
    s = SelectionModel.move(s, order, 1, extend: true);
    s = SelectionModel.move(s, order, 1, extend: true);
    expect(s.keys, {'b', 'c', 'd'});
    s = SelectionModel.move(s, order, -1, extend: true);
    expect(s.keys, {'b', 'c'});
    s = SelectionModel.move(s, order, 10);
    expect(s.keys, {'e'}, reason: 'stops at the last row');
  });

  test('select all and pruning after a reload', () {
    final s = SelectionModel.all(order);
    expect(s.keys, order.toSet());
    final kept = SelectionModel.retain(s, ['a', 'c']);
    expect(kept.keys, {'a', 'c'});
    expect(kept.focus, 'a');
  });
}
