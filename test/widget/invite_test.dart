import 'package:chat/core/failure.dart';
import 'package:chat/core/retry_policy.dart';
import 'package:chat/features/auth/presentation/auth_providers.dart';
import 'package:chat/features/conversations/domain/conversation.dart';
import 'package:chat/features/conversations/domain/conversation_repository.dart';
import 'package:chat/features/conversations/presentation/conversation_providers.dart';
import 'package:chat/features/invites/domain/invite.dart';
import 'package:chat/features/invites/presentation/invite_link_screen.dart';
import 'package:chat/features/invites/presentation/invite_providers.dart';
import 'package:chat/features/invites/presentation/join_group_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

const oldCode = 'Abcdefghij0123456789xy';
const newCode = 'Zbcdefghij0123456789xy';

class RecordingRepo implements ConversationRepository {
  final calls = <String>[];
  Object? joinError;

  @override
  Future<void> setInviteCode(
    String id, {
    required String me,
    String? code,
    String? previous,
  }) async => calls.add('invite:${code ?? 'off'}:${previous ?? '-'}');

  @override
  Future<void> joinWithInvite(
    String id, {
    required String me,
    required String code,
  }) async {
    if (joinError != null) throw joinError!;
    calls.add('join:$id:$me:$code');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class FakePreviews implements InvitePreviewSource {
  FakePreviews(this.result);
  final Object result;

  @override
  Future<InvitePreview> preview(String code) async {
    final r = result;
    if (r is InvitePreview) return r;
    throw r;
  }
}

Conversation makeGroup({String? code, String addMembers = 'admins'}) =>
    Conversation(
      id: 'g1',
      type: ConversationType.group,
      memberIds: const ['me', 'ann'],
      typingKey: 'k',
      name: 'Trip',
      inviteCode: code,
      permissions: GroupPermissions.fromMap({'addMembers': addMembers}),
    );

void main() {
  group('InviteLinkScreen', () {
    Future<RecordingRepo> pump(
      WidgetTester tester,
      Conversation c,
      String myRole, {
      ShareText? share,
    }) async {
      final repo = RecordingRepo();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUidProvider.overrideWithValue('me'),
            conversationRepositoryProvider.overrideWithValue(repo),
            conversationProvider.overrideWith((ref, id) => Stream.value(c)),
            conversationMembersProvider.overrideWith(
              (ref, id) => Stream.value([
                MemberState(conversationId: 'g1', uid: 'me', role: myRole),
              ]),
            ),
            inviteCodeGeneratorProvider.overrideWithValue(() => newCode),
            if (share != null) shareTextProvider.overrideWithValue(share),
          ],
          child: const MaterialApp(
            home: InviteLinkScreen(conversationId: 'g1'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return repo;
    }

    testWidgets('Share opens the share sheet with the group name and link', (
      tester,
    ) async {
      final shared = <String>[];
      await pump(
        tester,
        makeGroup(code: oldCode),
        'admin',
        share: (text, {subject, origin}) async {
          shared.add('$subject|$text|${origin != null}');
        },
      );
      await tester.tap(find.byKey(const Key('shareInviteLink')));
      await tester.pump();
      expect(shared, [
        'Group invite|Join "Trip" on Chat: ${InviteLinks.linkFor(oldCode)}|true',
      ]);
    });

    testWidgets('a failing share sheet says so', (tester) async {
      await pump(
        tester,
        makeGroup(code: oldCode),
        'admin',
        share: (text, {subject, origin}) async =>
            throw const NetworkFailure('x'),
      );
      await tester.tap(find.byKey(const Key('shareInviteLink')));
      await tester.pumpAndSettle();
      expect(find.text('No connection. Check your internet.'), findsOneWidget);
    });

    testWidgets('a plain member (admins-only adding) cannot manage the link', (
      tester,
    ) async {
      await pump(tester, makeGroup(code: oldCode), 'member');
      expect(find.byKey(const Key('inviteLinkText')), findsNothing);
      expect(
        find.textContaining('Only people who may add members'),
        findsOneWidget,
      );
    });

    testWidgets('with no link an admin creates one', (tester) async {
      final repo = await pump(tester, makeGroup(), 'admin');
      await tester.tap(find.byKey(const Key('createInviteLink')));
      await tester.pumpAndSettle();
      expect(repo.calls, ['invite:$newCode:-']);
    });

    testWidgets('a member may manage it when everyone may add members', (
      tester,
    ) async {
      await pump(tester, makeGroup(addMembers: 'all'), 'member');
      expect(find.byKey(const Key('createInviteLink')), findsOneWidget);
    });

    testWidgets(
      'shows the link; reset replaces the code, turning off removes it',
      (tester) async {
        final repo = await pump(tester, makeGroup(code: oldCode), 'owner');
        expect(find.text(InviteLinks.linkFor(oldCode)), findsOneWidget);

        await tester.tap(find.byKey(const Key('resetInviteLink')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Reset'));
        await tester.pumpAndSettle();
        expect(repo.calls, ['invite:$newCode:$oldCode']);

        await tester.tap(find.byKey(const Key('turnOffInviteLink')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(repo.calls, hasLength(1));
        await tester.tap(find.byKey(const Key('turnOffInviteLink')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Turn off'));
        await tester.pumpAndSettle();
        expect(repo.calls.last, 'invite:off:$oldCode');
      },
    );
  });

  test(
    'a dead link fails at once instead of retrying like a loading state',
    () async {
      final c = ProviderContainer(
        retry: appRetry,
        overrides: [
          invitePreviewSourceProvider.overrideWithValue(
            FakePreviews(const InviteNotFoundFailure()),
          ),
        ],
      );
      addTearDown(c.dispose);
      final sub = c.listen(invitePreviewProvider(oldCode), (_, _) {});
      addTearDown(sub.close);
      await Future<void>.delayed(Duration.zero);
      final state = c.read(invitePreviewProvider(oldCode));
      expect(state, isA<AsyncError<InvitePreview>>());
      expect(state.isLoading, isFalse);
    },
  );

  group('JoinGroupScreen', () {
    Future<RecordingRepo> pump(
      WidgetTester tester,
      Object preview, {
      String code = oldCode,
    }) async {
      final repo = RecordingRepo();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUidProvider.overrideWithValue('me'),
            conversationRepositoryProvider.overrideWithValue(repo),
            invitePreviewSourceProvider.overrideWithValue(
              FakePreviews(preview),
            ),
          ],
          child: MaterialApp(home: JoinGroupScreen(code: code)),
        ),
      );
      await tester.pumpAndSettle();
      return repo;
    }

    const trip = InvitePreview(
      conversationId: 'g1',
      name: 'Trip',
      memberCount: 3,
      member: false,
    );

    testWidgets(
      'joins with the code, opens the chat; Back leads to the chat list',
      (tester) async {
        final repo = RecordingRepo();
        final router = GoRouter(
          initialLocation: '/join/$oldCode',
          routes: [
            GoRoute(
              path: '/conversations',
              builder: (_, _) => const Text('Chat list'),
            ),
            GoRoute(
              path: '/conversation/:id',
              builder: (_, s) => Text('Chat ${s.pathParameters['id']}'),
            ),
            GoRoute(
              path: '/join/:code',
              builder: (_, s) =>
                  JoinGroupScreen(code: s.pathParameters['code']!),
            ),
          ],
        );
        addTearDown(router.dispose);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              currentUidProvider.overrideWithValue('me'),
              conversationRepositoryProvider.overrideWithValue(repo),
              invitePreviewSourceProvider.overrideWithValue(FakePreviews(trip)),
            ],
            child: MaterialApp.router(routerConfig: router),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Trip'), findsOneWidget);
        expect(find.text('3 members'), findsOneWidget);
        await tester.tap(find.byKey(const Key('joinGroup')));
        await tester.pumpAndSettle();
        expect(repo.calls, ['join:g1:me:$oldCode']);
        expect(find.text('Chat g1'), findsOneWidget);
        router.pop();
        await tester.pumpAndSettle();
        expect(find.text('Chat list'), findsOneWidget);
      },
    );

    testWidgets('a refused join says why and keeps me here', (tester) async {
      final repo = RecordingRepo()
        ..joinError = const PermissionFailure('denied');
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUidProvider.overrideWithValue('me'),
            conversationRepositoryProvider.overrideWithValue(repo),
            invitePreviewSourceProvider.overrideWithValue(FakePreviews(trip)),
          ],
          child: const MaterialApp(home: JoinGroupScreen(code: oldCode)),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('joinGroup')));
      await tester.pumpAndSettle();
      expect(find.text('You are not allowed to do that.'), findsOneWidget);
    });

    testWidgets('already a member: open instead of join', (tester) async {
      await pump(
        tester,
        const InvitePreview(
          conversationId: 'g1',
          name: 'Trip',
          memberCount: 3,
          member: true,
        ),
      );
      expect(find.byKey(const Key('openJoinedGroup')), findsOneWidget);
      expect(find.byKey(const Key('joinGroup')), findsNothing);
    });

    testWidgets('a reset or unknown link says so', (tester) async {
      await pump(tester, const InviteNotFoundFailure());
      expect(
        find.text('This invite link is not valid any more.'),
        findsOneWidget,
      );
      expect(find.text('Try again'), findsNothing);
    });

    testWidgets('a malformed code is refused without asking the server', (
      tester,
    ) async {
      await pump(tester, trip, code: 'nope');
      expect(find.text('This invite link is not valid.'), findsOneWidget);
    });
  });
}
