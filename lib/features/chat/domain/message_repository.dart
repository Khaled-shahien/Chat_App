import 'message.dart';

abstract interface class MessageRepository {
  /// Newest [limit] messages, newest first. Includes my pending writes.
  Stream<List<Message>> watchLatest(
    String conversationId, {
    required int limit,
  });

  /// Newest messages (at most [SearchPolicy.resultLimit]) whose word index holds [token].
  Future<List<Message>> search(String conversationId, String token);

  /// Adds the word index to my own messages among the newest [scanLimit] that predate it.
  /// Only the sender may write it, so each member's app indexes what they sent. Returns how
  /// many messages it indexed.
  Future<int> indexMine(
    String conversationId,
    String uid, {
    int scanLimit = 500,
  });

  /// One message, live; null when it does not exist.
  Stream<Message?> watchMessage(String conversationId, String messageId);

  /// Writes the message, the conversation preview and my read watermark in one batch.
  /// Completes when the server acknowledges it; the UI does not wait for that.
  Future<void> sendText({
    required String conversationId,
    required String senderId,
    required String messageId,
    required String text,
    ReplyRef? replyTo,
    List<String> mentions = const [],
  });

  /// Same as [sendText] for an already-uploaded image with an optional caption.
  Future<void> sendImage({
    required String conversationId,
    required String senderId,
    required String messageId,
    required Attachment attachment,
    String? caption,
    ReplyRef? replyTo,
  });

  /// Same as [sendText] for an already-uploaded document; `attachment.name` is shown.
  Future<void> sendFile({
    required String conversationId,
    required String senderId,
    required String messageId,
    required Attachment attachment,
    ReplyRef? replyTo,
  });

  /// Same as [sendText] for a point the user chose to share.
  Future<void> sendLocation({
    required String conversationId,
    required String senderId,
    required String messageId,
    required SharedLocation location,
    ReplyRef? replyTo,
  });

  /// Writes a copy of [source] as a new forwarded message (same type, text, location), with
  /// [attachments] already copied into this chat. Same batch as [sendText].
  Future<void> forward({
    required String conversationId,
    required String senderId,
    required String messageId,
    required Message source,
    required List<Attachment> attachments,
  });

  /// Sets my reaction on a message to [emoji], or removes it when null. Only `reactions.{uid}`
  /// changes, which is all the rules allow a non-sender to touch.
  Future<void> setReaction({
    required String conversationId,
    required String messageId,
    required String uid,
    required String? emoji,
  });

  /// Replaces the text of my text message and stamps `editedAt` with the server time; when it
  /// is the chat's last message ([wasLast]) the list preview follows, in the same batch.
  Future<void> editText({
    required String conversationId,
    required String messageId,
    required String text,
    required bool wasLast,
  });

  /// Deletes my message for everyone: clears its content and, when it is the chat's last
  /// message ([wasLast]), the list preview too, in one batch. Completes on server commit.
  Future<void> deleteForEveryone({
    required String conversationId,
    required String messageId,
    required bool wasLast,
  });

  /// Same as [sendText] for an already-uploaded voice note.
  Future<void> sendVoice({
    required String conversationId,
    required String senderId,
    required String messageId,
    required Attachment attachment,
    ReplyRef? replyTo,
  });
}
