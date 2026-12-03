/// Minimal reader for the INI format of `~/.aws/config` and
/// `~/.aws/credentials`.
///
/// Only top-level `key = value` pairs are read. Indented lines belong to a
/// nested block (such as `s3 =` settings) and are skipped.
abstract final class IniDocument {
  static final _section = RegExp(r'^\[\s*([^\]]+?)\s*\]');

  /// Section name → its key/value pairs. Later duplicates win, as in the CLI.
  static Map<String, Map<String, String>> parse(String text) {
    final sections = <String, Map<String, String>>{};
    Map<String, String>? current;
    for (final raw in text.split(RegExp(r'\r?\n'))) {
      if (raw.trim().isEmpty || _isComment(raw.trim())) continue;
      final header = _section.firstMatch(raw.trim());
      if (header != null) {
        current = sections.putIfAbsent(header[1]!, () => {});
        continue;
      }
      if (current == null || raw.startsWith(RegExp(r'\s'))) continue;
      final eq = raw.indexOf('=');
      if (eq <= 0) continue;
      final key = raw.substring(0, eq).trim().toLowerCase();
      final value = raw.substring(eq + 1).trim();
      current[key] = value;
    }
    return sections;
  }

  /// [text] without the sections named in [names]. Everything else,
  /// comments included, is kept as it was.
  static String removeSections(String text, Set<String> names) {
    final lines = text.split('\n');
    final kept = <String>[];
    var skipping = false;
    for (final line in lines) {
      final header = _section.firstMatch(line.trim());
      if (header != null) skipping = names.contains(header[1]!);
      if (!skipping) kept.add(line);
    }
    return kept.join('\n');
  }

  static bool _isComment(String line) =>
      line.startsWith('#') || line.startsWith(';');
}
