import 'dart:async';
import 'dart:typed_data';

import 'package:chat/core/failure.dart';
import 'package:chat/core/firebase_providers.dart';
import 'package:chat/features/auth/presentation/auth_providers.dart';
import 'package:chat/features/chat/data/notify_client.dart';
import 'package:chat/features/chat/domain/message.dart';
import 'package:chat/features/chat/domain/message_repository.dart';
import 'package:chat/features/chat/domain/search.dart';
import 'package:chat/features/chat/presentation/chat_providers.dart';
import 'package:chat/features/conversations/domain/conversation_repository.dart';
import 'package:chat/features/conversations/presentation/conversation_providers.dart';
import 'package:chat/features/media/domain/media_repository.dart';
import 'package:chat/features/media/presentation/media_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeMessages implements MessageRepository {
  final sent = <({String cid, String id, String text})>[];
  final commit = Completer<void>();

  @override
  Future<void> sendText({
    required String conversationId,
    required String senderId,
    required String messageId,
    required String text,
    ReplyRef? replyTo,
    List<String> mentions = const [],
  }) {
    sent.add((cid: conversationId, id: messageId, text: text));
    return commit.future;
  }

  @override
  Future<void> sendImage({
    required String conversationId,
    required String senderId,
    required String messageId,
    required Attachment attachment,
    String? caption,
    ReplyRef? replyTo,
  }) => throw UnimplementedError();

  @override
  Future<void> sendFile({
    required String conversationId,
    required String senderId,
    required String messageId,
    required Attachment attachment,
    ReplyRef? replyTo,
  }) => throw UnimplementedError();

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

  Object? deleteError;

  @override
  Future<void> deleteForEveryone({
    required String conversationId,
    required String messageId,
    required bool wasLast,
  }) async {
    if (deleteError != null) throw deleteError!;
    deletes.add((cid: conversationId, id: messageId, wasLast: wasLast));
  }

  @override
  Future<void> sendVoice({
    required String conversationId,
    required String senderId,
    required String messageId,
    required Attachment attachment,
    ReplyRef? replyTo,
  }) => throw UnimplementedError();

  final forwards =
      <({String cid, String id, Message source, List<String> paths})>[];

  /// Chats whose server refuses the forwarded message.
  final refusing = <String>{};

  @override
  Future<void> forward({
    required String conversationId,
    required String senderId,
    required String messageId,
    required Message source,
    required List<Attachment> attachments,
  }) async {
    if (refusing.contains(conversationId)) {
      throw const PermissionFailure('permission-denied');
    }
    forwards.add((
      cid: conversationId,
      id: messageId,
      source: source,
      paths: [for (final a in attachments) a.storagePath],
    ));
  }

  @override
  Stream<List<Message>> watchLatest(
    String conversationId, {
    required int limit,
  }) => const Stream.empty();

  @override
  Stream<Message?> watchMessage(String conversationId, String messageId) =>
      const Stream.empty();

  /// Messages the fake "server" holds for search, and which tokens they carry.
  final searchable = <Message>[];
  final searchedTokens = <String>[];
  final indexed = <String>[];
  Object? indexError;

  @override
  Future<List<Message>> search(String conversationId, String token) async {
    searchedTokens.add(token);
    return [
      for (final m in searchable)
        if (SearchPolicy.tokensFor(m.text).contains(token)) m,
    ];
  }

  @override
  Future<int> indexMine(
    String conversationId,
    String uid, {
    int scanLimit = 500,
  }) async {
    if (indexError != null) throw indexError!;
    indexed.add('$uid:$conversationId');
    return 1;
  }
}

class FakeNotify extends NotifyClient {
  FakeNotify() : super(idToken: () async => 't');
  final calls = <String>[];

  @override
  Future<bool> notify({
    required String conversationId,
    required String messageId,
  }) async {
    calls.add('$conversationId/$messageId');
    return true;
  }
}

class FakeMedia implements MediaRepository {
  final deleted = <String>[];

