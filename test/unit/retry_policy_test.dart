import 'dart:async';

import 'package:chat/core/failure.dart';
import 'package:chat/core/retry_policy.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('only connection problems are retried, three times, quickly', () {
    expect(
      appRetry(0, const NetworkFailure('x')),
      const Duration(milliseconds: 300),
    );
    expect(
      appRetry(2, const NetworkFailure('x')),
      const Duration(milliseconds: 1200),
    );
    expect(appRetry(3, const NetworkFailure('x')), isNull);
    expect(
      appRetry(
        0,
        FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'),
      ),
      isNotNull,
    );
    expect(
      appRetry(0, const AuthFailure('n', AuthFailureKind.network)),
      isNotNull,
    );
  });

  test('permanent failures fail at once', () {
    expect(
      appRetry(
        0,
        FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied'),
      ),
      isNull,
    );
    expect(appRetry(0, const PermissionFailure('403')), isNull);
    expect(appRetry(0, MediaFailure.fromStatus(410)), isNull);
    expect(appRetry(0, const InviteNotFoundFailure()), isNull);
    expect(appRetry(0, StateError('bug')), isNull);
  });

  test(
    'a stream refused by the rules shows its error at once, not a spinner',
    () async {
      final denied = StreamProvider<int>(
        (ref) => Stream.error(
          FirebaseException(
            plugin: 'cloud_firestore',
            code: 'permission-denied',
          ),
        ),
      );
      final c = ProviderContainer(retry: appRetry);
      addTearDown(c.dispose);
      final sub = c.listen(denied, (_, _) {});
      addTearDown(sub.close);
      await Future<void>.delayed(Duration.zero);
      final state = c.read(denied);
      expect(state, isA<AsyncError<int>>());
      expect(state.isLoading, isFalse);
    },
  );

  test('a network blip is retried and then recovers', () async {
    var calls = 0;
    final flaky = FutureProvider<int>((ref) async {
      calls++;
      if (calls == 1) throw const NetworkFailure('offline');
      return 7;
    });
    final c = ProviderContainer(retry: appRetry);
    addTearDown(c.dispose);
    final sub = c.listen(flaky, (_, _) {});
    addTearDown(sub.close);
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(c.read(flaky).value, 7);
    expect(calls, 2);
  });
}
