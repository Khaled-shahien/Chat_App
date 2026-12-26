import 'package:chat/app/router.dart';
import 'package:chat/features/auth/presentation/sign_out.dart';
import 'package:chat/features/conversations/domain/conversation.dart';
import 'package:chat/features/conversations/presentation/conversation_providers.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_chat.dart';

void main() {
  group('people I know', () {
    testWidgets('are offered for a new chat, the most recent first', (
      tester,
    ) async {
      final chat = FakeChat()
        ..addPerson('youssef', 'Youssef Hany')
        ..addPerson('layla', 'Layla')
        ..blocked.value = {'layla'};
      chat
        ..addGroup(roles: {'me': 'owner', 'sara': 'member', 'omar': 'member'})
        ..addDirect('youssef')
        ..addDirect('layla');
      await pumpChatApp(tester, chat, location: Routes.newChat);
      expect(find.text('People you know'), findsOne);
      expect(find.byKey(const Key('person_sara')), findsOne);
      // Who I write to directly comes before the members of a group.
      expect(
        tester.getTopLeft(find.byKey(const Key('person_youssef'))).dy,
        lessThan(tester.getTopLeft(find.byKey(const Key('person_sara'))).dy),
      );
      expect(find.byKey(const Key('person_me')), findsNothing);
      expect(find.byKey(const Key('person_layla')), findsNothing);

      await tester.tap(find.byKey(const Key('person_sara')));
      await settle(tester);
      expect(
        chat.conversations.value.values
            .where((c) => !c.isGroup)
            .map((c) => c.memberIds),
        contains(unorderedEquals(['me', 'sara'])),
      );
      expect(find.byKey(const Key('composer')), findsOne);
    });

    testWidgets('can be picked for a group without a search', (tester) async {
      final chat = FakeChat()..addDirect('sara');
      await pumpChatApp(tester, chat, location: Routes.newGroup);
      await tester.tap(find.byKey(const Key('pick_sara')));
      await settle(tester);
      expect(find.byType(InputChip), findsOne);
      expect(
        tester
            .widget<CheckboxListTile>(find.byKey(const Key('pick_sara')))
            .value,
        isTrue,
      );
    });

    testWidgets('someone without chats is asked to search', (tester) async {
      await pumpChatApp(tester, FakeChat(), location: Routes.newChat);
      expect(find.text('People you know'), findsNothing);
      expect(find.textContaining('type at least 2 characters'), findsOne);
    });
  });

  testWidgets('a link the app does not know opens the chat list', (
    tester,
  ) async {
    final chat = FakeChat()..addDirect('sara');
    final app = await pumpChatApp(tester, chat);
    app.read(routerProvider).go('/no-such-page/1');
    await settle(tester);
    expect(find.text('Chats'), findsOne);
    expect(find.text('Sara Ali'), findsOne);
  });

  group('chat list', () {
    testWidgets('more than fifty chats are reached by scrolling', (
      tester,
    ) async {
      final chat = FakeChat();
      for (var i = 0; i < 70; i++) {
        chat.addGroup(
          id: 'g$i',
          name: 'Group $i',
          ago: Duration(minutes: i),
        );
      }
      await pumpChatApp(tester, chat);
      expect(chat.conversationRepo.limits, [50]);
      for (var i = 0; i < 12; i++) {
        await tester.drag(find.byType(ListView), const Offset(0, -700));
        await settle(tester);
      }
      expect(chat.conversationRepo.limits, [50, 100]);
      expect(find.text('Group 69'), findsOneWidget);
    });

    testWidgets('what was written before I joined is not unread', (
      tester,
    ) async {
      final chat = FakeChat();
      final id = chat.addGroup();
      for (var i = 0; i < 5; i++) {
        chat.receive(id, 'sara', 'Old talk $i');
      }
      final joined = chat.messages.value[id]!.first.createdAt!;
      chat.members.value = {
        id: [
          MemberState(
            conversationId: id,
            uid: 'me',
            role: 'member',
            joinedAt: joined,
          ),
        ],
      };
      chat.receive(id, 'sara', 'Welcome!');
      await pumpChatApp(tester, chat);
      expect(find.bySemanticsLabel(RegExp('1 unread message')), findsOne);
    });

    testWidgets('an empty list offers the first chat', (tester) async {
      final chat = FakeChat();
      await pumpChatApp(tester, chat);
      await tester.tap(find.byKey(const Key('firstChat')));
      await settle(tester);
      expect(find.byKey(const Key('firstChat')), findsNothing);
    });

    testWidgets('chats behind a full page of archived ones are found', (
      tester,
    ) async {
      final chat = FakeChat();
      for (var i = 0; i < MyConversations.pageSize; i++) {
        chat.addGroup(
          id: 'old$i',
          name: 'Old $i',
          ago: Duration(minutes: i),
        );
      }
      chat.addGroup(
        id: 'last',
        name: 'Still here',
        ago: const Duration(days: 9),
      );
      chat.members.value = {
        for (final e in chat.members.value.entries)
          e.key: [
            for (final m in e.value)
              MemberState(
                conversationId: m.conversationId,
                uid: m.uid,
                role: m.role,
                archived: e.key != 'last',
              ),
          ],
      };
      await pumpChatApp(tester, chat);
      await settle(tester);
      expect(find.text('Still here'), findsOneWidget);
    });

    testWidgets('Back leaves the archived chats, not the app', (tester) async {
      final chat = FakeChat();
      final id = chat.addGroup();
      chat.members.value = {
        id: [
          MemberState(
            conversationId: id,
            uid: 'me',
            role: 'owner',
            archived: true,
          ),
        ],
      };
      await pumpChatApp(tester, chat);
      await tester.tap(find.text('Archived (1)'));
      await settle(tester);
      expect(find.text('Weekend trip'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.text('Chats'), findsOneWidget);
      expect(find.text('Archived (1)'), findsOneWidget);
    });
  });

  group('signing out', () {
    Future<void> choose(WidgetTester tester) async {
      await tester.tap(find.byTooltip('More'));
      await settle(tester);
      await tester.tap(find.text('Settings'));
      await settle(tester);
      await tester.tap(find.text('Sign out'));
      await settle(tester);
    }

    testWidgets('asks first', (tester) async {
      final chat = FakeChat();
      await pumpChatApp(tester, chat);
      await choose(tester);
      await tester.tap(find.text('Cancel'));
      await settle(tester);
      expect(chat.calls, isEmpty);
    });

    testWidgets('works when the server does not answer', (tester) async {
      final chat = FakeChat();
      chat.push.hangs = true;
      await pumpChatApp(tester, chat);
      await choose(tester);
      await tester.tap(find.byKey(const Key('confirmSignOut')));
      await settle(tester);
      expect(chat.calls, ['presence off']);
      await tester.pump(signOutStepLimit);
      await settle(tester);
      expect(chat.calls, ['presence off', 'signOut']);
      expect(find.byKey(const Key('email')), findsOneWidget);
    });
  });

  group('group', () {
    Future<void> remove(WidgetTester tester, String name) async {
      await tester.scrollUntilVisible(
        find.text(name),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text(name));
      await settle(tester);
      await tester.tap(find.text('Remove from group'));
      await settle(tester);
      await tester.tap(find.text('Remove'));
      await settle(tester);
    }

    testWidgets('removing someone also replaces the invite link', (
      tester,
    ) async {
      final chat = FakeChat();
      final id = chat.addGroup(inviteCode: 'OLDCODE');
      await pumpChatApp(
        tester,
        chat,
        location: '${Routes.conversation(id)}/info',
      );
      await remove(tester, 'Sara Ali');
      expect(chat.calls.first, 'remove sara');
      expect(chat.calls.last, startsWith('invite OLDCODE -> '));
      expect(chat.calls.last, isNot(endsWith('null')));
    });

    testWidgets('a link that another admin changed meanwhile is the one '
        'replaced', (tester) async {
      final chat = FakeChat();
      final id = chat.addGroup(inviteCode: 'OLDCODE');
      await pumpChatApp(
        tester,
        chat,
        location: '${Routes.conversation(id)}/info',
      );
      await tester.scrollUntilVisible(
        find.text('Sara Ali'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Sara Ali'));
      await settle(tester);
      await tester.tap(find.text('Remove from group'));
      await settle(tester);
      chat.setInviteCode(id, 'NEWCODE');
      await settle(tester);
      await tester.tap(find.text('Remove'));
      await settle(tester);
      expect(chat.calls.last, startsWith('invite NEWCODE -> '));
    });

    testWidgets('without a link only the member is removed', (tester) async {
      final chat = FakeChat();
      final id = chat.addGroup();
      await pumpChatApp(
        tester,
        chat,
        location: '${Routes.conversation(id)}/info',
      );
      await remove(tester, 'Sara Ali');
      expect(chat.calls, ['remove sara']);
    });

    testWidgets('a connection problem is not told as leaving the group', (
      tester,
    ) async {
      final chat = FakeChat();
      final id = chat.addGroup();
      await pumpChatApp(
        tester,
        chat,
        location: '${Routes.conversation(id)}/info',
      );
      chat.conversations.fail(
        FirebaseException(plugin: 'cloud_firestore', code: 'internal'),
      );
      await settle(tester);
      expect(find.textContaining('no longer a member'), findsNothing);
      chat.conversations.value = chat.conversations.value;
      await tester.tap(find.text('Try again'));
      await settle(tester);
      expect(find.text('Weekend trip'), findsWidgets);
    });

    testWidgets('a half-made group is not lost by Back', (tester) async {
      final chat = FakeChat();
      await pumpChatApp(tester, chat, location: '/new-group');
      await tester.enterText(find.byType(TextFormField).first, 'Trip');
      await tester.pump();
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.text('Leave without creating the group?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await settle(tester);
      expect(find.text('Trip'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await settle(tester);
      await tester.tap(find.text('Leave'));
      await settle(tester);
      expect(find.text('Trip'), findsNothing);
    });
  });
}
