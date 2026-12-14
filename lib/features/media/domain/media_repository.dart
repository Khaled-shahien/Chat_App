import 'dart:typed_data';

/// Server-chosen object path plus a one-time signed upload URL.
class UploadTicket {
  const UploadTicket({required this.path, required this.uploadUrl});

  final String path;
  final String uploadUrl;
}

class SignedUrl {
  const SignedUrl({required this.url, required this.expiresAt});

  final String url;
  final DateTime expiresAt;
}

abstract interface class MediaRepository {
  Future<UploadTicket> requestUpload({
    required String conversationId,
    required String messageId,
    required String fileName,
    required String contentType,
    required int size,
  });

  /// Uploads [bytes] to the ticket's signed URL, reporting progress in [0, 1].
  Future<void> upload(
    UploadTicket ticket,
    Uint8List bytes, {
    required String contentType,
    void Function(double progress)? onProgress,
  });

  Future<SignedUrl> downloadUrl(String storagePath);

  /// Copies the files of message [fromMessageId] into chat [toConversationId] for the forwarded
  /// message [toMessageId]; returns the new paths in the message's order. I must be in both.
  Future<List<String>> forwardFiles({
    required String fromConversationId,
    required String fromMessageId,
    required String toConversationId,
    required String toMessageId,
  });

  /// Removes the stored file of a message I deleted for everyone (the server checks both).
  Future<void> delete(String storagePath);
}
