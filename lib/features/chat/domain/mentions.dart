/// Naming someone in a group message, as `@Name` in its text.
///
/// The message keeps the uids in `mentions`: those people are notified even when they muted
/// the group. Its text keeps the names as they were when it was written.
abstract final class MentionPolicy {
  /// Same as in `firestore.rules`.
  static const maxPerMessage = 50;

  /// What is being typed after an "@" that ends at [cursor], or null when that is not a
  /// mention ("me@example.com").
  static ({int start, String query})? typing(String text, int cursor) {
    if (cursor <= 0 || cursor > text.length) return null;
    final start = text.lastIndexOf('@', cursor - 1);
    if (start < 0 || !_startsWord(text, start)) return null;
    final query = text.substring(start + 1, cursor);
    if (query.length > 40 || query.contains('\n') || query.startsWith(' ')) {
      return null;
    }
    return (start: start, query: query);
  }

  /// Whether [name] or [username] has a word that begins with [query].
  static bool matches(String query, {required String name, String? username}) {
    final q = query.toLowerCase();
    if (q.isEmpty) return true;
    final n = name.toLowerCase();
    return n.startsWith(q) ||
        n.contains(' $q') ||
        (username?.toLowerCase().startsWith(q) ?? false);
  }

  /// The people of [picked] (uid to name, in the order they were picked) who are still named
  /// in [text]. "@Sara Ali" does not name "Sara"; of two people with the same name, the one
  /// picked last counts first.
  static List<String> stillIn(String text, Map<String, String> picked) {
    final times = <String, int>{};
    for (final p in split(text, picked.values)) {
      if (p.mention) times.update(p.text, (n) => n + 1, ifAbsent: () => 1);
    }
    final named = <String>[];
    for (final MapEntry(key: uid, value: name)
        in picked.entries.toList().reversed) {
      final left = times['@$name'] ?? 0;
      if (left == 0) continue;
      times['@$name'] = left - 1;
      named.add(uid);
    }
    return named.reversed.take(maxPerMessage).toList();
  }

  /// Cuts [text] into plain parts and `@Name` parts for each of [names].
  static List<({String text, bool mention})> split(
    String text,
    Iterable<String> names,
  ) {
    // Longest first: "@Sara Ali" before "@Sara".
    final sorted = names.where((n) => n.isNotEmpty).toSet().toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    if (sorted.isEmpty) return [(text: text, mention: false)];
    final pattern = RegExp(
      '@(?:${sorted.map(RegExp.escape).join('|')})(?![\\p{L}\\p{N}_])',
      unicode: true,
    );
    final parts = <({String text, bool mention})>[];
    var at = 0;
    for (final m in pattern.allMatches(text)) {
      if (!_startsWord(text, m.start)) continue;
      if (m.start > at) {
        parts.add((text: text.substring(at, m.start), mention: false));
      }
      parts.add((text: m[0]!, mention: true));
      at = m.end;
    }
    if (at < text.length) parts.add((text: text.substring(at), mention: false));
    return parts;
  }

  /// Whether the "@" at [at] begins a word. In Arabic it may follow a letter that is written
  /// together with the name: "و@سارة", "ل@سارة".
  static bool _startsWord(String text, int at) =>
      at == 0 ||
      _isSpace(text[at - 1]) ||
      ('وفبلك'.contains(text[at - 1]) && (at == 1 || _isSpace(text[at - 2])));

  static bool _isSpace(String c) => c.trim().isEmpty || '([{"\'،,'.contains(c);
}
