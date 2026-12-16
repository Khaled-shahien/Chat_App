import 'package:chat/features/conversations/domain/conversation.dart';
import 'package:flutter_test/flutter_test.dart';

Conversation chat({bool group = false, Audience editInfo = Audience.admins}) =>
    Conversation(
      id: 'c',
      type: group ? ConversationType.group : ConversationType.direct,
      memberIds: const ['me', 'x'],
      typingKey: 'k',
      permissions: GroupPermissions(editInfo: editInfo),
    );

void main() {
  test('who may pin', () {
    expect(
      PinPolicy.canPin(chat(), myRole: GroupRole.member, iBlocked: false),
      isTrue,
    );
    expect(
      PinPolicy.canPin(chat(), myRole: GroupRole.member, iBlocked: true),
      isFalse,
    );
    expect(
      PinPolicy.canPin(
        chat(group: true),
        myRole: GroupRole.member,
        iBlocked: false,
      ),
      isFalse,
    );
    expect(
      PinPolicy.canPin(
        chat(group: true),
        myRole: GroupRole.admin,
        iBlocked: false,
      ),
      isTrue,
    );
    expect(
      PinPolicy.canPin(
        chat(group: true, editInfo: Audience.all),
        myRole: GroupRole.member,
        iBlocked: false,
      ),
      isTrue,
    );
    expect(
      PinPolicy.canPin(
        chat(group: true, editInfo: Audience.all),
        myRole: GroupRole.none,
        iBlocked: false,
      ),
      isFalse,
    );
  });

  test('pinning puts the message first, keeps 3, never duplicates', () {
    expect(PinPolicy.pin(const [], 'a'), ['a']);
    expect(PinPolicy.pin(const ['b', 'a'], 'c'), ['c', 'b', 'a']);
    expect(PinPolicy.pin(const ['c', 'b', 'a'], 'd'), ['d', 'c', 'b']);
    expect(PinPolicy.pin(const ['c', 'b', 'a'], 'a'), ['a', 'c', 'b']);
    expect(PinPolicy.unpin(const ['c', 'b', 'a'], 'b'), ['c', 'a']);
    expect(PinPolicy.unpin(const ['c'], 'zz'), ['c']);
  });
}
