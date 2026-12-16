import 'package:chat/features/auth/presentation/auth_providers.dart';
import 'package:chat/features/chat/domain/message.dart';
import 'package:chat/features/chat/presentation/forward_sheet.dart';
import 'package:chat/features/chat/presentation/message_bubble.dart';
import 'package:chat/features/conversations/domain/conversation.dart';
import 'package:chat/features/conversations/presentation/conversation_providers.dart';
import 'package:chat/features/profile/domain/profile.dart';
import 'package:chat/features/profile/presentation/profile_providers.dart';
import 'package:chat/features/safety/presentation/safety_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

ConversationListItem direct(String other) => ConversationListItem(
  conversation: Conversation(
    id: 'd_$other',
    type: ConversationType.direct,
    memberIds: ['me', other],
    typingKey: 'k',
  ),
);

ConversationListItem group(String id, {Audience send = Audience.all}) =>
    ConversationListItem(
      conversation: Conversation(
        id: id,
        type: ConversationType.group,
        name: 'Group $id',
        memberIds: const ['me', 'x'],
        typingKey: 'k',
        permissions: GroupPermissions(send: send),
      ),
      state: MemberState(conversationId: id, uid: 'me', role: 'member'),
    );

void main() {
  Future<Future<List<String>?> Function()> open(
    WidgetTester tester,
    List<ConversationListItem> items, {
    Set<String> blocked = const {},
  }) async {
    List<String>? result;
    var done = false;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUidProvider.overrideWithValue('me'),
          blockedUidsProvider.overrideWith((ref) => Stream.value(blocked)),
          conversationListProvider.overrideWithValue(AsyncData(items)),
          profileProvider.overrideWith(
            (ref, uid) => Stream.value(
              Profile(uid: uid, displayName: 'User $uid', username: uid),
            ),
          ),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  result = await pickForwardTargets(context);
                  done = true;
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    return () async {
      expect(done, isTrue);
      return result;
    };
  }

  testWidgets('lists only chats I can post in and returns the picked ones', (
    tester,
  ) async {
    final result = await open(
      tester,
      [
        direct('bob'),
        direct('eve'),
        group('g1'),
        group('g2', send: Audience.admins),
      ],
      blocked: {'eve'},
    );
    await tester.pump();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('User bob'), findsOneWidget);
    expect(find.text('Group g1'), findsOneWidget);
    expect(find.text('User eve'), findsNothing);
    expect(find.text('Group g2'), findsNothing);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('forwardSend')))
          .onPressed,
      isNull,
    );

    await tester.tap(find.byKey(const Key('forwardTarget_g1')));
    await tester.tap(find.byKey(const Key('forwardTarget_d_bob')));
    await tester.pump();
    expect(find.text('Send to 2'), findsOneWidget);
    await tester.tap(find.byKey(const Key('forwardSend')));
    await tester.pumpAndSettle();
    expect(await result(), ['g1', 'd_bob']);
  });

  testWidgets('stops at five chats', (tester) async {
    await open(tester, [for (var i = 0; i < 7; i++) group('g$i')]);
    await tester.pump();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    for (var i = 0; i < 5; i++) {
      await tester.tap(find.byKey(Key('forwardTarget_g$i')));
    }
    await tester.pump();
    expect(find.text('You can pick up to 5 chats.'), findsOneWidget);
    expect(
      tester
          .widget<CheckboxListTile>(find.byKey(const Key('forwardTarget_g0')))
          .enabled,
      isTrue,
    );
    await tester.scrollUntilVisible(
      find.byKey(const Key('forwardTarget_g5')),
      100,
    );
    expect(
      tester
          .widget<CheckboxListTile>(find.byKey(const Key('forwardTarget_g5')))
          .enabled,
      isFalse,
    );
    expect(find.text('Send to 5'), findsOneWidget);
  });

  testWidgets('a forwarded message is labelled, unless deleted', (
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
                  text: 'news',
                  forwarded: true,
                  createdAt: DateTime(2026),
                ),
                mine: false,
              ),
              MessageBubble(
                message: Message(
                  id: '2',
                  senderId: 'u',
                  type: MessageType.text,
                  text: 'mine',
                  createdAt: DateTime(2026),
                ),
                mine: false,
              ),
              MessageBubble(
                message: Message(
                  id: '3',
                  senderId: 'u',
                  type: MessageType.text,
                  forwarded: true,
                  deletedForEveryone: true,
                  createdAt: DateTime(2026),
                ),
                mine: false,
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.text('Forwarded'), findsOneWidget);
  });
}
