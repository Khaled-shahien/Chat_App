import '../../../core/text_problem.dart';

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

/// Who may do what in a group. Mirrors `validPermissions` in `firestore.rules`.
enum Audience { all, admins }

class GroupPermissions {
  const GroupPermissions({
    this.send = Audience.all,
    this.addMembers = Audience.admins,
    this.editInfo = Audience.admins,
  });

  final Audience send;
  final Audience addMembers;
  final Audience editInfo;

  static Audience _parse(Object? v) =>
      v == 'all' ? Audience.all : Audience.admins;

  /// Missing keys default to admins-only, matching the rules' `groupAllows`.
  factory GroupPermissions.fromMap(Map<Object?, Object?>? m) =>
      GroupPermissions(
        send: _parse(m?['send']),
        addMembers: _parse(m?['addMembers']),
        editInfo: _parse(m?['editInfo']),
      );

  Map<String, String> toMap() => {
    'send': send.name,
    'addMembers': addMembers.name,
    'editInfo': editInfo.name,
  };

  GroupPermissions copyWith({
    Audience? send,
    Audience? addMembers,
    Audience? editInfo,
  }) => GroupPermissions(
    send: send ?? this.send,
    addMembers: addMembers ?? this.addMembers,
    editInfo: editInfo ?? this.editInfo,
  );

  @override
  bool operator ==(Object other) =>
      other is GroupPermissions &&
      other.send == send &&
      other.addMembers == addMembers &&
      other.editInfo == editInfo;

  @override
  int get hashCode => Object.hash(send, addMembers, editInfo);
}

enum GroupRole {
  owner,
  admin,
  member,
  none;

  static GroupRole parse(String? s) => GroupRole.values.firstWhere(
    (r) => r.name == s,
    orElse: () => GroupRole.none,
  );

  bool get isAdmin => this == owner || this == admin;
}

/// Client-side mirror of the group rules, used to show only actions that will succeed.
/// The rules remain the enforcement; these only shape the UI.
abstract final class GroupPolicy {
  static const maxMembers = 256;
  static const maxNameLength = 80;
  static const maxDescriptionLength = 500;

  static bool _allows(Audience a, GroupRole me) =>
      a == Audience.all ? me != GroupRole.none : me.isAdmin;

  static bool canSend(GroupPermissions p, GroupRole me) => _allows(p.send, me);
  static bool canAddMembers(GroupPermissions p, GroupRole me) =>
      _allows(p.addMembers, me);
  static bool canEditInfo(GroupPermissions p, GroupRole me) =>
      _allows(p.editInfo, me);
  static bool canEditPermissions(GroupRole me) => me.isAdmin;

  /// Admins remove members; only the owner removes admins; nobody removes the owner.
  static bool canRemove(GroupRole me, GroupRole target) =>
      target != GroupRole.owner &&
      target != GroupRole.none &&
      (me == GroupRole.owner ||
          (me == GroupRole.admin && target == GroupRole.member));

  static bool canPromote(GroupRole me, GroupRole target) =>
      me.isAdmin && target == GroupRole.member;
  static bool canDemote(GroupRole me, GroupRole target) =>
      me == GroupRole.owner && target == GroupRole.admin;
  static bool canTransferTo(GroupRole me, GroupRole target) =>
      me == GroupRole.owner &&
      (target == GroupRole.admin || target == GroupRole.member);

  /// The rules never remove the owner, so they hand over ownership before leaving.
  static bool canLeave(GroupRole me) =>
      me == GroupRole.admin || me == GroupRole.member;

  static TextProblem? validateName(String? v) {
    final s = (v ?? '').trim();
    if (s.isEmpty) return TextProblem.empty;
    if (s.length > maxNameLength) return TextProblem.tooLong;
    return null;
  }
}

class Conversation {
  const Conversation({
    required this.id,
    required this.type,
    required this.memberIds,
    required this.typingKey,
    this.name,
    this.description,
    this.photoPath,
    this.inviteCode,
    this.ownerId,
    this.permissions = const GroupPermissions(),
    this.lastMessage,
    this.lastActivityAt,
    this.pinnedMessageIds = const [],
  });

  final String id;
  final ConversationType type;

