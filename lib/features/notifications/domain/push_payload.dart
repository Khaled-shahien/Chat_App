/// The data block `notify` sends with a message push: `{type: message, conversationId, messageId}`.
abstract final class PushPayload {
  /// The chat a message push is about, or null for anything else.
  static String? messageConversation(Map<String, dynamic> data) {
    final cid = data['conversationId'];
    return data['type'] == 'message' && cid is String && cid.isNotEmpty
        ? cid
        : null;
  }
}
