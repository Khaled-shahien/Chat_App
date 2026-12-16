import 'dart:async';
import 'dart:io';

import 'package:chat/features/auth/presentation/auth_providers.dart';
import 'package:chat/features/profile/domain/profile.dart';
import 'package:chat/features/profile/presentation/profile_providers.dart';
import 'package:chat/features/safety/domain/safety.dart';
import 'package:chat/features/safety/domain/safety_repository.dart';
import 'package:chat/features/safety/presentation/blocked_users_screen.dart';
import 'package:chat/features/safety/presentation/safety_actions.dart';
import 'package:chat/features/safety/presentation/safety_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeSafety implements SafetyRepository {
  final blocked = <String>{};
  final reports = <Report>[];
  final _changes = StreamController<Set<String>>.broadcast();

  @override
  Stream<Set<String>> watchBlocked(String me) async* {
    yield {...blocked};
    yield* _changes.stream;
  }

  @override
  Future<void> block(String me, String other) async {
    blocked.add(other);
    _changes.add({...blocked});
  }

  @override
  Future<void> unblock(String me, String other) async {
    blocked.remove(other);
    _changes.add({...blocked});
  }

  @override
  Future<void> report(Report report) async => reports.add(report);
}

Widget harness(FakeSafety safety, Widget child) => ProviderScope(
  overrides: [
    safetyRepositoryProvider.overrideWithValue(safety),
    currentUidProvider.overrideWithValue('me'),
    profileProvider.overrideWith(
      (ref, uid) => Stream.value(
        Profile(uid: uid, displayName: 'Bob $uid', username: 'bob_$uid'),
      ),
    ),
  ],
  child: MaterialApp(home: child),
);

void main() {
  group('policies', () {
    test('report reasons match the values the Firestore rules accept', () {
      final rules = File('firestore.rules').readAsStringSync();
      final accepted = RegExp(r"reason in \[([^\]]*)\]")
          .firstMatch(rules)!
          .group(1)!
          .split(',')
          .map((s) => s.trim().replaceAll("'", ''))
          .toSet();
      expect(ReportReason.values.map((r) => r.wire).toSet(), accepted);
    });

    test('note is trimmed, empty becomes null, long notes are cut to 500', () {
      expect(ReportPolicy.normalizeNote('  '), isNull);
      expect(ReportPolicy.normalizeNote(' hey '), 'hey');
      expect(ReportPolicy.normalizeNote('x' * 600)!.length, 500);
    });

    test('block id is blocker_blocked', () {
      expect(BlockPolicy.blockId('a', 'b'), 'a_b');
    });

    test('mirror update adds new blocks, deletes lifted ones, and is empty when in sync', () {
      expect(BlockPolicy.mirrorUpdate({'a', 'b'}, {'b', 'c'}), {
        'c': true,
        'a': null,
      });
      expect(BlockPolicy.mirrorUpdate({'a'}, {'a'}), isEmpty);
      expect(BlockPolicy.mirrorUpdate({}, {}), isEmpty);
    });

    test('only group content from someone I blocked is hidden', () {
      bool hides(bool group, String sender) => BlockPolicy.hides(
        isGroup: group,
        senderId: sender,
        me: 'me',
        blocked: {'b'},
      );
      expect(hides(true, 'b'), isTrue);
      expect(hides(true, 'c'), isFalse);
      expect(hides(true, 'me'), isFalse);
      expect(
        hides(false, 'b'),
        isFalse,
        reason: 'direct chats are stopped by the rules instead',
      );
      expect(
        BlockPolicy.hides(
          isGroup: true,
          senderId: 'b',
          me: 'me',
          blocked: const {},
        ),
        isFalse,
      );
    });

    test('typing from people I blocked is hidden', () {
      expect(BlockPolicy.visibleTypers(['a', 'b', 'c'], {'b'}), ['a', 'c']);
      expect(BlockPolicy.visibleTypers(['a'], {}), ['a']);
    });
  });

  testWidgets(
    'report sheet needs a reason, sends the report and can also block',
    (tester) async {
      final safety = FakeSafety();
      await tester.pumpWidget(
        harness(
          safety,
          Consumer(
            builder: (context, ref, _) => Scaffold(
              body: TextButton(
                onPressed: () => showReportSheet(
                  context,
                  ref,
                  targetUid: 'u1',
                  targetName: 'Bob',
                  conversationId: 'c1',
                  messageId: 'm1',
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      final send = find.byKey(const Key('sendReport'));
      expect(
        tester.widget<FilledButton>(send).onPressed,
        isNull,
        reason: 'no reason picked yet',
      );

      await tester.tap(find.byKey(const Key('reason_spam')));
      await tester.enterText(
        find.byKey(const Key('reportNote')),
        '  sends links  ',
      );
      await tester.tap(find.byKey(const Key('alsoBlock')));
      await tester.pump();
      await tester.ensureVisible(send);
      await tester.tap(send);
      await tester.pumpAndSettle();

      final r = safety.reports.single;
      expect(
        (
          r.reporterId,
          r.targetUid,
          r.reason,
          r.conversationId,
          r.messageId,
          ReportPolicy.normalizeNote(r.note),
        ),
        ('me', 'u1', ReportReason.spam, 'c1', 'm1', 'sends links'),
      );
      expect(safety.blocked, {'u1'});
      expect(find.text('Reported and blocked Bob.'), findsOneWidget);
    },
  );

  testWidgets('blocked list shows blocked people and unblocks', (tester) async {
    final safety = FakeSafety()..blocked.addAll({'u1', 'u2'});
    await tester.pumpWidget(harness(safety, const BlockedUsersScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Bob u1'), findsOneWidget);
    expect(find.text('Bob u2'), findsOneWidget);

    await tester.tap(find.byKey(const Key('unblock_u1')));
    await tester.pumpAndSettle();
    expect(safety.blocked, {'u2'});
    expect(find.text('Bob u1'), findsNothing);
  });
}
