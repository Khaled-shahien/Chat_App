import 'dart:async';

import 'package:chat/app/router.dart';
import 'package:chat/features/chat/data/draft_store.dart';
import 'package:chat/features/chat/domain/drafts.dart';
import 'package:chat/features/chat/domain/message.dart';
import 'package:chat/features/chat/presentation/mention_suggestions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_chat.dart';

void main() {
  const composer = Key('composer');

  String typed(WidgetTester tester) =>
      tester.widget<TextField>(find.byKey(composer)).controller!.text;

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await settle(tester);
  }

  group('drafts', () {
    testWidgets('what I began to write waits for me, also after a restart', (
      tester,
    ) async {
      final chat = FakeChat();
      final id = chat.addDirect('sara', texts: ['Hello']);
      await pumpChatApp(tester, chat, location: Routes.conversation(id));
      await tester.enterText(find.byKey(composer), 'See you\nat five');
      await back(tester);
      expect(find.text('Draft: See you at five'), findsOneWidget);

      // Started again: only what was stored is left.
      final stored = await DraftStore.load('me');
      expect(stored[id], const Draft(text: 'See you\nat five'));
      await tester.pumpWidget(const SizedBox());
      await pumpChatApp(
        tester,
        chat,
        location: Routes.conversation(id),
        saved: {
          'drafts.me': (await SharedPreferences.getInstance()).getString(
            'drafts.me',
          )!,
        },
      );
      expect(typed(tester), 'See you\nat five');

      await tester.tap(find.byKey(const Key('send')));
      await settle(tester);
      expect(chat.messageRepo.sent.single.text, 'See you\nat five');
      expect(await DraftStore.load('me'), isEmpty);
      await back(tester);
      expect(find.textContaining('Draft:'), findsNothing);
    });

    testWidgets('an edit I leave is not a draft', (tester) async {
      final chat = FakeChat();
      final id = chat.addDirect('sara');
      chat.receive(id, 'me', 'Meet at 5');
      await pumpChatApp(tester, chat, location: Routes.conversation(id));
      await tester.longPress(find.text('Meet at 5'));
      await settle(tester);
      await tester.tap(find.text('Edit'));
      await settle(tester);
      await tester.enterText(find.byKey(composer), 'Meet at 6');
      await back(tester);
      expect(find.textContaining('Draft:'), findsNothing);
    });

    testWidgets('signing out removes them from the phone', (tester) async {
      final chat = FakeChat();
      final id = chat.addDirect('sara');
      final app = await pumpChatApp(
        tester,
        chat,
        saved: {
          'drafts.me': '{"$id":{"text":"Secret"}}',
          'drafts.sara': '{"$id":{"text":"Of Sara"}}',
        },
      );
      expect(find.text('Draft: Secret'), findsOneWidget);
      expect(find.textContaining('Of Sara'), findsNothing);
      unawaited(app.read(routerProvider).push('/settings'));
      await settle(tester);
      await tester.tap(find.byKey(const Key('settingsSignOut')));
      await settle(tester);
      await tester.tap(find.byKey(const Key('confirmSignOut')));
      await settle(tester);
      expect(await DraftStore.load('me'), isEmpty);
      // Another account on this phone keeps its own.
      expect(await DraftStore.load('sara'), hasLength(1));
    });

    test('damaged drafts are left out', () async {
      SharedPreferences.setMockInitialValues({
        'drafts.a': 'not json',
        'drafts.b': '{"c1":{"text":5},"c2":"x","c3":{"text":"ok"}}',
      });
      expect(await DraftStore.load('a'), isEmpty);
      expect(await DraftStore.load('b'), {'c3': const Draft(text: 'ok')});
    });
  });

  group('mentions', () {
    testWidgets('"@" offers the members; the one I pick is notified', (
      tester,
    ) async {
      final chat = FakeChat();
      final id = chat.addGroup();
      await pumpChatApp(tester, chat, location: Routes.conversation(id));
      await tester.enterText(find.byKey(composer), 'Thanks @');
      await settle(tester);
      expect(find.byKey(const Key('mention_sara')), findsOneWidget);
      expect(find.byKey(const Key('mention_omar')), findsOneWidget);
      expect(find.byKey(const Key('mention_me')), findsNothing);

      await tester.enterText(find.byKey(composer), 'Thanks @sa');
      await settle(tester);
      expect(find.byKey(const Key('mention_omar')), findsNothing);
      await tester.tap(find.byKey(const Key('mention_sara')));
      await settle(tester);
      expect(typed(tester), 'Thanks @Sara Ali ');
      expect(find.byKey(const Key('mentionSuggestions')), findsNothing);

      await tester.tap(find.byKey(const Key('send')));
      await settle(tester);
      expect(chat.messageRepo.sent.single.text, 'Thanks @Sara Ali');
      expect(chat.messageRepo.mentions.single, ['sara']);
    });

    testWidgets('a name I took out again is not notified', (tester) async {
      final chat = FakeChat();
      final id = chat.addGroup();
      await pumpChatApp(tester, chat, location: Routes.conversation(id));
      await tester.enterText(find.byKey(composer), '@sa');
      await settle(tester);
      await tester.tap(find.byKey(const Key('mention_sara')));
      await tester.enterText(find.byKey(composer), 'Never mind');
      await settle(tester);
      await tester.tap(find.byKey(const Key('send')));
      await settle(tester);
      expect(chat.messageRepo.mentions.single, isEmpty);
    });

    testWidgets('"@" loads the first people only, and a name everybody', (
      tester,
    ) async {
      final chat = FakeChat();
      final many = {for (var i = 0; i < 60; i++) 'u$i': 'member'};
      for (final uid in many.keys) {
        chat.addPerson(uid, 'Person $uid');
      }
      final id = chat.addGroup(roles: {'me': 'owner', ...many});
      chat.receive(id, 'u59', 'Hello');
      await pumpChatApp(tester, chat, location: Routes.conversation(id));
      int loaded() =>
          chat.loadedProfiles.intersection(many.keys.toSet()).length;
      await tester.enterText(find.byKey(composer), '@');
      await settle(tester);
      expect(loaded(), MentionSuggestions.atFirst);
      // Whoever wrote last is offered first.
      expect(find.byKey(const Key('mention_u59')), findsOneWidget);
      await tester.enterText(find.byKey(composer), '@u4');
      await settle(tester);
      expect(loaded(), many.length);
    });

    testWidgets('a uid of someone outside the group is not loaded', (
      tester,
    ) async {
      final chat = FakeChat();
      final id = chat.addGroup();
      chat.put(
        id,
        Message(
          id: 'x',
          senderId: 'omar',
          type: MessageType.text,
          text: 'Hi',
          mentions: const ['sara', 'stranger'],
          createdAt: DateTime.now(),
        ),
      );
      await pumpChatApp(tester, chat, location: Routes.conversation(id));
      expect(chat.loadedProfiles, contains('sara'));
      expect(chat.loadedProfiles, isNot(contains('stranger')));
    });

    testWidgets('a direct chat has nobody to mention', (tester) async {
      final chat = FakeChat();
      final id = chat.addDirect('sara');
      await pumpChatApp(tester, chat, location: Routes.conversation(id));
      await tester.enterText(find.byKey(composer), '@');
      await settle(tester);
      expect(find.byKey(const Key('mentionSuggestions')), findsNothing);
    });
  });

  testWidgets('far up in a chat, a button goes back to the newest message', (
    tester,
  ) async {
    final chat = FakeChat();
    final id = chat.addDirect(
      'sara',
      texts: [for (var i = 0; i < 40; i++) 'Message $i'],
    );
    await pumpChatApp(tester, chat, location: Routes.conversation(id));
    expect(find.byKey(const Key('toNewest')), findsNothing);
    await tester.drag(find.text('Message 35'), const Offset(0, 1200));
    await settle(tester);
    expect(find.byTooltip('Go to the newest message'), findsOneWidget);

    chat.receive(id, 'sara', 'Are you there?');
    chat.receive(id, 'sara', 'Hello?');
    await settle(tester);
    expect(find.byTooltip('2 new messages'), findsOneWidget);
    expect(find.text('Hello?'), findsNothing);

    await tester.tap(find.byKey(const Key('toNewest')));
    await settle(tester);
    expect(find.text('Hello?'), findsOneWidget);
    expect(find.byKey(const Key('toNewest')), findsNothing);
  });

  testWidgets('a newest message I deleted for me is not counted as new', (
    tester,
  ) async {
    final chat = FakeChat();
    final id = chat.addDirect(
      'sara',
      texts: [for (var i = 0; i < 40; i++) 'Message $i'],
    );
    chat.hidden.value = {chat.messages.value[id]!.first.id};
    await pumpChatApp(tester, chat, location: Routes.conversation(id));
    expect(find.text('Message 39'), findsNothing);
    await tester.drag(find.text('Message 35'), const Offset(0, 1200));
    await settle(tester);
    expect(find.byTooltip('Go to the newest message'), findsOneWidget);
  });
}