  @override
  Future<void> delete(String storagePath) async {
    if (storagePath.contains('broken')) throw Exception('storage down');
    deleted.add(storagePath);
  }

  @override
  Future<SignedUrl> downloadUrl(String storagePath) =>
      throw UnimplementedError();

  final copies = <String>[];

  @override
  Future<List<String>> forwardFiles({
    required String fromConversationId,
    required String fromMessageId,
    required String toConversationId,
    required String toMessageId,
  }) async {
    if (toConversationId.startsWith('offline')) {
      throw const NetworkFailure('down');
    }
    copies.add(
      '$fromConversationId/$fromMessageId -> $toConversationId/$toMessageId',
    );
    return [
      '$toConversationId/$toMessageId/a.jpg',
      '$toConversationId/$toMessageId/b.jpg',
    ];
  }

  @override
  Future<UploadTicket> requestUpload({
    required String conversationId,
    required String messageId,
    required String fileName,
    required String contentType,
    required int size,
  }) => throw UnimplementedError();

  @override
  Future<void> upload(
    UploadTicket ticket,
    Uint8List bytes, {
    required String contentType,
    void Function(double progress)? onProgress,
  }) => throw UnimplementedError();
}

class MemoryMarks extends SearchIndexMarks {
  final done = <String>{};
  @override
  Future<bool> isDone(String key) async => done.contains(key);
  @override
  Future<void> markDone(String key) async => done.add(key);
}

class FakeConversations implements ConversationRepository {
  final pins = <({String cid, List<String> ids})>[];
  Object? pinError;

