import 'message.dart';

/// A message I starred. Private to me (`users/{uid}/starred/{cid}_{mid}`); the message itself
/// is read live from its chat, so edits show and deleted ones say so.
class StarredRef {
  const StarredRef({
    required this.conversationId,
    required this.messageId,
    this.starredAt,
  });

  final String conversationId;
  final String messageId;

  /// Server time; null while the write is pending.
  final DateTime? starredAt;
}

abstract final class StarPolicy {
  /// Most stars listed on the Starred messages screen.
  static const listLimit = 200;

  static String docId(String conversationId, String messageId) =>
      '${conversationId}_$messageId';

  /// A message on the server (it has a server time) that is not deleted or a system line.
  static bool canStar(Message m) =>
      !m.deletedForEveryone &&
      m.type != MessageType.system &&
      m.createdAt != null;
}

abstract interface class StarRepository {
  /// My stars, newest first.
  Stream<List<StarredRef>> watchAll(String uid);

  /// Ids of the messages I starred in one chat.
  Stream<Set<String>> watchIn(String uid, String conversationId);

  Future<void> star(String uid, String conversationId, String messageId);

  Future<void> unstar(String uid, String conversationId, String messageId);
}
