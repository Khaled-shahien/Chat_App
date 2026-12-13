import 'conversation.dart';

abstract interface class ConversationRepository {
  /// Conversations I belong to, most recent first.
  Stream<List<Conversation>> watchMine(String uid, {int limit = 50});
  Stream<Conversation?> watch(String conversationId);

  /// My member docs across all conversations, keyed by conversation id.
  Stream<Map<String, MemberState>> watchMyStates(String uid);

  /// Members of one conversation (for read receipts and roles).
  Stream<List<MemberState>> watchMembers(String conversationId);

  /// Messages from others newer than [since]; null [since] counts everything.
  Future<int> countUnread(String conversationId, {required String me, DateTime? since});

  /// Returns the direct chat with [other], creating it if needed.
  Future<String> openDirect({required String me, required String other});

  Future<void> updateMyState(String conversationId, String uid, Map<String, Object?> changes);
  Future<void> markRead(String conversationId, String uid, {String? lastMessageId});
}
