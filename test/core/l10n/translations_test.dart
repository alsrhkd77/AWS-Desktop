import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _pluralForms = {'zero', 'one', 'two', 'few', 'many', 'other'};

Map<String, Object?> _load(String code) =>
    jsonDecode(File('assets/translations/$code.json').readAsStringSync())
        as Map<String, Object?>;

/// Leaf keys; a plural map counts as one leaf.
Map<String, Object?> _leaves(Map<String, Object?> map, [String prefix = '']) {
  final out = <String, Object?>{};
  map.forEach((key, value) {
    final path = '$prefix$key';
    if (value is Map<String, Object?> &&
        !value.keys.every(_pluralForms.contains)) {
      out.addAll(_leaves(value, '$path.'));
    } else {
      out[path] = value;
    }
  });
  return out;
}

void main() {
  final en = _leaves(_load('en'));
  final ko = _leaves(_load('ko'));

  test('English and Korean have the same keys', () {
    expect(ko.keys.toSet(), en.keys.toSet());
  });

  test('plurals have an "other" form in both languages', () {
    for (final entry in {...en, ...ko}.entries) {
      if (entry.value is Map) {
        expect(
          (entry.value! as Map).containsKey('other'),
          isTrue,
          reason: entry.key,
        );
      }
    }
  });

  test('placeholders are {} or {name}; easy_localization has no {0}', () {
    final numbered = RegExp(r'\{\d+\}');
    for (final MapEntry(:key, :value) in {...en, ...ko}.entries) {
      final texts = value is Map ? value.values : [value];
      for (final text in texts) {
        expect(numbered.hasMatch('$text'), isFalse, reason: key);
      }
    }
  });
}
