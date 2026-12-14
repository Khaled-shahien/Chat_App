import 'message.dart';

/// Word index for message search. Firestore has no text search, so each message stores
/// `searchTokens`: every word of its text (and a document's name) plus each word's beginnings,
/// normalized. A search asks Firestore for one query word with `array-contains`, then checks the
/// other words here. Mirrors the size limit in `firestore.rules`.
abstract final class SearchPolicy {
  /// Shortest word beginning that is indexed or searched.
  static const minWordLength = 2;

  /// Longer words are indexed by their first [maxWordLength] characters only.
  static const maxWordLength = 20;

  /// Most tokens stored on one message (the rules refuse more).
  static const maxTokens = 200;

  static const resultLimit = 50;

  static final _word = RegExp(r'[\p{L}\p{N}]+', unicode: true);
  // Arabic short vowels and marks, dagger alef, and the tatweel stretch character.
  static final _arabicMarks = RegExp('[ً-ٰٟـ]');

  /// Lowercase, without Arabic marks, with Arabic letter variants folded (أ إ آ ٱ → ا,
  /// ى → ي, ة → ه, ؤ → و, ئ → ي) so spelling variants find each other.
  static String normalize(String s) => s
      .toLowerCase()
      .replaceAll(_arabicMarks, '')
      .replaceAll(RegExp('[أإآٱ]'), 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه')
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي');

  /// Words of [s], normalized and cut to [maxWordLength]; shorter than [minWordLength] dropped.
  static List<String> words(String s) => [
    for (final m in _word.allMatches(normalize(s)))
      if (m[0]!.length >= minWordLength)
        m[0]!.length > maxWordLength
            ? m[0]!.substring(0, maxWordLength)
            : m[0]!,
  ];

  /// Tokens to store for [text]: whole words first (so a capped long message still finds every
  /// word it can), then their beginnings. Empty when there is nothing to index.
  static List<String> tokensFor(String? text) {
    if (text == null) return const [];
    final ws = words(text);
    final out = <String>{...ws};
    for (final w in ws) {
      for (var n = minWordLength; n < w.length; n++) {
        out.add(w.substring(0, n));
      }
    }
    return out.take(maxTokens).toList();
  }

  /// What is indexed for [m]: its text (captions included) and a document's name.
  static String? indexedText({
    required MessageType type,
    String? text,
    String? fileName,
  }) {
    final parts = [?text, if (type == MessageType.file) ?fileName];
    return parts.isEmpty ? null : parts.join(' ');
  }

  /// The query word sent to Firestore: the longest one, which narrows results the most.
  /// Null when the query has no searchable word.
  static String? queryToken(String query) {
    final ws = words(query);
    if (ws.isEmpty) return null;
    return ws.reduce((a, b) => b.length > a.length ? b : a);
  }

  /// True when every query word is a word, or the beginning of a word, of [m].
  static bool matches(Message m, String query) {
    if (m.deletedForEveryone) return false;
    final tokens = tokensFor(
      indexedText(
        type: m.type,
        text: m.text,
        fileName: m.attachments.firstOrNull?.name,
      ),
    ).toSet();
    final ws = words(query);
    return ws.isNotEmpty && ws.every(tokens.contains);
  }
}
