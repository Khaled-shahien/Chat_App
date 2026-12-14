import 'package:chat/features/auth/presentation/auth_providers.dart';
import 'package:chat/features/chat/domain/message.dart';
import 'package:chat/features/chat/presentation/message_info_sheet.dart';
import 'package:chat/features/conversations/domain/conversation.dart';
import 'package:chat/features/conversations/presentation/conversation_providers.dart';
import 'package:chat/features/media/presentation/media_providers.dart';
import 'package:chat/features/profile/domain/profile.dart';
import 'package:chat/features/profile/presentation/profile_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final t0 = DateTime.utc(2026, 12, 14, 10);

void main() {
  testWidgets('lists who read, who got it, and who is still waiting', (
    tester,
  ) async {
    final members = [
      MemberState(
        conversationId: 'g',
        uid: 'me',
        role: 'owner',
        lastReadAt: t0,
      ),
      MemberState(
        conversationId: 'g',
        uid: 'sara',
        role: 'member',
        lastReadAt: t0.add(const Duration(minutes: 1)),
      ),
      MemberState(
        conversationId: 'g',
        uid: 'omar',
        role: 'member',
        lastDeliveredAt: t0.add(const Duration(seconds: 5)),
      ),
      const MemberState(conversationId: 'g', uid: 'lina', role: 'member'),
    ];
    const names = {'sara': 'Sara', 'omar': 'Omar', 'lina': 'Lina'};
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUidProvider.overrideWithValue('me'),
          conversationMembersProvider.overrideWith(
            (ref, id) => Stream.value(members),
          ),
          profileProvider.overrideWith(
            (ref, uid) => Stream.value(
              Profile(uid: uid, displayName: names[uid] ?? uid, username: uid),
            ),
          ),
          signedUrlProvider.overrideWith(
            (ref, p) async => 'https://example.invalid/$p',
          ),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: MessageInfoSheet(
              conversationId: 'g',
              message: Message(
                id: 'm',
                senderId: 'me',
                type: MessageType.text,
                createdAt: t0,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('info_read_sara')), findsOneWidget);
    expect(find.byKey(const Key('info_delivered_omar')), findsOneWidget);
    expect(find.byKey(const Key('info_waiting_lina')), findsOneWidget);
    expect(find.byKey(const Key('info_read_me')), findsNothing);
    expect(find.text('Sara'), findsOneWidget);
  });
}
