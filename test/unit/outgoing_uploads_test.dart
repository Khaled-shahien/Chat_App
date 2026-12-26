import 'dart:async';
import 'dart:typed_data';

import 'package:chat/core/failure.dart';
import 'package:chat/core/firebase_providers.dart';
import 'package:chat/features/auth/presentation/auth_providers.dart';
import 'package:chat/features/chat/data/notify_client.dart';
import 'package:chat/features/chat/domain/message.dart';
import 'package:chat/features/chat/domain/message_repository.dart';
import 'package:chat/features/chat/presentation/chat_providers.dart';
import 'package:chat/features/chat/presentation/outgoing_uploads.dart';
import 'package:chat/features/media/domain/media_repository.dart';
import 'package:chat/features/media/presentation/media_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/texts.dart';

class FakeMedia implements MediaRepository {
  final log = <String>[];
  int failUploads = 0;

  @override
  Future<UploadTicket> requestUpload({
    required String conversationId,
    required String messageId,
    required String fileName,
    required String contentType,
    required int size,
  }) async {
    log.add('ticket:$messageId:$contentType:$size');
    return UploadTicket(
      path: '$conversationId/$messageId/$fileName',
      uploadUrl: 'https://upload',
    );
  }

  @override
  Future<void> upload(
    UploadTicket ticket,
    Uint8List bytes, {
    required String contentType,
    void Function(double)? onProgress,
  }) async {
    if (failUploads > 0) {
      failUploads--;
      throw MediaFailure.fromStatus(500);
    }
    onProgress?.call(0.5);
    onProgress?.call(1);
    log.add('upload:${ticket.path}');
  }

  @override
  Future<void> delete(String storagePath) async => deleted.add(storagePath);

  @override
  Future<List<String>> forwardFiles({
    required String fromConversationId,
    required String fromMessageId,
    required String toConversationId,
    required String toMessageId,
  }) => throw UnimplementedError();

  final deleted = <String>[];

  @override
  Future<SignedUrl> downloadUrl(String storagePath) =>
      throw UnimplementedError();
}

class FakeMessages implements MessageRepository {
  final images = <({String id, Attachment a, String? caption})>[];
  final voices = <({String id, Attachment a, ReplyRef? replyTo})>[];

  final files = <({String id, Attachment a})>[];

  @override
  Future<void> sendFile({
    required String conversationId,
    required String senderId,
    required String messageId,
    required Attachment attachment,
    ReplyRef? replyTo,
  }) async => files.add((id: messageId, a: attachment));

  final locations = <({String id, SharedLocation l})>[];

  @override
  Future<void> sendLocation({
    required String conversationId,
    required String senderId,
    required String messageId,
    required SharedLocation location,
    ReplyRef? replyTo,
  }) async => locations.add((id: messageId, l: location));

  final reactions = <({String cid, String id, String uid, String? emoji})>[];
  Object? reactError;

  @override
  Future<void> setReaction({
    required String conversationId,
    required String messageId,
    required String uid,
    required String? emoji,
  }) async {
    if (reactError != null) throw reactError!;
    reactions.add((cid: conversationId, id: messageId, uid: uid, emoji: emoji));
  }

  final edits = <({String cid, String id, String text, bool wasLast})>[];
  Object? editError;

  @override
  Future<void> editText({
    required String conversationId,
    required String messageId,
    required String text,
    required bool wasLast,
  }) async {
    if (editError != null) throw editError!;
    edits.add((
      cid: conversationId,
      id: messageId,
      text: text,
      wasLast: wasLast,
    ));
  }

  final deletes = <({String cid, String id, bool wasLast})>[];

  @override
  Future<void> deleteForEveryone({
    required String conversationId,
    required String messageId,
    required bool wasLast,
  }) async =>
      deletes.add((cid: conversationId, id: messageId, wasLast: wasLast));

  @override
  Future<void> forward({
    required String conversationId,
    required String senderId,
    required String messageId,
    required Message source,
    required List<Attachment> attachments,
  }) => throw UnimplementedError();

  @override
  Future<void> sendVoice({
    required String conversationId,
    required String senderId,
    required String messageId,
    required Attachment attachment,
    ReplyRef? replyTo,
  }) async => voices.add((id: messageId, a: attachment, replyTo: replyTo));

