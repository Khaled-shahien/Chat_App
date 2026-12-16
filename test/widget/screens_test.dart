import 'dart:convert';
import 'dart:typed_data';

import 'package:chat/core/failure.dart';
import 'package:chat/features/media/presentation/media_providers.dart';
import 'package:chat/features/auth/domain/auth_repository.dart';
import 'package:chat/features/auth/presentation/auth_providers.dart';
import 'package:chat/features/auth/presentation/sign_in_screen.dart';
import 'package:chat/features/chat/domain/message.dart';
import 'package:chat/features/chat/presentation/message_bubble.dart';
import 'package:chat/features/conversations/domain/conversation.dart';
import 'package:chat/features/conversations/presentation/conversation_providers.dart';
import 'package:chat/features/conversations/presentation/conversations_screen.dart';
import 'package:chat/features/profile/domain/profile.dart';
import 'package:chat/features/profile/presentation/profile_providers.dart';
import 'package:chat/features/safety/presentation/safety_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeAuth implements AuthRepository {
  final calls = <String>[];
  Object? error;

  @override
  Future<void> signIn({required String email, required String password}) async {
    calls.add('signIn:$email');
    if (error != null) throw error!;
  }

  @override
  Future<void> signUp({
    required String email,
    required String password,
  }) async => calls.add('signUp:$email');
  @override
  Stream<AuthUser?> authStateChanges() => const Stream.empty();
  @override
  AuthUser? get currentUser => null;
  @override
  Future<String> idToken() async => 't';
  @override
  Future<void> sendPasswordReset(String email) async {}
  @override
  Future<void> signOut() async {}
}

Widget app(Widget child, List<dynamic> overrides) => ProviderScope(
  overrides: [...overrides],
  child: MaterialApp(home: child),
);

