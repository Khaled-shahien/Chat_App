import 'message.dart';

abstract interface class MessageRepository {
  /// Newest [limit] messages, newest first. Includes my pending writes.
  Stream<List<Message>> watchLatest(String conversationId, {required int limit});

  /// Writes the message, the conversation preview and my read watermark in one batch.
  /// Completes when the server acknowledges it; the UI does not wait for that.
  Future<void> sendText({
    required String conversationId,
    required String senderId,
    required String messageId,
    required String text,
    ReplyRef? replyTo,
  });
}
