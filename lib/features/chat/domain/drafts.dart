/// What I began to write in one chat and did not send.
class Draft {
  const Draft({required this.text, this.mentions = const {}});

  final String text;

  /// People I picked from the list while writing: uid to the name in the text.
  final Map<String, String> mentions;

  Map<String, Object> toMap() => {
    'text': text,
    if (mentions.isNotEmpty) 'mentions': mentions,
  };

  /// Null for anything that is not a draft.
  static Draft? fromMap(Object? m) {
    if (m is! Map || m['text'] is! String) return null;
    final mentions = m['mentions'];
    return Draft(
      text: m['text'] as String,
      mentions: {
        if (mentions is Map)
          for (final e in mentions.entries)
            if (e.key is String && e.value is String)
              e.key as String: e.value as String,
      },
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Draft &&
      other.text == text &&
      other.mentions.length == mentions.length &&
      mentions.entries.every((e) => other.mentions[e.key] == e.value);

  @override
  int get hashCode => Object.hash(text, mentions.length);
}
