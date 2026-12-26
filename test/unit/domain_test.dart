import 'package:chat/app/router.dart';
import 'package:chat/core/time_format.dart';
import 'package:chat/features/chat/domain/message.dart';
import 'package:chat/features/conversations/domain/conversation.dart';
import 'package:chat/features/profile/domain/profile.dart';
import 'package:flutter_test/flutter_test.dart';

Conversation conv(String id, {DateTime? at}) => Conversation(
  id: id,
  type: ConversationType.direct,
  memberIds: const ['a', 'b'],
  typingKey: 'k',
  lastActivityAt: at,
);

void main() {
  group('Conversation.directId', () {
    test('is symmetric and matches the rules format', () {
      expect(Conversation.directId('bob', 'alice'), 'd_alice_bob');
      expect(Conversation.directId('alice', 'bob'), 'd_alice_bob');
    });
  });

  group('sortConversationList', () {
    test('pinned first, then newest; pending timestamps on top', () {
      final now = DateTime.utc(2026, 12, 13, 12);
      final items = [
        ConversationListItem(
          conversation: conv('old', at: now.subtract(const Duration(days: 2))),
        ),
        ConversationListItem(conversation: conv('new', at: now)),
        ConversationListItem(
          conversation: conv(
            'pinned',
            at: now.subtract(const Duration(days: 9)),
          ),
          state: const MemberState(
            conversationId: 'pinned',
            uid: 'a',
            role: 'member',
            pinned: true,
          ),
        ),
        ConversationListItem(conversation: conv('pending')),
      ];
      expect(sortConversationList(items).map((i) => i.conversation.id), [
        'pinned',
        'pending',
        'new',
        'old',
      ]);
    });
  });

  group('Message.statusFor', () {
    final created = DateTime.utc(2026, 12, 13, 10);
    final msg = Message(
      id: 'm',
      senderId: 'me',
      type: MessageType.text,
      createdAt: created,
    );

    ({DateTime? deliveredAt, DateTime? readAt}) w({DateTime? d, DateTime? r}) =>
        (deliveredAt: d, readAt: r);
    final before = created.subtract(const Duration(seconds: 1));
    final after = created.add(const Duration(minutes: 1));

    test('pending writes are sending', () {
      final pending = Message(
        id: 'm',
        senderId: 'me',
        type: MessageType.text,
        pending: true,
      );
      expect(pending.statusFor([w(r: created)]), MessageStatus.sending);
    });

    test(
      'sent until it reached everyone, delivered until everyone read it',
      () {
        expect(msg.statusFor([w()]), MessageStatus.sent);
        expect(msg.statusFor([]), MessageStatus.sent);
        expect(msg.statusFor([w(d: before, r: before)]), MessageStatus.sent);
        expect(msg.statusFor([w(d: after), w()]), MessageStatus.sent);
        expect(
          msg.statusFor([w(d: after), w(d: created)]),
          MessageStatus.delivered,
        );
        expect(
          msg.statusFor([w(r: created), w(d: after)]),
          MessageStatus.delivered,
        );
        expect(msg.statusFor([w(r: created), w(r: after)]), MessageStatus.read);
      },
    );

    test('reading implies delivery', () {
      expect(msg.receiptFor(readAt: after), Receipt.read);
      expect(
        msg.receiptFor(deliveredAt: after, readAt: before),
        Receipt.delivered,
      );
      expect(msg.receiptFor(deliveredAt: before), Receipt.waiting);
    });
  });

  group('MessagePolicy', () {
    test('trims, rejects empty and oversize text', () {
      expect(MessagePolicy.normalizeText('  hi  '), 'hi');
      expect(MessagePolicy.normalizeText('   '), isNull);
      expect(MessagePolicy.normalizeText('x' * 4001), isNull);
      expect(MessagePolicy.normalizeText('x' * 4000), hasLength(4000));
    });

    test('preview is one line and at most 120 chars', () {
      expect(MessagePolicy.preview('a\n\nb   c'), 'a b c');
      // Never cut through an emoji: half of one is not a character.
      final faces = MessagePolicy.preview('👨‍👩‍👧' * 40);
      expect(faces.length, lessThanOrEqualTo(MessagePolicy.previewLength));
      expect(faces, endsWith('👧…'));
      final p = MessagePolicy.preview('y' * 300);
      expect(p.length, 120);
      expect(p.endsWith('…'), isTrue);
    });
  });

  group('UsernamePolicy', () {
    test('mirrors the rules pattern', () {
      expect(UsernamePolicy.validate('ab'), isNotNull);
      expect(
        UsernamePolicy.validate('Khaled_1'),
        isNull,
      ); // normalized to lowercase
      expect(UsernamePolicy.validate('has space'), isNotNull);
      expect(UsernamePolicy.validate('خالد'), isNotNull);
      expect(UsernamePolicy.validate('a' * 21), isNotNull);
      expect(UsernamePolicy.normalize('  Khaled_1 '), 'khaled_1');
    });
  });

  group('decideRedirect', () {
    String? go({
      bool authLoading = false,
      bool signedIn = true,
      bool profileLoading = false,
      bool hasProfile = true,
      required String at,
    }) => decideRedirect(
      authLoading: authLoading,
      signedIn: signedIn,
      profileLoading: profileLoading,
      hasProfile: hasProfile,
      location: at,
    );

    test('signed out users always land on sign-in', () {
      expect(go(signedIn: false, at: '/conversations'), Routes.signIn);
      expect(go(signedIn: false, at: Routes.signIn), isNull);
    });

    test('signed in without profile goes to setup', () {
      expect(
        go(hasProfile: false, at: Routes.conversations),
        Routes.setupProfile,
      );
      expect(go(hasProfile: false, at: Routes.setupProfile), isNull);
    });

    test('complete users leave entry screens but keep deep links', () {
      expect(go(at: Routes.signIn), Routes.conversations);
      expect(go(at: Routes.splash), Routes.conversations);
      expect(go(at: '/conversation/d_a_b'), isNull);
    });

    test('an invite link opened before the app is ready opens once it is', () {
      const link = '/join/Abcdefghij0123456789xy';
      final hold = PendingLink();
      var signedIn = false;
      var loading = true;
      String? at(String location) => hold.redirect(
        location,
        (pending) => decideRedirect(
          authLoading: loading,
          signedIn: signedIn,
          profileLoading: false,
          hasProfile: true,
          location: location,
          pending: pending,
        ),
      );
      expect(at(link), Routes.splash);
      loading = false;
      expect(at(Routes.splash), Routes.signIn);
      expect(at(Routes.signIn), isNull);
      signedIn = true;
      expect(at(Routes.signIn), link);
      expect(at(link), isNull);
      // Handed on once: a later sign-in lands on the chat list.
      expect(at(Routes.signIn), Routes.conversations);
    });

    test('loading states wait on the splash', () {
      expect(go(authLoading: true, at: '/conversation/x'), Routes.splash);
      expect(go(profileLoading: true, at: Routes.conversations), Routes.splash);
    });
  });

  group('time formatting', () {
    final now = DateTime(2026, 12, 13, 15);
    test('list timestamps', () {
      expect(listTimestamp(DateTime(2026, 12, 13, 9, 5), now: now), '09:05');
      expect(listTimestamp(DateTime(2026, 12, 12, 9), now: now), 'Yesterday');
      expect(listTimestamp(null, now: now), '');
    });
    test('day separators', () {
      expect(daySeparator(DateTime(2026, 12, 13, 1), now: now), 'Today');
      expect(daySeparator(DateTime(2026, 12, 12, 23), now: now), 'Yesterday');
    });
  });
}
