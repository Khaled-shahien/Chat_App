import 'package:chat/features/chat/domain/forwarding.dart';
import 'package:chat/features/chat/domain/message.dart';
import 'package:chat/features/conversations/domain/conversation.dart';
import 'package:flutter_test/flutter_test.dart';

ConversationListItem direct(String other) => ConversationListItem(
  conversation: Conversation(
    id: 'd_$other',
    type: ConversationType.direct,
    memberIds: ['me', other],
    typingKey: 'k',
  ),
);

ConversationListItem groupItem({
  String role = 'member',
  Audience send = Audience.all,
  bool member = true,
}) => ConversationListItem(
  conversation: Conversation(
    id: 'g',
    type: ConversationType.group,
    memberIds: [if (member) 'me', 'x'],
    typingKey: 'k',
    permissions: GroupPermissions(send: send),
  ),
  state: MemberState(conversationId: 'g', uid: 'me', role: role),
);

void main() {
  group('ForwardPolicy.canForward', () {
    const file = Attachment(
      storagePath: 'c/m/a.pdf',
      mime: 'application/pdf',
      size: 1,
    );

    test('text, locations and delivered files can be forwarded', () {
      expect(
        ForwardPolicy.canForward(
          const Message(
            id: 'a',
            senderId: 'u',
            type: MessageType.text,
            text: 'hi',
          ),
        ),
        isTrue,
      );
      expect(
        ForwardPolicy.canForward(
          const Message(
            id: 'a',
            senderId: 'u',
            type: MessageType.location,
            location: SharedLocation(lat: 1, lng: 2),
          ),
        ),
        isTrue,
      );
      expect(
        ForwardPolicy.canForward(
          const Message(
            id: 'a',
            senderId: 'u',
            type: MessageType.file,
            attachments: [file],
          ),
        ),
        isTrue,
      );
    });

    test('deleted, system, empty and still-sending files cannot', () {
      expect(
        ForwardPolicy.canForward(
          const Message(
            id: 'a',
            senderId: 'u',
            type: MessageType.text,
            text: 'hi',
            deletedForEveryone: true,
          ),
        ),
        isFalse,
      );
      expect(
        ForwardPolicy.canForward(
          const Message(
            id: 'a',
            senderId: 'u',
            type: MessageType.system,
            text: 'x',
          ),
        ),
        isFalse,
      );
      expect(
        ForwardPolicy.canForward(
          const Message(id: 'a', senderId: 'u', type: MessageType.location),
        ),
        isFalse,
      );
      expect(
        ForwardPolicy.canForward(
          const Message(id: 'a', senderId: 'u', type: MessageType.image),
        ),
        isFalse,
      );
      expect(
        ForwardPolicy.canForward(
          const Message(
            id: 'a',
            senderId: 'u',
            type: MessageType.file,
            attachments: [file],
            pending: true,
          ),
        ),
        isFalse,
      );
    });
  });

  group('ForwardPolicy.canPostIn', () {
    test('direct chats, unless I blocked the other person', () {
      expect(
        ForwardPolicy.canPostIn(direct('bob'), me: 'me', blocked: {}),
        isTrue,
      );
      expect(
        ForwardPolicy.canPostIn(direct('bob'), me: 'me', blocked: {'bob'}),
        isFalse,
      );
    });

    test('groups follow the send permission and membership', () {
      expect(
        ForwardPolicy.canPostIn(groupItem(), me: 'me', blocked: {}),
        isTrue,
      );
      expect(
        ForwardPolicy.canPostIn(
          groupItem(send: Audience.admins),
          me: 'me',
          blocked: {},
        ),
        isFalse,
      );
      expect(
        ForwardPolicy.canPostIn(
          groupItem(send: Audience.admins, role: 'admin'),
          me: 'me',
          blocked: {},
        ),
        isTrue,
      );
      expect(
        ForwardPolicy.canPostIn(
          groupItem(member: false),
          me: 'me',
          blocked: {},
        ),
        isFalse,
      );
    });
  });

  test('MessagePolicy.summary describes every kind of message', () {
    expect(
      MessagePolicy.summary(
        const Message(
          id: 'a',
          senderId: 'u',
          type: MessageType.text,
          text: 'hi\nthere',
        ),
      ),
      'hi there',
    );
    expect(
      MessagePolicy.summary(
        const Message(
          id: 'a',
          senderId: 'u',
          type: MessageType.location,
          location: SharedLocation(lat: 1, lng: 2),
        ),
      ),
      LocationPolicy.preview,
    );
  });
}
