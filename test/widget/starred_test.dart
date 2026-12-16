import 'package:chat/features/auth/presentation/auth_providers.dart';
import 'package:chat/features/chat/domain/message.dart';
import 'package:chat/features/chat/domain/starred.dart';
import 'package:chat/features/chat/presentation/chat_providers.dart';
import 'package:chat/features/chat/presentation/message_bubble.dart';
import 'package:chat/features/chat/presentation/starred_screen.dart';
import 'package:chat/features/conversations/domain/conversation.dart';
import 'package:chat/features/conversations/presentation/conversation_providers.dart';
import 'package:chat/features/profile/domain/profile.dart';
import 'package:chat/features/profile/presentation/profile_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../unit/starred_test.dart' show FakeStars;

void main() {
  final at = DateTime(2026, 1, 1, 9);

  testWidgets('a starred bubble shows a star; deleted ones do not', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              MessageBubble(
                message: Message(
                  id: '1',
                  senderId: 'u',
                  type: MessageType.text,
                  text: 'keep',
                  createdAt: at,
                ),
                mine: false,
                starred: true,
              ),
              MessageBubble(
                message: Message(
                  id: '2',
                  senderId: 'u',
                  type: MessageType.text,
                  text: 'plain',
                  createdAt: at,
                ),
                mine: false,
              ),
              MessageBubble(
                message: Message(
                  id: '3',
                  senderId: 'u',
                  type: MessageType.text,
                  deletedForEveryone: true,
                  createdAt: at,
                ),
                mine: false,
                starred: true,
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.byKey(const Key('starredIcon')), findsOneWidget);
    expect(find.bySemanticsLabel('Starred'), findsOneWidget);
  });

  Future<FakeStars> pumpList(
    WidgetTester tester,
    List<StarredRef> stars,
    Map<String, Message?> messages,
  ) async {
    final repo = FakeStars();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUidProvider.overrideWithValue('me'),
          starRepositoryProvider.overrideWithValue(repo),
          myStarsProvider.overrideWith((ref) => Stream.value(stars)),
          messageProvider.overrideWith(
            (ref, key) => Stream.value(messages[key.messageId]),
          ),
          conversationProvider.overrideWith(
            (ref, id) => Stream.value(
              Conversation(
                id: id,
                type: ConversationType.group,
                name: 'Team',
                memberIds: const ['me', 'u'],
                typingKey: 'k',
              ),
            ),
          ),
          profileProvider.overrideWith(
            (ref, uid) => Stream.value(
              Profile(uid: uid, displayName: 'Sara', username: uid),
            ),
          ),
        ],
        child: const MaterialApp(home: StarredScreen()),
      ),
    );
    await tester.pumpAndSettle();
    return repo;
  }

  testWidgets('lists starred messages with sender and chat, and unstars', (
    tester,
  ) async {
    final repo = await pumpList(
      tester,
      const [
        StarredRef(conversationId: 'g1', messageId: 'm1'),
        StarredRef(conversationId: 'g1', messageId: 'gone'),
      ],
      {
        'm1': Message(
          id: 'm1',
          senderId: 'u',
          type: MessageType.text,
          text: 'Wifi password is on the fridge',
          createdAt: at,
        ),
        'gone': null,
      },
    );
    expect(find.text('Sara › Team'), findsOneWidget);
    expect(find.text('Wifi password is on the fridge'), findsOneWidget);
    expect(find.text('This message is no longer available.'), findsOneWidget);
    await tester.tap(find.byKey(const Key('unstar_gone')));
    await tester.pump();
    expect(repo.calls, ['unstar me g1_gone']);
  });

  testWidgets('says how to star when there is nothing yet', (tester) async {
    await pumpList(tester, const [], const {});
    expect(find.byKey(const Key('starredEmpty')), findsOneWidget);
  });
}
