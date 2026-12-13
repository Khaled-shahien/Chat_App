enum ConversationType { direct, group }

/// List preview of the latest message, written by its sender.
class LastMessage {
  const LastMessage({
    required this.id,
    required this.senderId,
    required this.type,
    required this.preview,
    this.createdAt,
  });

  final String id;
  final String senderId;
  final String type;
  final String preview;
  final DateTime? createdAt;
}

class Conversation {
  const Conversation({
    required this.id,
    required this.type,
    required this.memberIds,
    required this.typingKey,
    this.name,
    this.photoUrl,
    this.ownerId,
    this.lastMessage,
    this.lastActivityAt,
  });

  final String id;
  final ConversationType type;
  final List<String> memberIds;
  final String typingKey;
  final String? name;
  final String? photoUrl;
  final String? ownerId;
  final LastMessage? lastMessage;
  final DateTime? lastActivityAt;

  bool get isGroup => type == ConversationType.group;

  /// The other participant of a direct chat.
  String otherMember(String me) => memberIds.firstWhere((m) => m != me, orElse: () => me);

  /// Deterministic direct-chat id shared by both users (mirrors `firestore.rules`).
  static String directId(String a, String b) {
    final pair = [a, b]..sort();
    return 'd_${pair[0]}_${pair[1]}';
  }
}

/// The signed-in user's personal state in one conversation (`members/{uid}`).
class MemberState {
  const MemberState({
    required this.conversationId,
    required this.uid,
    required this.role,
    this.lastReadAt,
    this.pinned = false,
    this.archived = false,
    this.markedUnread = false,
    this.mutedUntil,
  });

  final String conversationId;
  final String uid;
  final String role;
  final DateTime? lastReadAt;
  final bool pinned;
  final bool archived;
  final bool markedUnread;
  final DateTime? mutedUntil;

  bool isMuted(DateTime now) => mutedUntil != null && mutedUntil!.isAfter(now);
}

/// One row of the conversation list: conversation + my state + unread count.
class ConversationListItem {
  const ConversationListItem({required this.conversation, this.state, this.unread = 0});

  final Conversation conversation;
  final MemberState? state;
  final int unread;

  bool get pinned => state?.pinned ?? false;
  bool get archived => state?.archived ?? false;
}

/// Pinned first, then most recent activity. Pending (null) timestamps sort as newest.
List<ConversationListItem> sortConversationList(List<ConversationListItem> items) {
  final far = DateTime.utc(9999);
  return [...items]..sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      final at = a.conversation.lastActivityAt ?? far;
      final bt = b.conversation.lastActivityAt ?? far;
      return bt.compareTo(at);
    });
}
