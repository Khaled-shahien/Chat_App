import 'package:chat/app/router.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a tap waits until the app is ready, then opens once', () {
    final tap = PendingChatTap();
    expect(tap.take(ready: true), isNull, reason: 'nothing tapped');
    tap.offer('c1');
    expect(tap.take(ready: false), isNull, reason: 'still starting');
    expect(tap.take(ready: true), 'c1');
    expect(tap.take(ready: true), isNull, reason: 'opened only once');
  });

  test('the latest tap wins', () {
    final tap = PendingChatTap()
      ..offer('c1')
      ..offer('c2');
    expect(tap.take(ready: true), 'c2');
  });
}
