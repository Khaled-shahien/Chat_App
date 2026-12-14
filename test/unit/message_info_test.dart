import 'package:chat/features/chat/domain/message.dart';
import 'package:chat/features/chat/domain/message_info.dart';
import 'package:chat/features/conversations/domain/conversation.dart';
import 'package:flutter_test/flutter_test.dart';

final t0 = DateTime.utc(2026, 12, 14, 10);
DateTime at(int min) => t0.add(Duration(minutes: min));

MemberState member(String uid, {DateTime? d, DateTime? r, DateTime? joined}) =>
    MemberState(
      conversationId: 'g',
      uid: uid,
      role: 'member',
      lastDeliveredAt: d,
      lastReadAt: r,
      joinedAt: joined,
    );

void main() {
  final msg = Message(
    id: 'm',
    senderId: 'me',
    type: MessageType.text,
    createdAt: at(0),
  );

  test('groups members by receipt; people who joined later are left out', () {
    final groups = MessageInfo.byReceipt(msg, [
      member('a', r: at(1)),
      member('b', d: at(1)),
      member('c', d: at(-5), r: at(-5)),
      member('late', joined: at(3), r: at(4)),
    ]);
    expect(groups[Receipt.read]!.map((m) => m.uid), ['a']);
    expect(groups[Receipt.delivered]!.map((m) => m.uid), ['b']);
    expect(groups[Receipt.waiting]!.map((m) => m.uid), ['c']);
  });

  test('info only for my own sent, live, non-system messages', () {
    expect(MessageInfo.canShow(msg, me: 'me'), isTrue);
    expect(MessageInfo.canShow(msg, me: 'other'), isFalse);
    expect(
      MessageInfo.canShow(
        Message(id: 'p', senderId: 'me', type: MessageType.text, pending: true),
        me: 'me',
      ),
      isFalse,
    );
    expect(
      MessageInfo.canShow(
        Message(
          id: 's',
          senderId: 'me',
          type: MessageType.system,
          createdAt: at(0),
        ),
        me: 'me',
      ),
      isFalse,
    );
  });

  group('DeliveryPolicy', () {
    Conversation conv({String sender = 'sara', DateTime? createdAt}) =>
        Conversation(
          id: 'd',
          type: ConversationType.direct,
          memberIds: const ['me', 'sara'],
          typingKey: 'k',
          lastMessage: LastMessage(
            id: 'm1',
            senderId: sender,
            type: 'text',
            preview: 'hi',
            createdAt: createdAt ?? at(0),
          ),
        );

    test('a new message from someone else needs a delivery stamp once', () {
      expect(DeliveryPolicy.needsDelivered(conv(), member('me'), 'me'), isTrue);
      expect(
        DeliveryPolicy.needsDelivered(conv(), member('me', d: at(1)), 'me'),
        isFalse,
      );
      expect(
        DeliveryPolicy.needsDelivered(conv(), member('me', r: at(1)), 'me'),
        isFalse,
      );
      expect(
        DeliveryPolicy.needsDelivered(conv(), member('me', d: at(-1)), 'me'),
        isTrue,
      );
    });

    test('my own messages, unsent ones and missing state need none', () {
      expect(
        DeliveryPolicy.needsDelivered(conv(sender: 'me'), member('me'), 'me'),
        isFalse,
      );
      expect(DeliveryPolicy.needsDelivered(conv(), null, 'me'), isFalse);
    });
  });
}
