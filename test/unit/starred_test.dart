import 'package:chat/core/failure.dart';
import 'package:chat/features/auth/presentation/auth_providers.dart';
import 'package:chat/features/chat/domain/message.dart';
import 'package:chat/features/chat/domain/starred.dart';
import 'package:chat/features/chat/presentation/chat_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeStars implements StarRepository {
  final calls = <String>[];
  Object? error;

  @override
  Future<void> star(String uid, String conversationId, String messageId) async {
    if (error != null) throw error!;
    calls.add('star $uid ${StarPolicy.docId(conversationId, messageId)}');
  }

  @override
  Future<void> unstar(
    String uid,
    String conversationId,
    String messageId,
  ) async {
    if (error != null) throw error!;
    calls.add('unstar $uid ${StarPolicy.docId(conversationId, messageId)}');
  }

  @override
  Stream<List<StarredRef>> watchAll(String uid) => const Stream.empty();

  @override
  Stream<Set<String>> watchIn(String uid, String conversationId) =>
      const Stream.empty();
}

void main() {
  test('which messages can be starred', () {
    final at = DateTime(2026);
    expect(
      StarPolicy.canStar(
        Message(
          id: 'a',
          senderId: 'u',
          type: MessageType.text,
          text: 'x',
          createdAt: at,
        ),
      ),
      isTrue,
    );
    expect(
      StarPolicy.canStar(
        const Message(
          id: 'a',
          senderId: 'u',
          type: MessageType.text,
          text: 'x',
        ),
      ),
      isFalse,
    );
    expect(
      StarPolicy.canStar(
        Message(
          id: 'a',
          senderId: 'u',
          type: MessageType.text,
          deletedForEveryone: true,
          createdAt: at,
        ),
      ),
      isFalse,
    );
    expect(
      StarPolicy.canStar(
        Message(
          id: 'a',
          senderId: 'u',
          type: MessageType.system,
          text: 'x',
          createdAt: at,
        ),
      ),
      isFalse,
    );
    expect(StarPolicy.docId('c1', 'm1'), 'c1_m1');
  });

  test('stars and unstars for me; a refusal is reported', () async {
    final stars = FakeStars();
    final c = ProviderContainer(
      overrides: [
        starRepositoryProvider.overrideWithValue(stars),
        currentUidProvider.overrideWithValue('me'),
      ],
    );
    addTearDown(c.dispose);
    final sender = c.read(chatSenderProvider);
    sender.setStarred('c1', 'm1', starred: true);
    sender.setStarred('c1', 'm1', starred: false);
    await Future<void>.delayed(Duration.zero);
    expect(stars.calls, ['star me c1_m1', 'unstar me c1_m1']);

    stars.error = const PermissionFailure('permission-denied');
    var rejected = 0;
    sender.setStarred('c1', 'm2', starred: true, onRejected: () => rejected++);
    await Future<void>.delayed(Duration.zero);
    expect(rejected, 1);
  });
}
