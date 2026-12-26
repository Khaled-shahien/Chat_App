import 'package:chat/app/router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_chat.dart';

/// Every main screen, with something on it.
Future<void> forEachScreen(
  WidgetTester tester,
  Future<void> Function(String name) check, {
  Size size = const Size(390, 844),
  required Map<String, Object> saved,
}) async {
  final chat = FakeChat();
  final direct = chat.addDirect('sara', texts: ['Hello', 'Are you there?']);
  chat.receive(direct, 'me', 'Yes');
  final group = chat.addGroup(inviteCode: 'ABCDEFGH2345');
  chat.receive(group, 'omar', 'Who is in for Saturday morning?');
  for (final location in [
    null,
    '/settings',
    '/privacy',
    '/profile',
    '/new-chat',
    '/new-group',
    '/starred',
    '/privacy/blocked',
    '/join/ABCDEFGH2345',
    Routes.conversation(direct),
    '${Routes.conversation(direct)}/contact',
    Routes.conversation(group),
    '${Routes.conversation(group)}/info',
    '${Routes.conversation(group)}/invite',
    '${Routes.conversation(group)}/add-members',
  ]) {
    await pumpChatApp(
      tester,
      chat,
      location: location,
      size: size,
      saved: saved,
    );
    await check(location ?? 'chats');
    await tester.pumpWidget(const SizedBox());
  }
}

void main() {
  for (final (theme, language) in [('light', 'en'), ('dark', 'ar')]) {
    testWidgets('screens can be read and tapped: $theme, $language', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await forEachScreen(
        tester,
        saved: {'settings.theme': theme, 'settings.language': language},
        (name) async {
          for (final rule in [
            androidTapTargetGuideline,
            labeledTapTargetGuideline,
            textContrastGuideline,
          ]) {
            await expectLater(
              tester,
              meetsGuideline(rule),
              reason: '$name: ${rule.description}',
            );
          }
        },
      );
      handle.dispose();
    });

    testWidgets('a small phone with the largest text: $language', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await forEachScreen(
        tester,
        size: const Size(320, 640),
        saved: {'settings.language': language},
        (name) async => expect(tester.takeException(), isNull, reason: name),
      );
    });
  }
}
