import 'dart:async';

import 'package:chat/l10n/l10n.dart';
import 'package:chat/features/auth/presentation/auth_providers.dart';
import 'package:chat/features/conversations/domain/conversation.dart';
import 'package:chat/features/conversations/presentation/conversation_providers.dart';
import 'package:chat/features/profile/domain/profile.dart';
import 'package:chat/features/profile/presentation/contact_info_screen.dart';
import 'package:chat/features/profile/presentation/profile_providers.dart';
import 'package:chat/features/safety/presentation/safety_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const direct = Conversation(
  id: 'd_me_sara',
  type: ConversationType.direct,
  memberIds: ['me', 'sara'],
  typingKey: 'k',
);

Future<void> pump(
  WidgetTester tester,
  Profile? sara, {
  Set<String> blocked = const {},
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        currentUidProvider.overrideWithValue('me'),
        conversationProvider.overrideWith((ref, id) => Stream.value(direct)),
        profileProvider.overrideWith((ref, uid) => Stream.value(sara)),
        blockedUidsProvider.overrideWith((ref) => Stream.value(blocked)),
      ],
      child: const MaterialApp(
        home: ContactInfoScreen(conversationId: 'd_me_sara'),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows the other person with their bio, block and report', (
    tester,
  ) async {
    await pump(
      tester,
      const Profile(
        uid: 'sara',
        displayName: 'Sara Ali',
        username: 'sara',
        bio: 'Coffee first',
      ),
    );
    expect(find.byKey(const Key('contactName')), findsOneWidget);
    expect(find.text(usernameTag('sara')), findsOneWidget);
    expect(find.text('Coffee first'), findsOneWidget);
    expect(find.text('Block Sara Ali'), findsOneWidget);
    expect(find.text('Report Sara Ali'), findsOneWidget);
  });

  testWidgets('no bio: no About row; someone I blocked offers Unblock', (
    tester,
  ) async {
    await pump(
      tester,
      const Profile(uid: 'sara', displayName: 'Sara Ali', username: 'sara'),
      blocked: {'sara'},
    );
    expect(find.byKey(const Key('contactBio')), findsNothing);
    expect(find.text('Unblock Sara Ali'), findsOneWidget);
  });

  testWidgets('Block asks first', (tester) async {
    await pump(
      tester,
      const Profile(uid: 'sara', displayName: 'Sara Ali', username: 'sara'),
    );
    await tester.tap(find.byKey(const Key('contactBlock')));
    await tester.pumpAndSettle();
    expect(find.text('Block Sara Ali?'), findsOneWidget);
  });

  testWidgets('a deleted account says so instead of loading forever', (
    tester,
  ) async {
    await pump(tester, null);
    expect(find.text('This account was deleted.'), findsOneWidget);
    expect(find.byKey(const Key('contactBlock')), findsNothing);
  });

  test('displayNameProvider: loading, name, deleted', () async {
    final names = <String>[];
    final ctrl = StreamController<Profile?>();
    final c = ProviderContainer(
      overrides: [profileProvider.overrideWith((ref, uid) => ctrl.stream)],
    );
    addTearDown(c.dispose);
    final sub = c.listen(
      displayNameProvider('x'),
      (_, n) => names.add(n),
      fireImmediately: true,
    );
    addTearDown(sub.close);
    ctrl.add(
      const Profile(uid: 'x', displayName: 'Sara Ali', username: 'sara'),
    );
    await Future<void>.delayed(Duration.zero);
    ctrl.add(null);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(names, ['…', 'Sara Ali', 'Deleted account']);
    await ctrl.close();
  });

  test('name and bio limits match the rules', () {
    expect(ProfilePolicy.validateName('  '), isNotNull);
    expect(ProfilePolicy.validateName('a' * 60), isNull);
    expect(ProfilePolicy.validateName('a' * 61), isNotNull);
    expect(ProfilePolicy.validateBio(''), isNull);
    expect(ProfilePolicy.validateBio('b' * 141), isNotNull);
  });
}
