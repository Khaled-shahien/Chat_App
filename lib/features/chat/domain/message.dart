import 'package:characters/characters.dart';

import '../../../core/doc_fields.dart';
import '../../../core/time_format.dart';
import 'attachment.dart';
import 'shared_location.dart';

export 'attachment.dart';
export 'shared_location.dart';

enum MessageType { text, image, voice, file, location, system }

/// Delivery lifecycle shown on my own messages (REALTIME_CHAT_ARCHITECTURE.md §4).
enum MessageStatus { sending, sent, delivered, read }

/// How far one other member got with one of my messages.
enum Receipt { waiting, delivered, read }

/// What a group event line (`type: system`) records. The rules check it against the change it
/// was written with.
class SystemEvent {
  const SystemEvent({required this.action, this.target, this.name});

  /// `add`, `remove`, `promote`, `demote`, `owner`, `rename`, `photo` or `photo_removed`.
  final String action;

  /// The member it is about (not for `rename`).
  final String? target;

  /// The new group name (`rename` only).
  final String? name;

  static SystemEvent? fromMap(Object? m) {
    if (m is! Map || m['action'] is! String) return null;
    return SystemEvent(
      action: m['action'] as String,
      target: textOf(m['target']),
      name: textOf(m['name']),
    );
  }

  Map<String, Object> toMap() => {
    'action': action,
    'target': ?target,
    'name': ?name,
  };

  /// One line for the chat, with the actor's and target's display names. [me] is my uid.
  String describe({
    required String actor,
    required String actorName,
    required String me,
    String? targetName,
  }) {
    final who = actor == me ? 'You' : actorName;
    final whom = target == me ? 'you' : (targetName ?? 'someone');
    return switch (action) {
      'add' => '$who added $whom',
      'join' => '$who joined via invite link',
      'remove' when target == actor => '$who left',
      'remove' => '$who removed $whom',
      'promote' => '$who made $whom an admin',
      'demote' => '$who removed $whom as admin',
      'owner' => '$who made $whom the group owner',
      'rename' => '$who changed the group name to "${name ?? ''}"',
      'photo' => '$who changed the group photo',
      'photo_removed' => '$who removed the group photo',
      _ => '$who updated the group',
    };
  }
}

class ReplyRef {
  const ReplyRef({
    required this.messageId,
    required this.senderId,
    required this.preview,
  });

  final String messageId;
  final String senderId;
  final String preview;
}

class Message {
  const Message({
    required this.id,
    required this.senderId,
    required this.type,
    this.text,
    this.createdAt,
    this.editedAt,
    this.deletedForEveryone = false,
    this.replyTo,
    this.forwarded = false,
    this.pending = false,
    this.attachments = const [],
    this.location,
    this.reactions = const {},
    this.event,
  });

  /// Set on group event lines (`type: system`).
  final SystemEvent? event;

  /// One emoji per member who reacted, keyed by uid.
  final Map<String, String> reactions;

  final String id;
  final String senderId;
  final MessageType type;
  final String? text;

  /// Server time; null while the write is still pending.
  final DateTime? createdAt;
  final DateTime? editedAt;
  final bool deletedForEveryone;
  final ReplyRef? replyTo;
  final bool forwarded;
  final List<Attachment> attachments;

  /// Set on `location` messages; null if missing or invalid.
  final SharedLocation? location;

  /// True while the write has not been acknowledged by the server.
  final bool pending;

  /// One member's receipt for this message from their watermarks (reading implies delivery).
  Receipt receiptFor({DateTime? deliveredAt, DateTime? readAt}) {
    final at = createdAt;
    if (at == null) return Receipt.waiting;
    if (readAt != null && !readAt.isBefore(at)) return Receipt.read;
    if (deliveredAt != null && !deliveredAt.isBefore(at)) {
      return Receipt.delivered;
    }
    return Receipt.waiting;
  }

  /// Status for my own message given the other members' watermarks: read once everyone read
  /// it, delivered once it reached everyone, otherwise sent.
  MessageStatus statusFor(
    Iterable<({DateTime? deliveredAt, DateTime? readAt})> others,
  ) {
    if (pending || createdAt == null) return MessageStatus.sending;
    final receipts = [
      for (final o in others)
        receiptFor(deliveredAt: o.deliveredAt, readAt: o.readAt),
    ];
    if (receipts.isEmpty) return MessageStatus.sent;
    if (receipts.every((r) => r == Receipt.read)) return MessageStatus.read;
    if (receipts.every((r) => r != Receipt.waiting)) {
      return MessageStatus.delivered;
    }
    return MessageStatus.sent;
  }
}

/// Validation mirrored from `firestore.rules` (non-empty, ≤ 4000 chars).
abstract final class MessagePolicy {
  static const maxTextLength = 4000;
  static const previewLength = 120;

  static String? normalizeText(String raw) {
    final t = raw.trim();
    if (t.isEmpty || t.length > maxTextLength) return null;
    return t;
  }

  /// Placeholder for a message deleted for everyone, in the bubble, quotes and list preview.
  static const deletedText = 'This message was deleted';

  /// How long after sending a message its sender may delete it for everyone (mirrors the rules).
  static const deleteWindow = Duration(hours: 1);

  /// How long after sending a text message its sender may edit it (mirrors the rules).
  static const editWindow = Duration(minutes: 15);

  /// My own text message, delivered to the server (it has a server time), not deleted, sent
  /// less than [editWindow] ago.
  static bool canEdit(Message m, {required String me, required DateTime now}) =>
      m.senderId == me &&
      m.type == MessageType.text &&
      !m.deletedForEveryone &&
      m.createdAt != null &&
      now.difference(m.createdAt!) < editWindow;

  /// My own message, not already deleted, sent less than [deleteWindow] ago. A message still
  /// waiting for the server can be deleted too: the delete is queued behind it.
  static bool canDeleteForEveryone(
    Message m, {
    required String me,
    required DateTime now,
  }) =>
      m.senderId == me &&
      !m.deletedForEveryone &&
      m.type != MessageType.system &&
      (m.createdAt == null || now.difference(m.createdAt!) < deleteWindow);

  /// One line describing [m], for quotes and the chat list preview.
  static String summary(Message m) => preview(switch (m.type) {
    MessageType.image => MediaPolicy.previewFor(m.text),
    MessageType.location => LocationPolicy.preview,
    MessageType.file => MediaPolicy.documentPreview(
      m.attachments.firstOrNull?.name,
    ),
    MessageType.voice => MediaPolicy.voicePreview(
      m.attachments.firstOrNull?.durationMs,
    ),
    _ => m.text ?? '',
  });

  static String preview(String text) {
    final oneLine = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (oneLine.length <= previewLength) return oneLine;
    // Whole characters only: cutting through an emoji leaves a broken sign behind.
    final cut = StringBuffer();
    for (final c in oneLine.characters) {
      if (cut.length + c.length > previewLength - 1) break;
      cut.write(c);
    }
    return '$cut…';
  }
}

/// Runs of consecutive messages from one sender on one day, as the chat groups them.
abstract final class MessageRuns {
  /// Whether message [i] of a newest-first list is the newest of its run (where a group shows
  /// the sender's photo).
  static bool lastOfRun(List<Message> newestFirst, int i) {
    if (i == 0) return true;
    final newer = newestFirst[i - 1];
    final m = newestFirst[i];
    return newer.senderId != m.senderId ||
        newer.type == MessageType.system ||
        (newer.createdAt != null &&
            m.createdAt != null &&
            !isSameDay(newer.createdAt!, m.createdAt!));
  }
}
