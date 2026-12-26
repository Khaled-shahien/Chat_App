import 'package:chat/app/router.dart';
import 'package:chat/features/chat/domain/message.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_chat.dart';

void main() {
  FirebaseException error(String code) =>
      FirebaseException(plugin: 'cloud_firestore', code: code);

  testWidgets('sends a message and clears the composer', (tester) async {
    final chat = FakeChat();
    final id = chat.addDirect('sara', texts: ['Hello']);
    await pumpChatApp(tester, chat, location: Routes.conversation(id));
    expect(find.text('Hello'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('composer')), '  Hi Sara ');
    await tester.pump();
    await tester.tap(find.byKey(const Key('send')));
    await settle(tester);
    expect(chat.messageRepo.sent.single.text, 'Hi Sara');
    expect(find.text('Hi Sara'), findsOneWidget);
  });

  group('reading', () {
    testWidgets('a message that comes in the background is not marked read', (
      tester,
    ) async {
      final chat = FakeChat();
      final id = chat.addDirect('sara', texts: ['First']);
      await pumpChatApp(tester, chat, location: Routes.conversation(id));
      expect(chat.conversationRepo.reads, ['$id/m0']);

      setInFront(tester, false);
      chat.receive(id, 'sara', 'Nobody has seen this');
      await settle(tester);
      expect(chat.conversationRepo.reads, ['$id/m0']);

      setInFront(tester, true);
      await settle(tester);
      expect(chat.conversationRepo.reads, ['$id/m0', '$id/m1']);
    });
  });

  group('editing', () {
    Future<void> startEdit(WidgetTester tester, String text) async {
      await tester.longPress(find.text(text));
      await settle(tester);
      await tester.tap(find.text('Edit'));
      await settle(tester);
    }

    String typed(WidgetTester tester) => tester
        .widget<TextField>(find.byKey(const Key('composer')))
        .controller!
        .text;

    testWidgets('what I was writing comes back after an edit', (tester) async {
      final chat = FakeChat();
      final id = chat.addDirect('sara');
      chat.receive(id, 'me', 'Meet at 5');
      await pumpChatApp(tester, chat, location: Routes.conversation(id));

      await tester.enterText(find.byKey(const Key('composer')), 'A long draft');
      await startEdit(tester, 'Meet at 5');
      expect(typed(tester), 'Meet at 5');
      await tester.tap(find.byTooltip('Cancel edit'));
      await settle(tester);
      expect(typed(tester), 'A long draft');

      await startEdit(tester, 'Meet at 5');
      await tester.enterText(find.byKey(const Key('composer')), 'Meet at 6');
      await tester.pump();
      await tester.tap(find.byKey(const Key('saveEdit')));
      await settle(tester);
      expect(chat.messageRepo.edits, ['Meet at 6']);
      expect(typed(tester), 'A long draft');
    });

    testWidgets('so does the message I was answering', (tester) async {
      final chat = FakeChat();
      final id = chat.addDirect('sara');
      chat.receive(id, 'me', 'Meet at 5');
      chat.receive(id, 'sara', 'Where?');
      await pumpChatApp(tester, chat, location: Routes.conversation(id));

      await tester.longPress(find.text('Where?'));
      await settle(tester);
      await tester.tap(find.text('Reply'));
      await settle(tester);
      expect(find.byTooltip('Cancel reply'), findsOneWidget);
      await startEdit(tester, 'Meet at 5');
      expect(find.byTooltip('Cancel reply'), findsNothing);
      await tester.tap(find.byTooltip('Cancel edit'));
      await settle(tester);
      expect(find.byTooltip('Cancel reply'), findsOneWidget);
    });
  });

  testWidgets(
    'a quote shows what the original says, not what the reply claims',
    (tester) async {
      final chat = FakeChat();
      final id = chat.addDirect('sara');
      final mine = chat.receive(id, 'me', 'I will be late');
      chat.receive(
        id,
        'sara',
        'Really?',
        replyTo: ReplyRef(
          messageId: mine.id,
          senderId: 'me',
          preview: 'Words I never wrote',
        ),
      );
      await pumpChatApp(tester, chat, location: Routes.conversation(id));
      expect(find.text('Words I never wrote'), findsNothing);
      expect(find.text('I will be late'), findsNWidgets(2));
    },
  );

  group('errors', () {
    testWidgets('a lost connection is not told as leaving the group', (
      tester,
    ) async {
      final chat = FakeChat();
      final id = chat.addDirect('sara', texts: ['Hello']);
      await pumpChatApp(tester, chat, location: Routes.conversation(id));
      chat.conversations.fail(error('internal'));
      await settle(tester);
      expect(find.textContaining('no longer a member'), findsNothing);
      expect(find.byKey(const Key('retryChat')), findsOneWidget);
      expect(find.byKey(const Key('composer')), findsNothing);

      chat.conversations.value = chat.conversations.value;
      await tester.tap(find.byKey(const Key('retryChat')));
      await settle(tester);
      expect(find.byKey(const Key('composer')), findsOneWidget);
    });

    testWidgets('someone removed from a group is told so', (tester) async {
      final chat = FakeChat();
      final id = chat.addGroup();
      await pumpChatApp(tester, chat, location: Routes.conversation(id));
      chat.conversations.fail(error('permission-denied'));
      await settle(tester);
      expect(
        find.text('You are no longer a member of this group.'),
        findsOneWidget,
      );
    });

    testWidgets('messages that do not load can be tried again', (tester) async {
      final chat = FakeChat();
      final id = chat.addDirect('sara', texts: ['Hello']);
      chat.messages.fail(error('internal'));
      await pumpChatApp(tester, chat, location: Routes.conversation(id));
      expect(find.text('Hello'), findsNothing);
      chat.messages.value = chat.messages.value;
      await tester.tap(find.byKey(const Key('retryMessages')));
      await settle(tester);
      expect(find.text('Hello'), findsOneWidget);
    });
  });
}