  @override
  Future<void> sendImage({
    required String conversationId,
    required String senderId,
    required String messageId,
    required Attachment attachment,
    String? caption,
    ReplyRef? replyTo,
  }) async => images.add((id: messageId, a: attachment, caption: caption));

  @override
  Future<void> sendText({
    required String conversationId,
    required String senderId,
    required String messageId,
    required String text,
    ReplyRef? replyTo,
    List<String> mentions = const [],
  }) => throw UnimplementedError();

  @override
  Stream<List<Message>> watchLatest(
    String conversationId, {
    required int limit,
  }) => const Stream.empty();

  @override
  Stream<Message?> watchMessage(String conversationId, String messageId) =>
      const Stream.empty();

  @override
  Future<List<Message>> search(String conversationId, String token) =>
      throw UnimplementedError();

  @override
  Future<int> indexMine(
    String conversationId,
    String uid, {
    int scanLimit = 500,
  }) => throw UnimplementedError();
}

class FakeNotify extends NotifyClient {
  FakeNotify() : super(idToken: () async => 't');
  final calls = <String>[];

  @override
  Future<bool> notify({
    required String conversationId,
    required String messageId,
  }) async {
    calls.add(messageId);
    return true;
  }
}

PickedImage img(int size, {String name = 'a.jpg'}) => PickedImage(
  bytes: Uint8List(size),
  fileName: name,
  mime: 'image/jpeg',
  width: 800,
  height: 600,
);

Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 10));

