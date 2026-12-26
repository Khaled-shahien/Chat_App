import 'package:chat/features/conversations/domain/mute.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/texts.dart';

void main() {
  final now = DateTime(2026, 12, 14, 12);

  test('durations', () {
    expect(
      MutePolicy.until(MuteDuration.eightHours, now),
      DateTime(2026, 12, 14, 20),
    );
    expect(
      MutePolicy.until(MuteDuration.oneWeek, now),
      DateTime(2026, 12, 21, 12),
    );
    expect(
      MutePolicy.until(MuteDuration.always, now).isAfter(DateTime(9000)),
      isTrue,
    );
  });

  test('labels: time today, a date later, plain "Muted" for always', () {
    expect(
      en.muteState(DateTime(2026, 12, 14, 20, 5), now),
      'Muted until 20:05',
    );
    expect(
      en.muteState(DateTime(2026, 12, 21, 12), now),
      'Muted until Mon 21 Dec',
    );
    expect(en.muteState(MutePolicy.forever, now), 'Muted');
  });
}
