import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/failure.dart';
import '../../../core/firebase_providers.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../media/presentation/media_providers.dart';
import '../domain/message.dart';
import 'chat_providers.dart';

/// An image the user picked, already resized on device.
class PickedImage {
  const PickedImage({
    required this.bytes,
    required this.fileName,
    required this.mime,
    this.width,
    this.height,
  });

  final Uint8List bytes;
  final String fileName;
  final String mime;
  final int? width;
  final int? height;
}

/// A recorded voice note, ready to upload.
class PickedVoice {
  const PickedVoice({
    required this.bytes,
    required this.duration,
    this.waveform = const [],
  });

  final Uint8List bytes;
  final Duration duration;
  final List<int> waveform;
}

/// A document the user picked: PDF, Office file, ZIP or plain text.
class PickedDocument {
  const PickedDocument({
    required this.bytes,
    required this.name,
    required this.mime,
  });

  final Uint8List bytes;

  /// Display name, already shortened by [MediaPolicy.documentName].
  final String name;
  final String mime;
}

/// An image, voice note or document waiting to become a message: uploading, or failed and waiting for a retry.
class OutgoingUpload {
  const OutgoingUpload({
    required this.messageId,
    this.image,
    this.voice,
    this.document,
    this.caption,
    this.replyTo,
    this.progress = 0,
    this.error,
  });

  final String messageId;

  /// Exactly one of [image], [voice] and [document] is set.
  final PickedImage? image;
  final PickedVoice? voice;
  final PickedDocument? document;
  final String? caption;
  final ReplyRef? replyTo;
  final double progress;

  /// Non-null when the upload failed; the bubble offers a retry.
  final Object? error;

  OutgoingUpload copyWith({
    double? progress,
    Object? error,
    bool clearError = false,
  }) => OutgoingUpload(
    messageId: messageId,
    image: image,
    voice: voice,
    document: document,
    caption: caption,
    replyTo: replyTo,
    progress: progress ?? this.progress,
    error: clearError ? null : (error ?? this.error),
  );
}

/// Upload-first media sending for one conversation. The message is written only after the
/// bytes are stored, so recipients never see a message whose file is missing. Kept alive
/// so uploads continue when the user leaves the chat screen.
class OutgoingUploads extends Notifier<List<OutgoingUpload>> {
  OutgoingUploads(this.conversationId);

  final String conversationId;

  @override
  List<OutgoingUpload> build() => const [];

  /// Validates and queues [images]; the caption goes on the first one. Returns the number
  /// rejected client-side (too large / unsupported) so the UI can say so.
  int enqueue(List<PickedImage> images, {String? caption, ReplyRef? replyTo}) {
    var rejected = 0;
    var first = true;
    for (final img in images.take(MediaPolicy.maxImagesPerSend)) {
      if (img.bytes.length > MediaPolicy.maxImageBytes) {
        rejected++;
        continue;
      }
      final upload = OutgoingUpload(
        messageId: ref.read(idGeneratorProvider)(),
        image: img,
        caption: first ? caption : null,
        replyTo: first ? replyTo : null,
      );
      first = false;
      state = [...state, upload];
      unawaited(_run(upload));
    }
    return rejected;
  }

  /// Queues a recorded voice note. Returns false when it is over the size limit.
  bool enqueueVoice(PickedVoice voice, {ReplyRef? replyTo}) {
    if (voice.bytes.length > MediaPolicy.maxVoiceBytes) return false;
    final upload = OutgoingUpload(
      messageId: ref.read(idGeneratorProvider)(),
      voice: voice,
      replyTo: replyTo,
    );
    state = [...state, upload];
    unawaited(_run(upload));
    return true;
  }

  /// Queues a picked document. Returns false when it is over the size limit.
  bool enqueueDocument(PickedDocument doc, {ReplyRef? replyTo}) {
    if (doc.bytes.length > MediaPolicy.maxDocumentBytes) return false;
    final upload = OutgoingUpload(
      messageId: ref.read(idGeneratorProvider)(),
      document: doc,
      replyTo: replyTo,
    );
    state = [...state, upload];
    unawaited(_run(upload));
    return true;
  }

