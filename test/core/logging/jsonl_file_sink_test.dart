import 'dart:io';

import 'package:aws_desktop/core/logging/jsonl_file_sink.dart';
import 'package:aws_desktop/core/logging/log_entry.dart';
import 'package:aws_desktop/core/logging/log_reader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory dir;
  late DateTime now;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('aws_desktop_logs_');
    now = DateTime(2026, 12, 2, 10);
  });

  tearDown(() => dir.deleteSync(recursive: true));

  LogEntry entry(String message) => LogEntry(
    time: now,
    level: LogLevel.info,
    category: 'app',
    message: message,
  );

  List<String> names() =>
      JsonlFileSink.listLogFiles(dir).map((f) => p.basename(f.path)).toList();

  test('writes entries that the reader returns newest first', () {
    final sink = JsonlFileSink(directory: dir, clock: () => now)..open();
    sink
      ..write(entry('first'))
      ..write(entry('second'))
      ..close();
    final read = LogReader.readSync(dir);
    expect(read.map((e) => e.message), ['second', 'first']);
    expect(names(), ['app-20261202-001.jsonl']);
  });

  test('starts a new file on a new day', () {
    final sink = JsonlFileSink(directory: dir, clock: () => now)..open();
    sink.write(entry('day one'));
    now = DateTime(2026, 12, 3, 9);
    sink
      ..write(entry('day two'))
      ..close();
    expect(names(), ['app-20261202-001.jsonl', 'app-20261203-001.jsonl']);
  });

  test('starts a new file when the size limit is reached', () {
    final sink = JsonlFileSink(directory: dir, clock: () => now, maxBytes: 200)
      ..open();
    for (var i = 0; i < 5; i++) {
      sink.write(entry('message number $i with some padding text'));
    }
    sink.close();
    expect(names().length, greaterThan(1));
    expect(names().every((n) => n.startsWith('app-20261202-')), isTrue);
  });

  test(
    'deletes files older than the retention period and beyond the limit',
    () {
      for (final day in ['20261120', '20261126', '20261128', '20261130']) {
        File(p.join(dir.path, 'app-$day-001.jsonl')).writeAsStringSync('');
      }
      JsonlFileSink(directory: dir, clock: () => now, maxFiles: 3)
        ..open()
        ..close();
      expect(names(), [
        'app-20261128-001.jsonl',
        'app-20261130-001.jsonl',
        'app-20261202-001.jsonl',
      ]);
    },
  );

  test('reader skips broken lines and respects since', () {
    File(p.join(dir.path, 'app-20261202-001.jsonl')).writeAsStringSync(
      '{"t":"2026-12-02T08:00:00.000","l":"INFO","c":"app","msg":"old"}\n'
      'not json\n'
      '{"t":"2026-12-02T11:00:00.000","l":"ERROR","c":"s3","msg":"new"}\n',
    );
    final read = LogReader.readSync(dir, since: DateTime(2026, 12, 2, 9));
    expect(read.single.message, 'new');
    expect(read.single.level, LogLevel.error);
  });
}
