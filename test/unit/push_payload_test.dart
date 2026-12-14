import 'package:chat/features/notifications/domain/push_payload.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('only message pushes with a chat id record delivery', () {
    expect(
      PushPayload.messageConversation({
        'type': 'message',
        'conversationId': 'd_a_b',
        'messageId': 'm1',
      }),
      'd_a_b',
    );
    expect(PushPayload.messageConversation({'type': 'message'}), isNull);
    expect(
      PushPayload.messageConversation({
        'type': 'message',
        'conversationId': '',
      }),
      isNull,
    );
    expect(
      PushPayload.messageConversation({
        'type': 'call',
        'conversationId': 'd_a_b',
      }),
      isNull,
    );
    expect(PushPayload.messageConversation({}), isNull);
  });
}
