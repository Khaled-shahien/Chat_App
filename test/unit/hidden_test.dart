import 'package:chat/features/chat/domain/hidden.dart';
import 'package:chat/features/chat/domain/message.dart';
import 'package:flutter_test/flutter_test.dart';

final t0 = DateTime.utc(2026, 12, 14, 10);
Message msg(
  String id, {
  int? min,
  bool pending = false,
  MessageType type = MessageType.text,
}) => Message(
  id: id,
  senderId: 's',
  type: type,
  pending: pending,
  createdAt: min == null ? null : t0.add(Duration(minutes: min)),
);

void main() {
  test('deleted-for-me messages and everything up to a clear are hidden', () {
    final view = HiddenView(
      ids: const {'b'},
      clearedAt: t0.add(const Duration(minutes: 2)),
    );
    final shown = view.visible([
      msg('e', pending: true),
      msg('d', min: 3),
      msg('c', min: 2),
      msg('b', min: 5),
      msg('a', min: 1),
    ]);
    expect(shown.map((m) => m.id), ['e', 'd']);
  });

  test('nothing hidden by default', () {
    expect(HiddenView.none.visible([msg('a', min: 1)]).length, 1);
  });

  test('system lines and unsent messages cannot be deleted for me', () {
    expect(HidePolicy.canHide(msg('a', min: 1)), isTrue);
    expect(
      HidePolicy.canHide(msg('s', min: 1, type: MessageType.system)),
      isFalse,
    );
    expect(HidePolicy.canHide(msg('p', pending: true)), isFalse);
    expect(HidePolicy.docId('c1', 'm1'), 'c1_m1');
  });
}
