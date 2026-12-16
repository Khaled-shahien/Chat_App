import 'dart:async';

import 'package:chat/features/auth/presentation/auth_providers.dart';
import 'package:chat/features/presence/domain/presence.dart';
import 'package:chat/features/presence/domain/presence_repository.dart';
import 'package:chat/features/presence/presentation/presence_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class FakePresenceRepo implements PresenceRepository {
  final typing = StreamController<Map<String, int>>.broadcast();
  final offset = StreamController<int>.broadcast();
  final writes = <bool>[];

  @override
  Stream<Map<String, int>> watchTyping(String typingKey) => typing.stream;

  @override
  Stream<int> serverTimeOffset() => offset.stream;

  @override
  Future<void> setTyping(
    String typingKey,
    String uid, {
    required bool typing,
  }) async => writes.add(typing);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('presenceLabel', () {
    final now = DateTime(2026, 12, 13, 18);

    test('online wins unless hidden', () {
      expect(
        presenceLabel(Presence(online: true, lastSeen: now), now: now),
        'online',
      );
      expect(
        presenceLabel(
          Presence(
            online: true,
            onlineHidden: true,
            lastSeen: DateTime(2026, 12, 13, 9, 5),
          ),
          now: now,
        ),
        'last seen today at 09:05',
      );
    });

    test('last seen wording by age', () {
      expect(
        presenceLabel(
          Presence(lastSeen: DateTime(2026, 12, 12, 23, 59)),
          now: now,
        ),
        'last seen yesterday at 23:59',
      );
      expect(
        presenceLabel(Presence(lastSeen: DateTime(2026, 12, 9, 8)), now: now),
        'last seen Wednesday at 08:00',
      );
      expect(
        presenceLabel(Presence(lastSeen: DateTime(2026, 11, 1)), now: now),
        'last seen Nov 1, 2026',
      );
    });

    test('nothing when hidden or unknown', () {
      expect(
        presenceLabel(Presence(lastSeen: now, lastSeenHidden: true), now: now),
        isNull,
      );
      expect(presenceLabel(Presence.unknown, now: now), isNull);
    });
  });

  test('privacy map follows the database rules values', () {
    expect(const PrivacySettings(showOnline: false).toMap(), {
      'online': 'nobody',
      'lastSeen': 'everyone',
    });
    expect(PrivacySettings.fromMap(null), const PrivacySettings());
    expect(
      PrivacySettings.fromMap({'online': 'everyone', 'lastSeen': 'nobody'})
          .showLastSeen,
      isFalse,
    );
  });

  group('TypingPolicy', () {
    test('drops me and stale entries, oldest first', () {
      final raw = {'me': 1000, 'a': 9000, 'b': 5000, 'old': 1000};
      expect(TypingPolicy.activeTypers(raw, serverNowMs: 10000, me: 'me'), [
        'b',
        'a',
      ]);
    });

    test('labels', () {
      expect(TypingPolicy.label([], group: false), isNull);
      expect(TypingPolicy.label(['Ann'], group: false), 'typing…');
      expect(TypingPolicy.label(['Ann'], group: true), 'Ann is typing…');
      expect(
        TypingPolicy.label(['Ann', 'Bo'], group: true),
        'Ann and Bo are typing…',
      );
      expect(
        TypingPolicy.label(['Ann', 'Bo', 'Cy'], group: true),
        '3 people are typing…',
      );
    });
  });

  testWidgets(
    'TypingSender: starts once, refreshes every 3 s, stops when idle',
    (tester) async {
      var clock = DateTime(2026);
      final writes = <bool>[];
      final s = TypingSender(
        write: ({required typing}) async => writes.add(typing),
        now: () => clock,
      );

      s.onTextChanged('h');
      s.onTextChanged('he');
      expect(writes, [true], reason: 'no write per keystroke');

      clock = clock.add(const Duration(seconds: 3));
      s.onTextChanged('hel');
      expect(writes, [true, true], reason: 'refresh keeps the entry fresh');

      await tester.pump(TypingPolicy.idleStop);
      expect(writes, [true, true, false]);
      expect(s.isTyping, isFalse);

      s.onTextChanged('x');
      s.onTextChanged('');
      expect(writes, [
        true,
        true,
        false,
        true,
        false,
      ], reason: 'clearing the field stops at once');
      s.stop();
      expect(writes.length, 5, reason: 'no duplicate stop');
    },
  );

  testWidgets('typingUsersProvider expires an entry without a new event', (
    tester,
  ) async {
    final repo = FakePresenceRepo();
    var now = DateTime.fromMillisecondsSinceEpoch(100000);
    final c = ProviderContainer(
      overrides: [
        presenceRepositoryProvider.overrideWithValue(repo),
        currentUidProvider.overrideWithValue('me'),
        clockProvider.overrideWithValue(() => now),
      ],
    );
    addTearDown(c.dispose);
    const key = 'k123456789012345678901234';
    final seen = <List<String>>[];
    c.listen(typingUsersProvider(key), (_, v) {
      if (v.hasValue) seen.add(v.value!);
    }, fireImmediately: true);

    repo.offset.add(0);
    repo.typing.add({'alice': 99000, 'me': 99500});
    await tester.pump();
    expect(seen.last, ['alice']);

    now = now.add(const Duration(seconds: 6));
    await tester.pump(const Duration(seconds: 1));
    expect(
      seen.last,
      isEmpty,
      reason: 'alice stopped refreshing (crash or lost connection)',
    );
  });
}