void main() {
  group('image bubble', imageBubbleTests);
  group('SignInScreen', () {
    testWidgets('validates input before calling the repository', (
      tester,
    ) async {
      final auth = FakeAuth();
      await tester.pumpWidget(
        app(const SignInScreen(), [
          authRepositoryProvider.overrideWithValue(auth),
        ]),
      );
      await tester.tap(find.byKey(const Key('submit')));
      await tester.pump();
      expect(find.text('Enter a valid email.'), findsOneWidget);
      expect(find.text('At least 6 characters.'), findsOneWidget);
      expect(auth.calls, isEmpty);
    });

    testWidgets('signs in and shows a friendly error on wrong credentials', (
      tester,
    ) async {
      final auth = FakeAuth()
        ..error = AuthFailure.fromCode('invalid-credential');
      await tester.pumpWidget(
        app(const SignInScreen(), [
          authRepositoryProvider.overrideWithValue(auth),
        ]),
      );
      await tester.enterText(find.byKey(const Key('email')), 'a@b.co');
      await tester.enterText(find.byKey(const Key('password')), 'secret1');
      await tester.tap(find.byKey(const Key('submit')));
      await tester.pumpAndSettle();
      expect(auth.calls, ['signIn:a@b.co']);
      expect(find.text('Wrong email or password.'), findsOneWidget);
    });

    testWidgets('switches to sign-up mode', (tester) async {
      final auth = FakeAuth();
      await tester.pumpWidget(
        app(const SignInScreen(), [
          authRepositoryProvider.overrideWithValue(auth),
        ]),
      );
      await tester.tap(find.text('New here? Create an account'));
      await tester.pump();
      await tester.enterText(find.byKey(const Key('email')), 'n@b.co');
      await tester.enterText(find.byKey(const Key('password')), 'secret1');
      await tester.tap(find.byKey(const Key('submit')));
      await tester.pumpAndSettle();
      expect(auth.calls, ['signUp:n@b.co']);
    });
  });

  group('ConversationsScreen', () {
    final now = DateTime.now();
    ConversationListItem item(
      String id,
      String other, {
      bool pinned = false,
      bool archived = false,
      LastMessage? last,
    }) => ConversationListItem(
      conversation: Conversation(
        id: id,
        type: ConversationType.direct,
        memberIds: ['me', other],
        typingKey: 'k',
        lastActivityAt: now,
        lastMessage: last,
      ),
      state: MemberState(
        conversationId: id,
        uid: 'me',
        role: 'member',
        pinned: pinned,
        archived: archived,
        lastReadAt: now,
      ),
    );

    List<dynamic> overrides(List<ConversationListItem> items) => [
      currentUidProvider.overrideWithValue('me'),
      conversationListProvider.overrideWithValue(AsyncData(items)),
      myProfileProvider.overrideWithValue(
        const AsyncData(Profile(uid: 'me', displayName: 'Me', username: 'me')),
      ),
      profileProvider.overrideWith(
        (ref, uid) => Stream.value(
          Profile(uid: uid, displayName: 'User $uid', username: uid),
        ),
      ),
      unreadCountProvider.overrideWith(
        (ref, key) async => key.conversationId == 'c2' ? 3 : 0,
      ),
    ];

    testWidgets(
      'a group whose last message is from someone I blocked hides it',
      (tester) async {
        ConversationListItem group(String id, String sender) =>
            ConversationListItem(
              conversation: Conversation(
                id: id,
                type: ConversationType.group,
                name: 'Team $id',
                memberIds: ['me', 'u1', 'u2'],
                typingKey: 'k',
                lastActivityAt: now,
                lastMessage: LastMessage(
                  id: 'm',
                  senderId: sender,
                  type: 'text',
                  preview: 'secret plan',
                ),
              ),
              state: MemberState(
                conversationId: id,
                uid: 'me',
                role: 'member',
                lastReadAt: now,
              ),
            );
        await tester.pumpWidget(
          app(const ConversationsScreen(), [
            ...overrides([group('g1', 'u1'), group('g2', 'u2')]),
            blockedUidsProvider.overrideWithValue(const AsyncData({'u1'})),
          ]),
        );
        await tester.pumpAndSettle();
        expect(find.text('Message from someone you blocked'), findsOneWidget);
        expect(
          find.text('User: secret plan'),
          findsOneWidget,
          reason: 'u2 is not blocked',
        );
        expect(find.textContaining('secret plan'), findsOneWidget);
      },
    );

    testWidgets('shows empty state', (tester) async {
      await tester.pumpWidget(
        app(const ConversationsScreen(), overrides(const [])),
      );
      await tester.pump();
      expect(find.textContaining('No chats yet'), findsOneWidget);
    });

    testWidgets(
      'renders rows with names, previews, unread badge and archived entry',
      (tester) async {
        await tester.pumpWidget(
          app(
            const ConversationsScreen(),
            overrides([
              item(
                'c1',
                'u1',
                last: LastMessage(
                  id: 'm',
                  senderId: 'me',
                  type: 'text',
                  preview: 'see you',
                ),
              ),
              item(
                'c2',
                'u2',
                last: LastMessage(
                  id: 'm',
                  senderId: 'u2',
                  type: 'text',
                  preview: 'hello?',
                ),
              ),
              item('c3', 'u3', archived: true),
            ]),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('User u1'), findsOneWidget);
        expect(find.text('You: see you'), findsOneWidget);
        expect(find.text('hello?'), findsOneWidget);
        expect(find.text('3'), findsOneWidget);
        expect(find.text('Archived (1)'), findsOneWidget);
        expect(find.text('User u3'), findsNothing);
        await tester.tap(find.text('Archived (1)'));
        await tester.pumpAndSettle();
        expect(find.text('User u3'), findsOneWidget);
      },
    );
  });

  group('MessageBubble', () {
    testWidgets(
      'shows status ticks only on my messages and deleted placeholder',
      (tester) async {
        final m = Message(
          id: '1',
          senderId: 'me',
          type: MessageType.text,
          text: 'hi',
          createdAt: DateTime(2026, 1, 1, 9, 30),
        );
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  MessageBubble(
                    message: m,
                    mine: true,
                    status: MessageStatus.read,
                  ),
                  MessageBubble(message: m, mine: false),
                  const MessageBubble(
                    message: Message(
                      id: '2',
                      senderId: 'x',
                      type: MessageType.text,
                      deletedForEveryone: true,
                    ),
                    mine: false,
                  ),
                ],
              ),
            ),
          ),
        );
        expect(find.bySemanticsLabel('Read'), findsOneWidget);
        expect(find.text('hi'), findsNWidgets(2));
        expect(find.text('This message was deleted'), findsOneWidget);
      },
    );

    testWidgets('a reply quoting someone I blocked shows a placeholder', (
      tester,
    ) async {
      const m = Message(
        id: '1',
        senderId: 'u2',
        type: MessageType.text,
        text: 'agreed',
        replyTo: ReplyRef(
          messageId: '0',
          senderId: 'u1',
          preview: 'secret plan',
        ),
      );
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                MessageBubble(
                  message: m,
                  mine: false,
                  replyPlaceholder: 'Message from someone you blocked',
                ),
                MessageBubble(message: m, mine: false),
              ],
            ),
          ),
        ),
      );
      expect(find.text('Message from someone you blocked'), findsOneWidget);
      expect(find.text('secret plan'), findsOneWidget);
      expect(find.text('agreed'), findsNWidgets(2));
    });

    testWidgets('an edited message says so; a deleted one does not', (
      tester,
    ) async {
      final at = DateTime(2026, 1, 1, 9, 30);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                MessageBubble(
                  message: Message(
                    id: '1',
                    senderId: 'me',
                    type: MessageType.text,
                    text: 'fixed',
                    createdAt: at,
                    editedAt: at,
                  ),
                  mine: true,
                ),
                MessageBubble(
                  message: Message(
                    id: '2',
                    senderId: 'me',
                    type: MessageType.text,
                    text: 'plain',
                    createdAt: at,
                  ),
                  mine: true,
                ),
                MessageBubble(
                  message: Message(
                    id: '3',
                    senderId: 'me',
                    type: MessageType.text,
                    createdAt: at,
                    editedAt: at,
                    deletedForEveryone: true,
                  ),
                  mine: true,
                ),
              ],
            ),
          ),
        ),
      );
      expect(find.text('edited · '), findsOneWidget);
    });

    testWidgets('a group event line is centered text', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: SystemLine(text: 'Sara added you')),
        ),
      );
      expect(find.text('Sara added you'), findsOneWidget);
      final center = tester.getCenter(find.text('Sara added you')).dx;
      expect(
        center,
        closeTo(
          tester.view.physicalSize.width / tester.view.devicePixelRatio / 2,
          1,
        ),
      );
    });

    testWidgets('a collapsed message from someone I blocked can be shown', (
      tester,
    ) async {
      var shown = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: BlockedMessageBubble(onShow: () => shown++)),
        ),
      );
      expect(find.text('Message from someone you blocked'), findsOneWidget);
      await tester.tap(find.text('Show'));
      expect(shown, 1);
    });
  });
}

class SeededLocalMedia extends LocalMedia {
  SeededLocalMedia(this.seed);
  final Map<String, Uint8List> seed;
  @override
  Map<String, Uint8List> build() => seed;
}

// 1x1 transparent PNG.
final onePixelPng = Uint8List.fromList(
  base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
  ),
);

void imageBubbleTests() {
  testWidgets('image message renders photo and caption, and is tappable', (
    tester,
  ) async {
    var taps = 0;
    final m = Message(
      id: '1',
      senderId: 'me',
      type: MessageType.image,
      text: 'sunset',
      createdAt: DateTime(2026, 1, 1, 9),
      attachments: const [
        Attachment(
          storagePath: 'c/1/a.png',
          mime: 'image/png',
          size: 68,
          width: 1,
          height: 1,
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          localMediaProvider.overrideWith(
            () => SeededLocalMedia({'c/1/a.png': onePixelPng}),
          ),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: MessageBubble(
              message: m,
              mine: true,
              onImageTap: () => taps++,
            ),
          ),
        ),
      ),
    );
    expect(find.bySemanticsLabel('Photo'), findsOneWidget);
    expect(find.text('sunset'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Photo'));
    expect(taps, 1);
  });
}