  @override
  Future<void> setPinned(String conversationId, List<String> messageIds) async {
    if (pinError != null) throw pinError!;
    pins.add((cid: conversationId, ids: messageIds));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

void main() {
  late FakeMessages messages;
  late FakeNotify notify;
  late ProviderContainer container;
  late FakeMedia media;

  setUp(() {
    media = FakeMedia();
    messages = FakeMessages();
    notify = FakeNotify();
    container = ProviderContainer(
      overrides: [
        messageRepositoryProvider.overrideWithValue(messages),
        notifyClientProvider.overrideWithValue(notify),
        currentUidProvider.overrideWithValue('me'),
        idGeneratorProvider.overrideWithValue(() => 'msg123456'),
        mediaRepositoryProvider.overrideWithValue(media),
      ],
    );
  });
  tearDown(() => container.dispose());

  group('react', () {
    Message msg(Map<String, String> reactions) => Message(
      id: 'm1',
      senderId: 'u2',
      type: MessageType.text,
      text: 'hi',
      reactions: reactions,
    );

    test('sets, replaces and removes only my reaction', () async {
      final sender = container.read(chatSenderProvider);
      sender.react('c1', msg({}), '👍');
      sender.react('c1', msg({'me': '👍', 'u2': '😂'}), '❤️');
      sender.react('c1', msg({'me': '❤️'}), '❤️');
      await Future<void>.delayed(Duration.zero);
      expect(messages.reactions, [
        (cid: 'c1', id: 'm1', uid: 'me', emoji: '👍'),
        (cid: 'c1', id: 'm1', uid: 'me', emoji: '❤️'),
        (cid: 'c1', id: 'm1', uid: 'me', emoji: null),
      ]);
    });

    test('a refusal from the server calls onRejected', () async {
      var rejected = 0;
      messages.reactError = const PermissionFailure('permission-denied');
      container
          .read(chatSenderProvider)
          .react('c1', msg({}), '👍', onRejected: () => rejected++);
      await Future<void>.delayed(Duration.zero);
      expect(rejected, 1);
    });
  });

  group('edit', () {
    final now = DateTime(2026, 12, 14, 12);
    Message msg({
      String sender = 'me',
      Duration? age = const Duration(minutes: 5),
      bool deleted = false,
      MessageType type = MessageType.text,
    }) => Message(
      id: 'm1',
      senderId: sender,
      type: type,
      text: 'hi',
      createdAt: age == null ? null : now.subtract(age),
      deletedForEveryone: deleted,
    );

    test('only my own delivered text messages, within 15 minutes', () {
      expect(MessagePolicy.canEdit(msg(), me: 'me', now: now), isTrue);
      expect(
        MessagePolicy.canEdit(
          msg(age: const Duration(minutes: 14, seconds: 59)),
          me: 'me',
          now: now,
        ),
        isTrue,
      );
      expect(
        MessagePolicy.canEdit(
          msg(age: const Duration(minutes: 15)),
          me: 'me',
          now: now,
        ),
        isFalse,
      );
      expect(
        MessagePolicy.canEdit(
          msg(sender: 'u2'),
          me: 'me',
          now: now,
        ),
        isFalse,
      );
      expect(
        MessagePolicy.canEdit(msg(deleted: true), me: 'me', now: now),
        isFalse,
      );
      expect(
        MessagePolicy.canEdit(
          msg(type: MessageType.image),
          me: 'me',
          now: now,
        ),
        isFalse,
      );
      // Still pending (no server time yet): the rules' window would start at an unknown time.
      expect(
        MessagePolicy.canEdit(msg(age: null), me: 'me', now: now),
        isFalse,
      );
    });

    test(
      'saves trimmed new text; empty, too long or unchanged text is not saved',
      () async {
        final sender = container.read(chatSenderProvider);
        final m = msg();
        expect(sender.editText('c1', m, '  hi there  ', wasLast: true), isTrue);
        await Future<void>.delayed(Duration.zero);
        expect(messages.edits.single, (
          cid: 'c1',
          id: 'm1',
          text: 'hi there',
          wasLast: true,
        ));
        expect(sender.editText('c1', m, '   ', wasLast: false), isFalse);
        expect(sender.editText('c1', m, ' hi ', wasLast: false), isFalse);
        expect(
          sender.editText(
            'c1',
            m,
            'x' * (MessagePolicy.maxTextLength + 1),
            wasLast: false,
          ),
          isFalse,
        );
        expect(messages.edits, hasLength(1));
      },
    );

    test(
      'a refusal from the server calls onRejected; an offline error does not',
      () async {
        final sender = container.read(chatSenderProvider);
        var rejected = 0;
        messages.editError = const PermissionFailure('permission-denied');
        sender.editText(
          'c1',
          msg(),
          'late',
          wasLast: false,
          onRejected: () => rejected++,
        );
        await Future<void>.delayed(Duration.zero);
        expect(rejected, 1);
        messages.editError = const NetworkFailure('unavailable');
        sender.editText(
          'c1',
          msg(),
          'offline',
          wasLast: false,
          onRejected: () => rejected++,
        );
        await Future<void>.delayed(Duration.zero);
        expect(rejected, 1);
      },
    );
  });

  group('delete for everyone', () {
    final now = DateTime(2026, 12, 14, 12);
    Message msg({
      String sender = 'me',
      Duration age = const Duration(minutes: 5),
      bool deleted = false,
      MessageType type = MessageType.text,
    }) => Message(
      id: 'm1',
      senderId: sender,
      type: type,
      text: 'hi',
      createdAt: now.subtract(age),
      deletedForEveryone: deleted,
    );

    test('only my own, undeleted messages, within the hour', () {
      expect(
        MessagePolicy.canDeleteForEveryone(msg(), me: 'me', now: now),
        isTrue,
      );
      expect(
        MessagePolicy.canDeleteForEveryone(
          msg(age: const Duration(minutes: 59)),
          me: 'me',
          now: now,
        ),
        isTrue,
      );
      expect(
        MessagePolicy.canDeleteForEveryone(
          msg(age: const Duration(hours: 1)),
          me: 'me',
          now: now,
        ),
        isFalse,
      );
      expect(
        MessagePolicy.canDeleteForEveryone(
          msg(sender: 'u2'),
          me: 'me',
          now: now,
        ),
        isFalse,
      );
      expect(
        MessagePolicy.canDeleteForEveryone(
          msg(deleted: true),
          me: 'me',
          now: now,
        ),
        isFalse,
      );
      expect(
        MessagePolicy.canDeleteForEveryone(
          msg(type: MessageType.system),
          me: 'me',
          now: now,
        ),
        isFalse,
      );
      const pending = Message(
        id: 'p',
        senderId: 'me',
        type: MessageType.text,
        text: 'x',
      );
      expect(
        MessagePolicy.canDeleteForEveryone(pending, me: 'me', now: now),
        isTrue,
      );
    });

    test('deletes the message, then every stored file; a failed file removal is not fatal', () async {
      const m = Message(
        id: 'm1',
        senderId: 'me',
        type: MessageType.image,
        attachments: [
          Attachment(storagePath: 'c1/m1/a.jpg', mime: 'image/jpeg', size: 1),
          Attachment(
            storagePath: 'c1/m1/broken.jpg',
            mime: 'image/jpeg',
            size: 1,
          ),
          Attachment(storagePath: 'c1/m1/b.jpg', mime: 'image/jpeg', size: 1),
        ],
      );
      await container
          .read(chatSenderProvider)
          .deleteForEveryone('c1', m, wasLast: true);
      expect(messages.deletes.single, (cid: 'c1', id: 'm1', wasLast: true));
      expect(media.deleted, ['c1/m1/a.jpg', 'c1/m1/b.jpg']);
    });

    test('a refused delete throws and leaves the files alone', () async {
      messages.deleteError = const PermissionFailure('permission-denied');
      const m = Message(
        id: 'm1',
        senderId: 'me',
        type: MessageType.image,
        attachments: [
          Attachment(storagePath: 'c1/m1/a.jpg', mime: 'image/jpeg', size: 1),
        ],
      );
      await expectLater(
        container
            .read(chatSenderProvider)
            .deleteForEveryone('c1', m, wasLast: false),
        throwsA(isA<PermissionFailure>()),
      );
      expect(media.deleted, isEmpty);
    });
  });

  test(
    'a location is sent once and pushed; an invalid one is refused',
    () async {
      const here = SharedLocation(lat: 30.04442, lng: 31.23571, accuracy: 12);
      expect(
        container.read(chatSenderProvider).sendLocation('c1', here),
        isTrue,
      );
      await Future<void>.delayed(Duration.zero);
      expect(messages.locations.single, (id: 'msg123456', l: here));
      expect(notify.calls, ['c1/msg123456']);
      expect(
        container
            .read(chatSenderProvider)
            .sendLocation('c1', const SharedLocation(lat: 99, lng: 0)),
        isFalse,
      );
      expect(messages.locations, hasLength(1));
    },
  );

  test('empty text is not sent', () {
    expect(container.read(chatSenderProvider).sendText('c1', '   '), isFalse);
    expect(messages.sent, isEmpty);
  });

  test(
    'sends trimmed text immediately and notifies only after the server commit',
    () async {
      expect(
        container.read(chatSenderProvider).sendText('c1', '  hi  '),
        isTrue,
      );
      expect(messages.sent.single, (cid: 'c1', id: 'msg123456', text: 'hi'));
      await Future<void>.delayed(Duration.zero);
      expect(
        notify.calls,
        isEmpty,
        reason: 'must not push before the message exists',
      );
      messages.commit.complete();
      await Future<void>.delayed(Duration.zero);
      expect(notify.calls, ['c1/msg123456']);
    },
  );

  test('a failed commit does not trigger a push or throw', () async {
    container.read(chatSenderProvider).sendText('c1', 'hi');
    messages.commit.completeError(Exception('offline'));
    await Future<void>.delayed(Duration.zero);
    expect(notify.calls, isEmpty);
  });

  test(
    'a server rejection (block) calls onRejected; an offline error does not',
    () async {
      var rejected = 0;
      container
          .read(chatSenderProvider)
          .sendText('c1', 'hi', onRejected: () => rejected++);
      messages.commit.completeError(
        const PermissionFailure('permission-denied'),
      );
      await Future<void>.delayed(Duration.zero);
      expect(rejected, 1);
      expect(notify.calls, isEmpty);
    },
  );

  test('offline failure is not reported as a rejection', () async {
    var rejected = 0;
    container
        .read(chatSenderProvider)
        .sendText('c1', 'hi', onRejected: () => rejected++);
    messages.commit.completeError(const NetworkFailure('unavailable'));
    await Future<void>.delayed(Duration.zero);
    expect(rejected, 0);
  });

  group('forward', () {
    late ProviderContainer c;
    setUp(() {
      var n = 0;
      c = ProviderContainer(
        overrides: [
          messageRepositoryProvider.overrideWithValue(messages),
          notifyClientProvider.overrideWithValue(notify),
          currentUidProvider.overrideWithValue('me'),
          idGeneratorProvider.overrideWithValue(() => 'fwd${++n}xxxxx'),
          mediaRepositoryProvider.overrideWithValue(media),
        ],
      );
    });
    tearDown(() => c.dispose());

    const text = Message(
      id: 'm1',
      senderId: 'u2',
      type: MessageType.text,
      text: 'hi',
      createdAt: null,
    );
    final photo = Message(
      id: 'm2',
      senderId: 'u2',
      type: MessageType.image,
      text: 'look',
      createdAt: DateTime(2026),
      attachments: const [
        Attachment(storagePath: 'c1/m2/a.jpg', mime: 'image/jpeg', size: 10),
        Attachment(storagePath: 'c1/m2/b.jpg', mime: 'image/jpeg', size: 20),
      ],
    );

    test(
      'writes one copy per chat, with a new id, and notifies each',
      () async {
        final failed = await c.read(chatSenderProvider).forward('c1', text, [
          'c2',
          'g3',
        ]);
        await Future<void>.delayed(Duration.zero);
        expect(failed, 0);
        expect(messages.forwards.map((f) => (f.cid, f.id)), [
          ('c2', 'fwd1xxxxx'),
          ('g3', 'fwd2xxxxx'),
        ]);
        expect(media.copies, isEmpty);
        expect(notify.calls, ['c2/fwd1xxxxx', 'g3/fwd2xxxxx']);
      },
    );

    test(
      'copies files into each chat first and points the copy at them',
      () async {
        final failed = await c.read(chatSenderProvider).forward('c1', photo, [
          'c2',
        ]);
        await Future<void>.delayed(Duration.zero);
        expect(failed, 0);
        expect(media.copies, ['c1/m2 -> c2/fwd1xxxxx']);
        expect(messages.forwards.single.paths, [
          'c2/fwd1xxxxx/a.jpg',
          'c2/fwd1xxxxx/b.jpg',
        ]);
      },
    );

    test(
      'a chat whose files could not be copied is skipped and counted',
      () async {
        final failed = await c.read(chatSenderProvider).forward('c1', photo, [
          'offline1',
          'c2',
        ]);
        expect(failed, 1);
        expect(messages.forwards.map((f) => f.cid), ['c2']);
      },
    );

    test(
      'at most five chats; nothing for messages that cannot be forwarded',
      () async {
        await c.read(chatSenderProvider).forward('c1', text, [
          'a',
          'b',
          'c',
          'd',
          'e',
          'f',
          'g',
        ]);
        expect(messages.forwards.length, 5);
        messages.forwards.clear();
        const gone = Message(
          id: 'm3',
          senderId: 'u2',
          type: MessageType.text,
          deletedForEveryone: true,
        );
        expect(await c.read(chatSenderProvider).forward('c1', gone, ['c2']), 1);
        expect(messages.forwards, isEmpty);
      },
    );

    test('a refused write is reported', () async {
      messages.refusing.add('blocked');
      var rejected = 0;
      await c.read(chatSenderProvider).forward('c1', text, [
        'blocked',
        'c2',
      ], onRejected: () => rejected++);
      await Future<void>.delayed(Duration.zero);
      expect(rejected, 1);
      expect(messages.forwards.map((f) => f.cid), ['c2']);
    });
  });

  group('pins', () {
    late FakeConversations convs;
    late ProviderContainer c;
    setUp(() {
      convs = FakeConversations();
      c = ProviderContainer(
        overrides: [conversationRepositoryProvider.overrideWithValue(convs)],
      );
    });
    tearDown(() => c.dispose());

    test('pins newest first, drops the oldest when full, and unpins', () async {
      final sender = c.read(chatSenderProvider);
      sender.setPinned('c1', const [], 'a', pinned: true);
      sender.setPinned('c1', const ['c', 'b', 'a'], 'd', pinned: true);
      sender.setPinned('c1', const ['b', 'a'], 'a', pinned: true);
      sender.setPinned('c1', const ['b', 'a'], 'b', pinned: false);
      await Future<void>.delayed(Duration.zero);
      expect(convs.pins.map((p) => p.ids), [
        ['a'],
        ['d', 'c', 'b'],
        ['a', 'b'],
        ['a'],
      ]);
    });

    test('a refused change is reported', () async {
      convs.pinError = const PermissionFailure('permission-denied');
      var rejected = 0;
      c
          .read(chatSenderProvider)
          .setPinned(
            'c1',
            const [],
            'a',
            pinned: true,
            onRejected: () => rejected++,
          );
      await Future<void>.delayed(Duration.zero);
      expect(rejected, 1);
    });
  });

  group('message search', () {
    late MemoryMarks marks;
    late ProviderContainer c;
    setUp(() {
      marks = MemoryMarks();
      c = ProviderContainer(
        overrides: [
          messageRepositoryProvider.overrideWithValue(messages),
          currentUidProvider.overrideWithValue('me'),
          searchIndexMarksProvider.overrideWithValue(marks),
        ],
      );
      messages.searchable.addAll(const [
        Message(
          id: 'a',
          senderId: 'u',
          type: MessageType.text,
          text: 'Meeting at six tomorrow',
        ),
        Message(
          id: 'b',
          senderId: 'u',
          type: MessageType.text,
          text: 'Meet me at the station',
        ),
        Message(
          id: 'c',
          senderId: 'u',
          type: MessageType.text,
          text: 'see you',
        ),
      ]);
    });
    tearDown(() => c.dispose());

    test(
      'asks for the longest word and keeps messages holding every word',
      () async {
        final r = await c.read(messageSearchProvider).search('c1', 'meet STAT');
        expect(messages.searchedTokens, ['meet']);
        expect(r.map((m) => m.id), ['b']);
        expect(
          (await c.read(messageSearchProvider).search('c1', 'mee')).map(
            (m) => m.id,
          ),
          ['a', 'b'],
        );
      },
    );

    test(
      'indexes my older messages once per chat, then remembers it',
      () async {
        final s = c.read(messageSearchProvider);
        await s.search('c1', 'meet');
        await s.search('c1', 'see');
        expect(messages.indexed, ['me:c1']);
        expect(marks.done, {'me:c1'});
      },
    );

    test('a failed index does not block search and is retried', () async {
      messages.indexError = const NetworkFailure('offline');
      final s = c.read(messageSearchProvider);
      expect((await s.search('c1', 'see')).map((m) => m.id), ['c']);
      messages.indexError = null;
      await s.search('c1', 'see');
      expect(messages.indexed, ['me:c1']);
    });

    test('nothing is asked for a query without a searchable word', () async {
      expect(
        await c.read(messageSearchProvider).search('c1', ' a ! '),
        isEmpty,
      );
      expect(messages.searchedTokens, isEmpty);
    });
  });
}
