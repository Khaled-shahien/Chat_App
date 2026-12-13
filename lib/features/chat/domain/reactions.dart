/// One emoji on a message and who reacted with it.
class ReactionGroup {
  const ReactionGroup({
    required this.emoji,
    required this.uids,
    required this.mine,
  });

  final String emoji;

  /// Who reacted with [emoji], in a stable order.
  final List<String> uids;

  /// I am one of [uids].
  final bool mine;

  int get count => uids.length;
}

/// Rules for reactions: one emoji per person per message, stored as `reactions.{uid}`.
abstract final class ReactionPolicy {
  /// The quick bar above the long-press menu.
  static const quick = ['👍', '❤️', '😂', '😮', '😢', '🙏'];

  /// Longest emoji the rules accept (UTF-16 code units; covers ZWJ sequences and flags).
  static const maxLength = 16;

  /// What tapping [emoji] does to my reaction: remove it if it is already mine, else set it.
  static String? toggle(String? current, String emoji) =>
      current == emoji ? null : emoji;

  /// Groups [reactions] by emoji, most used first (ties: the emoji first seen by uid order).
  /// Reactions from [hidden] people (those I blocked) are left out.
  static List<ReactionGroup> summarize(
    Map<String, String> reactions, {
    required String me,
    Set<String> hidden = const {},
  }) {
    final byEmoji = <String, List<String>>{};
    final uids = reactions.keys.where((u) => !hidden.contains(u)).toList()
      ..sort();
    for (final u in uids) {
      byEmoji.putIfAbsent(reactions[u]!, () => []).add(u);
    }
    final order = byEmoji.keys.toList();
    final groups = [
      for (final e in order)
        ReactionGroup(
          emoji: e,
          uids: byEmoji[e]!,
          mine: byEmoji[e]!.contains(me),
        ),
    ];
    // Stable sort: equal counts keep first-seen order.
    final indexed = groups.asMap().entries.toList()
      ..sort((a, b) {
        final c = b.value.count.compareTo(a.value.count);
        return c != 0 ? c : a.key.compareTo(b.key);
      });
    return [for (final e in indexed) e.value];
  }
}
