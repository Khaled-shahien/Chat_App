import 'package:chat/features/profile/data/firestore_profile_repository.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_chat.dart';

void main() {
  test('only the server can say that a profile does not exist', () {
    bool answer({required bool exists, required bool fromCache}) =>
        FirestoreProfileRepository.isAnswer(
          exists: exists,
          fromCache: fromCache,
        );
    expect(answer(exists: false, fromCache: true), isFalse);
    expect(answer(exists: false, fromCache: false), isTrue);
    expect(answer(exists: true, fromCache: true), isTrue);
  });

  testWidgets('a profile that does not load is not taken for a new account', (
    tester,
  ) async {
    final chat = FakeChat()
      ..profiles.fail(
        FirebaseException(plugin: 'cloud_firestore', code: 'internal'),
      );
    await pumpChatApp(tester, chat);
    expect(find.text('Set up your profile'), findsNothing);
    expect(find.byKey(const Key('startRetry')), findsOneWidget);

    chat.profiles.value = chat.profiles.value;
    await tester.tap(find.text('Try again'));
    await settle(tester);
    expect(find.text('Chats'), findsOneWidget);
  });

  testWidgets('a new account still sets up its profile', (tester) async {
    final chat = FakeChat()..profiles.value = {};
    await pumpChatApp(tester, chat);
    expect(find.text('Set up your profile'), findsOneWidget);
  });

  group('signing out before the chats are open also stops the pushes', () {
    Future<void> leave(WidgetTester tester, FakeChat chat) async {
      await tester.tap(find.text('Sign out'));
      await settle(tester);
      expect(find.byKey(const Key('email')), findsOneWidget);
      expect(chat.push.unregistered, 1);
      expect(chat.calls, ['presence off', 'signOut']);
    }

    testWidgets('on the start screen', (tester) async {
      final chat = FakeChat()
        ..profiles.fail(
          FirebaseException(plugin: 'cloud_firestore', code: 'internal'),
        );
      await pumpChatApp(tester, chat);
      await leave(tester, chat);
    });

    testWidgets('while setting up the profile', (tester) async {
      final chat = FakeChat()..profiles.value = {};
      await pumpChatApp(tester, chat);
      await leave(tester, chat);
    });
  });
}