void main() {
  late FakeMedia media;
  late FakeMessages messages;
  late FakeNotify notify;
  late ProviderContainer c;
  var ids = 0;

  setUp(() {
    media = FakeMedia();
    messages = FakeMessages();
    notify = FakeNotify();
    ids = 0;
    c = ProviderContainer(
      overrides: [
        mediaRepositoryProvider.overrideWithValue(media),
        messageRepositoryProvider.overrideWithValue(messages),
        notifyClientProvider.overrideWithValue(notify),
        currentUidProvider.overrideWithValue('me'),
        idGeneratorProvider.overrideWithValue(() => 'msg${++ids}abcdef'),
      ],
    );
  });
  tearDown(() => c.dispose());

  OutgoingUploads q() => c.read(outgoingUploadsProvider('c1').notifier);

  test('uploads first, then writes the message, then notifies', () async {
    q().enqueue([img(100)], caption: 'beach');
    expect(c.read(outgoingUploadsProvider('c1')), hasLength(1));
    await settle();

    expect(media.log, [
      'ticket:msg1abcdef:image/jpeg:100',
      'upload:c1/msg1abcdef/a.jpg',
    ]);
    final sent = messages.images.single;
    expect(sent.a.storagePath, 'c1/msg1abcdef/a.jpg');
    expect((sent.a.width, sent.a.height, sent.a.size), (800, 600, 100));
    expect(sent.caption, 'beach');
    expect(notify.calls, ['msg1abcdef']);
    expect(
      c.read(outgoingUploadsProvider('c1')),
      isEmpty,
      reason: 'placeholder replaced by message',
    );
    expect(c.read(localMediaProvider).keys, [
      'c1/msg1abcdef/a.jpg',
    ], reason: 'sender sees own bytes');
  });

  test('a failed upload stays with an error and can be retried', () async {
    media.failUploads = 1;
    q().enqueue([img(10)]);
    await settle();
    final failed = c.read(outgoingUploadsProvider('c1')).single;
    expect(failed.error, isA<MediaFailure>());
    expect(messages.images, isEmpty, reason: 'no message without stored bytes');

    q().retry(failed.messageId);
    await settle();
    expect(
      messages.images.single.id,
      failed.messageId,
      reason: 'retry keeps the same id',
    );
    expect(c.read(outgoingUploadsProvider('c1')), isEmpty);
  });

  test(
    'caption goes on the first image only; oversize images are rejected',
    () async {
      final rejected = q().enqueue([
        img(10),
        img(MediaPolicy.maxImageBytes + 1),
        img(20),
      ], caption: 'hi');
      expect(rejected, 1);
      await settle();
      expect(messages.images.map((m) => m.caption), ['hi', null]);
    },
  );

  test(
    'voice note uploads as m4a and is sent with its length and waveform',
    () async {
      const reply = ReplyRef(messageId: 'm0', senderId: 'u2', preview: 'hey');
      final ok = q().enqueueVoice(
        PickedVoice(
          bytes: Uint8List(300),
          duration: const Duration(milliseconds: 4200),
          waveform: const [10, 90],
        ),
        replyTo: reply,
      );
      expect(ok, isTrue);
      await settle();
      expect(media.log, [
        'ticket:msg1abcdef:audio/mp4:300',
        'upload:c1/msg1abcdef/voice.m4a',
      ]);
      final v = messages.voices.single;
      expect((v.a.mime, v.a.size, v.a.durationMs), ('audio/mp4', 300, 4200));
      expect(v.a.waveform, [10, 90]);
      expect(v.replyTo?.messageId, 'm0');
      expect(messages.images, isEmpty);
      expect(notify.calls, ['msg1abcdef']);
      expect(c.read(outgoingUploadsProvider('c1')), isEmpty);
    },
  );

  test(
    'document uploads with its type and name and is sent as a file message',
    () async {
      final ok = q().enqueueDocument(
        PickedDocument(
          bytes: Uint8List(2048),
          name: 'Q3 report.pdf',
          mime: 'application/pdf',
        ),
      );
      expect(ok, isTrue);
      await settle();
      expect(media.log, [
        'ticket:msg1abcdef:application/pdf:2048',
        'upload:c1/msg1abcdef/Q3 report.pdf',
      ]);
      final f = messages.files.single;
      expect(
        (f.a.mime, f.a.size, f.a.name),
        ('application/pdf', 2048, 'Q3 report.pdf'),
      );
      expect(f.a.isDocument, isTrue);
      expect(messages.images, isEmpty);
      expect(notify.calls, ['msg1abcdef']);
    },
  );

  test('oversize document is refused before upload', () async {
    final ok = q().enqueueDocument(
      PickedDocument(
        bytes: Uint8List(MediaPolicy.maxDocumentBytes + 1),
        name: 'big.zip',
        mime: 'application/zip',
      ),
    );
    expect(ok, isFalse);
    await settle();
    expect(media.log, isEmpty);
  });

  test('oversize voice note is refused before upload', () async {
    final ok = q().enqueueVoice(
      PickedVoice(
        bytes: Uint8List(MediaPolicy.maxVoiceBytes + 1),
        duration: const Duration(seconds: 5),
      ),
    );
    expect(ok, isFalse);
    await settle();
    expect(media.log, isEmpty);
  });

  test('discarding a failed upload removes it', () async {
    media.failUploads = 1;
    q().enqueue([img(10)]);
    await settle();
    q().cancel(c.read(outgoingUploadsProvider('c1')).single.messageId);
    expect(c.read(outgoingUploadsProvider('c1')), isEmpty);
  });

  group('MediaPolicy', () {
    test('accepts the bucket image types only', () {
      expect(MediaPolicy.imageMimeFor('IMG_1.JPG'), 'image/jpeg');
      expect(MediaPolicy.imageMimeFor('x.webp'), 'image/webp');
      expect(MediaPolicy.imageMimeFor('x.bmp'), isNull);
      expect(MediaPolicy.imageMimeFor('noext'), isNull);
    });

    test('previews and aspect ratio', () {
      expect(MediaPolicy.previewFor(null), '📷 Photo');
      expect(MediaPolicy.previewFor('  sunset\n'), '📷 sunset');
      expect(
        const Attachment(
          storagePath: 'p',
          mime: 'image/png',
          size: 1,
          width: 4000,
          height: 500,
        ).aspectRatio,
        2.0,
      );
      expect(
        const Attachment(
          storagePath: 'p',
          mime: 'image/png',
          size: 1,
        ).aspectRatio,
        4 / 3,
      );
    });

    test('attachment map round trip omits unknown fields', () {
      const a = Attachment(
        storagePath: 'c/m/a.jpg',
        mime: 'image/jpeg',
        size: 5,
        width: 2,
        height: 1,
      );
      expect(a.toMap(), {
        'storagePath': 'c/m/a.jpg',
        'mime': 'image/jpeg',
        'size': 5,
        'width': 2,
        'height': 1,
      });
      expect(Attachment.fromMap(a.toMap()).width, 2);
    });
  });

  test('upload failures map to friendly text', () {
    expect(en.failure(MediaFailure.fromStatus(413)), 'That file is too large.');
    expect(
      en.failure(MediaFailure.fromStatus(429)),
      contains('Too many uploads'),
    );
  });
}
