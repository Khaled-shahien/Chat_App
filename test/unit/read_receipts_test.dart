import 'package:chat/features/chat/domain/message.dart';
import 'package:chat/features/conversations/domain/conversation.dart';
import 'package:chat/features/conversations/domain/read_receipts.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final t0 = DateTime.utc(2026, 12, 14, 10);
  final later = t0.add(const Duration(minutes: 5));

  test('groups always share reads; direct chats only with receipts on', () {
    expect(
      ReadReceiptsPolicy.sharesReads(enabled: true, isGroup: false),
      isTrue,
    );
    expect(
      ReadReceiptsPolicy.sharesReads(enabled: false, isGroup: false),
      isFalse,
    );
    expect(
      ReadReceiptsPolicy.sharesReads(enabled: false, isGroup: true),
      isTrue,
    );
  });

  test(
    'unread counting uses the later of my shared and private read times',
    () {
      expect(ReadReceiptsPolicy.latest(null, null), isNull);
      expect(ReadReceiptsPolicy.latest(t0, null), t0);
      expect(ReadReceiptsPolicy.latest(null, t0), t0);
      expect(ReadReceiptsPolicy.latest(t0, later), later);
      expect(ReadReceiptsPolicy.latest(later, t0), later);
    },
  );

  group('with my receipts off in a direct chat', () {
    final other = MemberState(
      conversationId: 'd_a_b',
      uid: 'b',
      role: 'member',
      lastDeliveredAt: later,
      lastReadAt: later,
      joinedAt: t0,
    );
    final mine = Message(
      id: 'm1',
      senderId: 'a',
      type: MessageType.text,
      text: 'hi',
      createdAt: t0,
    );

    test('their read time is dropped, so my tick stops at delivered', () {
      final seen = ReadReceiptsPolicy.visible(
        [other],
        enabled: false,
        isGroup: false,
      );
      expect(seen.single.lastReadAt, isNull);
      expect(seen.single.lastDeliveredAt, later);
      expect(seen.single.joinedAt, t0);
      expect(
        mine.statusFor(seen.map((o) => o.receipts)),
        MessageStatus.delivered,
      );
    });

    test('a read with no delivered stamp still counts as delivered', () {
      final readOnly = MemberState(
        conversationId: 'd_a_b',
        uid: 'b',
        role: 'member',
        lastReadAt: later,
      );
      final seen = ReadReceiptsPolicy.visible(
        [readOnly],
        enabled: false,
        isGroup: false,
      );
      expect(seen.single.lastDeliveredAt, later);
      expect(
        mine.statusFor(seen.map((o) => o.receipts)),
        MessageStatus.delivered,
      );
    });

    test('on, or in a group, read shows as before', () {
      for (final (enabled, isGroup) in [(true, false), (false, true)]) {
        final seen = ReadReceiptsPolicy.visible(
          [other],
          enabled: enabled,
          isGroup: isGroup,
        );
        expect(mine.statusFor(seen.map((o) => o.receipts)), MessageStatus.read);
      }
    });
  });

  test('direct chat ids are known before the doc loads', () {
    expect(Conversation.isDirectId(Conversation.directId('b', 'a')), isTrue);
    expect(Conversation.isDirectId('g_38f827983c4d35192bf3'), isFalse);
  });
}
