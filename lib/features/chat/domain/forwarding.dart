import '../../conversations/domain/conversation.dart';
import 'message.dart';

/// Which messages can be forwarded and where. The rules and the `media-url` function remain the
/// enforcement; these only shape the UI.
abstract final class ForwardPolicy {
  /// Chats one message can be forwarded to at once, to limit spam.
  static const maxTargets = 5;

  /// Not deleted, not a system notice, with content to copy. A message with files must already
  /// be on the server, which copies them from there.
  static bool canForward(Message m) {
    if (m.deletedForEveryone) return false;
    return switch (m.type) {
      MessageType.system => false,
      MessageType.text => (m.text ?? '').isNotEmpty,
      MessageType.location => m.location != null,
      MessageType.image ||
      MessageType.voice ||
      MessageType.file => m.attachments.isNotEmpty && !m.pending,
    };
  }

  /// A chat I can post in: still a member, not a direct chat with someone I blocked, and in a
  /// group, allowed to send by its permissions. Being blocked by the other person is not
  /// visible to me; the rules refuse that write.
  static bool canPostIn(
    ConversationListItem item, {
    required String me,
    required Set<String> blocked,
  }) {
    final c = item.conversation;
    if (!c.memberIds.contains(me)) return false;
    if (!c.isGroup) return !blocked.contains(c.otherMember(me));
    return GroupPolicy.canSend(
      c.permissions,
      item.state?.groupRole ?? GroupRole.none,
    );
  }
}
