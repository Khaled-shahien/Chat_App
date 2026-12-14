import 'package:chat/features/chat/domain/message.dart';
import 'package:flutter_test/flutter_test.dart';

Message m(String sender, DateTime at, {MessageType type = MessageType.text}) =>
    Message(id: '$sender$at', senderId: sender, type: type, createdAt: at);

void main() {
  final d = DateTime(2026, 12, 14, 10);
  test('the photo goes on the newest message of each run', () {
    // Newest first: b, a, a, (day break) a
    final list = [
      m('b', d.add(const Duration(minutes: 3))),
      m('a', d.add(const Duration(minutes: 2))),
      m('a', d.add(const Duration(minutes: 1))),
      m('a', d.subtract(const Duration(days: 1))),
    ];
    expect(
      [for (var i = 0; i < list.length; i++) MessageRuns.lastOfRun(list, i)],
      [true, true, false, true],
    );
  });

  test('a system line ends a run', () {
    final list = [
      m('x', d.add(const Duration(minutes: 2)), type: MessageType.system),
      m('a', d.add(const Duration(minutes: 1))),
    ];
    expect(MessageRuns.lastOfRun(list, 1), isTrue);
  });
}