  /// Pinned message ids, newest first (at most [PinPolicy.maxPins]).
  final List<String> pinnedMessageIds;
  final List<String> memberIds;
  final String typingKey;
  final String? name;
  final String? description;
  final GroupPermissions permissions;

  /// Group photo in private storage (`cid/photo/<uuid>.<ext>`), shown via a signed URL.
  final String? photoPath;

  /// The group's current invite link code; null while there is no link.
  final String? inviteCode;
  final String? ownerId;
  final LastMessage? lastMessage;
  final DateTime? lastActivityAt;

  bool get isGroup => type == ConversationType.group;

  /// The other participant of a direct chat.
  String otherMember(String me) =>
      memberIds.firstWhere((m) => m != me, orElse: () => me);

  /// Deterministic direct-chat id shared by both users (mirrors `firestore.rules`).
  /// Direct chat ids are `d_…` ([directId]); anything else is a group. Known from the id alone,
  /// before the conversation doc loads.
  static bool isDirectId(String id) => id.startsWith('d_');

  static String directId(String a, String b) {
    final pair = [a, b]..sort();
    return 'd_${pair[0]}_${pair[1]}';
  }
}

/// Who may pin messages and how the pinned list changes. Mirrors `pinsUpdate` in the rules.
abstract final class PinPolicy {
  static const maxPins = 3;

  /// Groups: whoever may edit the group info. Direct chats: either member, unless I blocked the
  /// other person (a block the other way is not visible to me; the rules refuse it).
  static bool canPin(
    Conversation c, {
    required GroupRole myRole,
    required bool iBlocked,
  }) => c.isGroup ? GroupPolicy.canEditInfo(c.permissions, myRole) : !iBlocked;

  /// [id] goes first; when the list is full the oldest pin drops off.
  static List<String> pin(List<String> current, String id) =>
      [id, ...current.where((x) => x != id)].take(maxPins).toList();

  static List<String> unpin(List<String> current, String id) =>
      current.where((x) => x != id).toList();
}

/// The signed-in user's personal state in one conversation (`members/{uid}`).
class MemberState {
  const MemberState({
    required this.conversationId,
    required this.uid,
    required this.role,
    this.lastReadAt,
    this.lastDeliveredAt,
    this.joinedAt,
    this.pinned = false,
    this.archived = false,
    this.markedUnread = false,
    this.mutedUntil,
  });

  final String conversationId;
  final String uid;
  final String role;
  final DateTime? lastReadAt;

  /// When this member's app last saw the newest message (it reached their device).
  final DateTime? lastDeliveredAt;
  final DateTime? joinedAt;

  /// Watermarks for receipts on [message]-style checks.
  ({DateTime? deliveredAt, DateTime? readAt}) get receipts =>
      (deliveredAt: lastDeliveredAt, readAt: lastReadAt);

  GroupRole get groupRole => GroupRole.parse(role);
  final bool pinned;
  final bool archived;
  final bool markedUnread;
  final DateTime? mutedUntil;

  bool isMuted(DateTime now) => mutedUntil != null && mutedUntil!.isAfter(now);
}

/// One row of the conversation list: conversation + my state + unread count.
class ConversationListItem {
  const ConversationListItem({
    required this.conversation,
    this.state,
    this.unread = 0,
  });

  final Conversation conversation;
  final MemberState? state;
  final int unread;

  bool get pinned => state?.pinned ?? false;
  bool get archived => state?.archived ?? false;
}

/// Pinned first, then most recent activity. Pending (null) timestamps sort as newest.
List<ConversationListItem> sortConversationList(
  List<ConversationListItem> items,
) {
  final far = DateTime.utc(9999);
  return [...items]..sort((a, b) {
    if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
    final at = a.conversation.lastActivityAt ?? far;
    final bt = b.conversation.lastActivityAt ?? far;
    return bt.compareTo(at);
  });
}

/// When my app should record that the newest message reached me (`lastDeliveredAt`).
abstract final class DeliveryPolicy {
  static bool needsDelivered(Conversation c, MemberState? s, String me) {
    final last = c.lastMessage;
    final at = last?.createdAt;
    if (s == null || last == null || at == null || last.senderId == me) {
      return false;
    }
    bool before(DateTime? t) => t == null || t.isBefore(at);
    return before(s.lastDeliveredAt) && before(s.lastReadAt);
  }
}