  void retry(String messageId) {
    final u = state.where((u) => u.messageId == messageId).firstOrNull;
    if (u == null || u.error == null) return;
    _replace(u.copyWith(progress: 0, clearError: true));
    unawaited(_run(u));
  }

  void cancel(String messageId) => state = [
    for (final u in state)
      if (u.messageId != messageId) u,
  ];

  void _replace(OutgoingUpload next) => state = [
    for (final u in state)
      if (u.messageId == next.messageId) next else u,
  ];

  OutgoingUpload? _current(String id) =>
      state.where((u) => u.messageId == id).firstOrNull;

  Future<void> _run(OutgoingUpload u) async {
    final media = ref.read(mediaRepositoryProvider);
    final img = u.image;
    final voice = u.voice;
    final doc = u.document;
    final bytes = img?.bytes ?? voice?.bytes ?? doc!.bytes;
    final mime = img?.mime ?? doc?.mime ?? MediaPolicy.voiceMime;
    try {
      final ticket = await media.requestUpload(
        conversationId: conversationId,
        messageId: u.messageId,
        fileName: img?.fileName ?? doc?.name ?? MediaPolicy.voiceFileName,
        contentType: mime,
        size: bytes.length,
      );
      var lastShown = 0.0;
      await media.upload(
        ticket,
        bytes,
        contentType: mime,
        onProgress: (p) {
          final cur = _current(u.messageId);
          // Throttle state updates to whole-percent steps.
          if (cur != null && p - lastShown >= 0.02) {
            lastShown = p;
            _replace(cur.copyWith(progress: p));
          }
        },
      );
      final messages = ref.read(messageRepositoryProvider);
      final Future<void> commit;
      if (img != null) {
        ref.read(localMediaProvider.notifier).put(ticket.path, img.bytes);
        // Also on disk, so my own photos need no download after a restart.
        ref.read(mediaDiskCacheProvider).write(ticket.path, img.bytes).ignore();
        commit = messages.sendImage(
          conversationId: conversationId,
          senderId: ref.read(currentUidProvider),
          messageId: u.messageId,
          attachment: Attachment(
            storagePath: ticket.path,
            mime: img.mime,
            size: img.bytes.length,
            width: img.width,
            height: img.height,
          ),
          caption: u.caption,
          replyTo: u.replyTo,
        );
      } else if (doc != null) {
        commit = messages.sendFile(
          conversationId: conversationId,
          senderId: ref.read(currentUidProvider),
          messageId: u.messageId,
          attachment: Attachment(
            storagePath: ticket.path,
            mime: doc.mime,
            size: doc.bytes.length,
            name: doc.name,
          ),
          replyTo: u.replyTo,
        );
      } else {
        commit = messages.sendVoice(
          conversationId: conversationId,
          senderId: ref.read(currentUidProvider),
          messageId: u.messageId,
          attachment: Attachment(
            storagePath: ticket.path,
            mime: mime,
            size: bytes.length,
            durationMs: voice!.duration.inMilliseconds,
            waveform: voice.waveform,
          ),
          replyTo: u.replyTo,
        );
      }
      // The local write shows the real message at once; drop the placeholder.
      cancel(u.messageId);
      final notify = ref.read(notifyClientProvider);
      unawaited(
        commit
            .then(
              (_) => notify.notify(
                conversationId: conversationId,
                messageId: u.messageId,
              ),
            )
            .catchError((Object _) => false),
      );
    } catch (e) {
      final cur = _current(u.messageId);
      if (cur != null) _replace(cur.copyWith(error: AppFailure.from(e)));
    }
  }
}

final outgoingUploadsProvider =
    NotifierProvider.family<OutgoingUploads, List<OutgoingUpload>, String>(
      OutgoingUploads.new,
    );
