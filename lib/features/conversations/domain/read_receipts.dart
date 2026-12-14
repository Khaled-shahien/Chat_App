import 'conversation.dart';

/// Read receipts setting. Off: in direct chats my reads stay private (the other member sees
/// "delivered", never "read") and, in return, I do not see theirs. Group chats always share
/// reads, as in most chat apps, because a group's ticks need everyone's.
abstract final class ReadReceiptsPolicy {
  /// Whether my read time goes on the shared member doc for this chat.
  static bool sharesReads({required bool enabled, required bool isGroup}) =>
      enabled || isGroup;

  /// The later of my shared and private read times (unread counts use both).
  static DateTime? latest(DateTime? shared, DateTime? private) {
    if (shared == null) return private;
    if (private == null) return shared;
    return private.isAfter(shared) ? private : shared;
  }

  /// Others' states as I may see them: with my receipts off in a direct chat, their read
  /// times are dropped, so my ticks stop at delivered. A read still means the message reached
  /// them, so it counts as delivered.
  static List<MemberState> visible(
    Iterable<MemberState> others, {
    required bool enabled,
    required bool isGroup,
  }) => [
    for (final o in others)
      sharesReads(enabled: enabled, isGroup: isGroup)
          ? o
          : MemberState(
              conversationId: o.conversationId,
              uid: o.uid,
              role: o.role,
              lastDeliveredAt: latest(o.lastDeliveredAt, o.lastReadAt),
              joinedAt: o.joinedAt,
              pinned: o.pinned,
              archived: o.archived,
              markedUnread: o.markedUnread,
              mutedUntil: o.mutedUntil,
            ),
  ];
}

abstract interface class ReadReceiptsRepository {
  /// My setting; on unless I turned it off.
  Stream<bool> watchEnabled(String uid);
  Future<void> setEnabled(String uid, bool enabled);

  /// My private read times by conversation id.
  Stream<Map<String, DateTime>> watchPrivateReads(String uid);

  /// Marks a chat read without telling the other member.
  Future<void> markReadPrivately(String conversationId, String uid);
}
