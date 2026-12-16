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
  Future<int> countUnread(
    String conversationId, {
    required String me,
    DateTime? since,
  });

  /// Returns the direct chat with [other], creating it if needed.
  Future<String> openDirect({required String me, required String other});

  /// Creates a group owned by [me], then adds [memberIds] one batch each (the rules check
  /// every addition against blocks). Returns the id and the uids that could not be added.
  Future<({String id, List<String> failed})> createGroup({
    required String me,
    required String name,
    String? description,
    GroupPermissions permissions = const GroupPermissions(),
    List<String> memberIds = const [],
  });

  Future<void> addMember(
    String conversationId, {
    required String me,
    required String uid,
  });

  /// Removes [uid]; pass `uid == me` to leave.
  Future<void> removeMember(
    String conversationId, {
    required String me,
    required String uid,
  });

  /// Each change below also writes a group event line ("Sara made Omar an admin").
  Future<void> setRole(
    String conversationId, {
    required String me,
    required String uid,
    required GroupRole role,
  });
  Future<void> transferOwnership(
    String conversationId, {
    required String me,
    required String to,
  });

  /// Creates (or with [previous], resets) the group's invite link as [code]; with no [code],
  /// turns the link off. The old code stops working at once.
  Future<void> setInviteCode(
    String conversationId, {
    required String me,
    String? code,
    String? previous,
  });

  /// Joins a group as a plain member with its current invite [code], with a "joined" line.
  Future<void> joinWithInvite(
    String conversationId, {
    required String me,
    required String code,
  });

  /// Sets the group photo to an uploaded [path], or removes it when null.
  Future<void> setGroupPhoto(
    String conversationId, {
    required String me,
    String? path,
  });

  /// Pass [previousName] to record a rename line when the name changed.
  Future<void> updateGroupInfo(
    String conversationId, {
    required String me,
    required String name,
    String? description,
    String? previousName,
  });
  Future<void> updatePermissions(
    String conversationId,
    GroupPermissions permissions,
  );

  Future<void> updateMyState(
    String conversationId,
    String uid,
    Map<String, Object?> changes,
  );

  /// Replaces the chat's pinned message ids (newest first).
  Future<void> setPinned(String conversationId, List<String> messageIds);
  Future<void> markRead(
    String conversationId,
    String uid, {
    String? lastMessageId,
  });

  /// Records that the conversation's newest message reached my device.
  Future<void> markDelivered(String conversationId, String uid);
}
