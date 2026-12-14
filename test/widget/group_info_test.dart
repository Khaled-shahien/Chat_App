import 'package:chat/features/auth/presentation/auth_providers.dart';
import 'package:chat/features/conversations/domain/conversation.dart';
import 'package:chat/features/conversations/domain/conversation_repository.dart';
import 'package:chat/features/conversations/presentation/conversation_providers.dart';
import 'package:chat/features/groups/presentation/group_info_screen.dart';
import 'package:chat/features/profile/domain/profile.dart';
import 'package:chat/features/profile/presentation/profile_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class RecordingRepo implements ConversationRepository {
  final calls = <String>[];

  @override
  Future<void> updatePermissions(String id, GroupPermissions p) async => calls.add('perms:${p.toMap()}');
  @override
  Future<void> setRole(String id, {required String me, required String uid, required GroupRole role}) async =>
      calls.add('role:$uid:${role.name}');
  @override
  Future<void> removeMember(String id, {required String me, required String uid}) async =>
      calls.add('remove:$uid');

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

const group = Conversation(
  id: 'g1',
  type: ConversationType.group,
  memberIds: ['me', 'ann', 'bob'],
  typingKey: 'k',
  name: 'Trip',
  ownerId: 'ann',
);

List<MemberState> members(String myRole) => [
      MemberState(conversationId: 'g1', uid: 'me', role: myRole),
      const MemberState(conversationId: 'g1', uid: 'ann', role: 'owner'),
      const MemberState(conversationId: 'g1', uid: 'bob', role: 'member'),
    ];

Future<RecordingRepo> pump(WidgetTester tester, String myRole) async {
  final repo = RecordingRepo();
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      currentUidProvider.overrideWithValue('me'),
      conversationRepositoryProvider.overrideWithValue(repo),
      conversationProvider.overrideWith((ref, id) => Stream.value(group)),
      conversationMembersProvider.overrideWith((ref, id) => Stream.value(members(myRole))),
      profileProvider.overrideWith(
        (ref, uid) => Stream.value(Profile(uid: uid, displayName: 'User $uid', username: uid)),
      ),
    ],
    child: const MaterialApp(home: GroupInfoScreen(conversationId: 'g1')),
  ));
  await tester.pumpAndSettle();
  return repo;
}

void main() {
  testWidgets('a member sees the roster but no admin controls', (tester) async {
    await pump(tester, 'member');
    expect(find.text('Trip'), findsOneWidget);
    expect(find.text('Group · 3 members'), findsOneWidget);
    expect(find.text('User me (You)'), findsOneWidget);
    expect(find.text('Owner'), findsOneWidget);
    expect(find.byKey(const Key('addMembersTile')), findsNothing);
    expect(find.byKey(const Key('editGroupInfo')), findsNothing);
    expect(find.text('Group permissions'), findsNothing);
  });

  testWidgets('an admin manages permissions and members', (tester) async {
    final repo = await pump(tester, 'admin');
    expect(find.byKey(const Key('addMembersTile')), findsOneWidget);
    expect(find.text('Group permissions'), findsOneWidget);

    await tester.tap(find.text('Members can send messages'));
    await tester.pumpAndSettle();
    expect(repo.calls.last, contains('send: admins'));

    await tester.tap(find.text('User bob'));
    await tester.pumpAndSettle();
    expect(find.text('Make group admin'), findsOneWidget);
    expect(find.text('Make group owner'), findsNothing, reason: 'only the owner transfers');
    await tester.tap(find.text('Remove from group'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Remove'));
    await tester.pumpAndSettle();
    expect(repo.calls.last, 'remove:bob');
  });

  testWidgets('an admin cannot act on the owner beyond messaging', (tester) async {
    await pump(tester, 'admin');
    await tester.tap(find.text('User ann'));
    await tester.pumpAndSettle();
    expect(find.text('Message User ann'), findsOneWidget);
    expect(find.text('Remove from group'), findsNothing);
    expect(find.text('Make group admin'), findsNothing);
  });
}
