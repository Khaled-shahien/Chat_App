import 'message.dart';

/// What I removed from my own view of one chat: single messages ("Delete for me") and
/// everything up to a time ("Clear chat"). Others still see all of it.
class HiddenView {
  const HiddenView({this.ids = const {}, this.clearedAt});

  final Set<String> ids;
  final DateTime? clearedAt;

  static const none = HiddenView();

  /// Unsent messages (no server time yet) are never hidden by a clear.
  bool hides(String id, DateTime? createdAt) =>
      ids.contains(id) ||
      (clearedAt != null &&
          createdAt != null &&
          !createdAt.isAfter(clearedAt!));

  List<Message> visible(List<Message> messages) => [
    for (final m in messages)
      if (!hides(m.id, m.createdAt)) m,
  ];
}

abstract final class HidePolicy {
  static String docId(String conversationId, String messageId) =>
      '${conversationId}_$messageId';

  /// System lines are shared history; everything else can be deleted for me.
  static bool canHide(Message m) => m.type != MessageType.system && !m.pending;
}

abstract interface class HiddenRepository {
  Stream<Set<String>> watchIn(String uid, String conversationId);

  /// Every hidden message of mine as `{cid}_{mid}` (for chat list previews).
  Stream<Set<String>> watchAll(String uid);

  Stream<Map<String, DateTime>> watchCleared(String uid);

  Future<void> hide(String uid, String conversationId, String messageId);

  Future<void> clear(String uid, String conversationId);
}
