import 'dart:async';

import 'package:chat/core/failure.dart';
import 'package:chat/core/firebase_providers.dart';
import 'package:chat/features/auth/presentation/auth_providers.dart';
import 'package:chat/features/chat/data/notify_client.dart';
import 'package:chat/features/chat/domain/message.dart';
import 'package:chat/features/chat/domain/message_repository.dart';
import 'package:chat/features/chat/presentation/chat_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeMessages implements MessageRepository {
  final sent = <({String cid, String id, String text})>[];
  final commit = Completer<void>();

  @override
  Future<void> sendText({required String conversationId, required String senderId, required String messageId, required String text, ReplyRef? replyTo}) {
    sent.add((cid: conversationId, id: messageId, text: text));
    return commit.future;
  }

  @override
  Future<void> sendImage({required String conversationId, required String senderId, required String messageId, required Attachment attachment, String? caption, ReplyRef? replyTo}) =>
      throw UnimplementedError();

  @override
  Future<void> sendFile({required String conversationId, required String senderId, required String messageId, required Attachment attachment, ReplyRef? replyTo}) =>
      throw UnimplementedError();

  final locations = <({String id, SharedLocation l})>[];

  @override
  Future<void> sendLocation({required String conversationId, required String senderId, required String messageId, required SharedLocation location, ReplyRef? replyTo}) async =>
      locations.add((id: messageId, l: location));

  @override
  Future<void> sendVoice({required String conversationId, required String senderId, required String messageId, required Attachment attachment, ReplyRef? replyTo}) =>
      throw UnimplementedError();

  @override
  Stream<List<Message>> watchLatest(String conversationId, {required int limit}) => const Stream.empty();
}

class FakeNotify extends NotifyClient {
  FakeNotify() : super(idToken: () async => 't');
  final calls = <String>[];

  @override
  Future<bool> notify({required String conversationId, required String messageId}) async {
    calls.add('$conversationId/$messageId');
    return true;
  }
}

void main() {
  late FakeMessages messages;
  late FakeNotify notify;
  late ProviderContainer container;

  setUp(() {
    messages = FakeMessages();
    notify = FakeNotify();
    container = ProviderContainer(overrides: [
      messageRepositoryProvider.overrideWithValue(messages),
      notifyClientProvider.overrideWithValue(notify),
      currentUidProvider.overrideWithValue('me'),
      idGeneratorProvider.overrideWithValue(() => 'msg123456'),
    ]);
  });
  tearDown(() => container.dispose());

  test('a location is sent once and pushed; an invalid one is refused', () async {
    const here = SharedLocation(lat: 30.04442, lng: 31.23571, accuracy: 12);
    expect(container.read(chatSenderProvider).sendLocation('c1', here), isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(messages.locations.single, (id: 'msg123456', l: here));
    expect(notify.calls, ['c1/msg123456']);
    expect(container.read(chatSenderProvider).sendLocation('c1', const SharedLocation(lat: 99, lng: 0)), isFalse);
    expect(messages.locations, hasLength(1));
  });

  test('empty text is not sent', () {
    expect(container.read(chatSenderProvider).sendText('c1', '   '), isFalse);
    expect(messages.sent, isEmpty);
  });

  test('sends trimmed text immediately and notifies only after the server commit', () async {
    expect(container.read(chatSenderProvider).sendText('c1', '  hi  '), isTrue);
    expect(messages.sent.single, (cid: 'c1', id: 'msg123456', text: 'hi'));
    await Future<void>.delayed(Duration.zero);
    expect(notify.calls, isEmpty, reason: 'must not push before the message exists');
    messages.commit.complete();
    await Future<void>.delayed(Duration.zero);
    expect(notify.calls, ['c1/msg123456']);
  });

  test('a failed commit does not trigger a push or throw', () async {
    container.read(chatSenderProvider).sendText('c1', 'hi');
    messages.commit.completeError(Exception('offline'));
    await Future<void>.delayed(Duration.zero);
    expect(notify.calls, isEmpty);
  });

  test('a server rejection (block) calls onRejected; an offline error does not', () async {
    var rejected = 0;
    container.read(chatSenderProvider).sendText('c1', 'hi', onRejected: () => rejected++);
    messages.commit.completeError(const PermissionFailure('permission-denied'));
    await Future<void>.delayed(Duration.zero);
    expect(rejected, 1);
    expect(notify.calls, isEmpty);
  });

  test('offline failure is not reported as a rejection', () async {
    var rejected = 0;
    container.read(chatSenderProvider).sendText('c1', 'hi', onRejected: () => rejected++);
    messages.commit.completeError(const NetworkFailure('unavailable'));
    await Future<void>.delayed(Duration.zero);
    expect(rejected, 0);
  });
}
