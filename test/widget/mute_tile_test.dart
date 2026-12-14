import 'package:chat/features/auth/presentation/auth_providers.dart';
import 'package:chat/features/conversations/domain/conversation.dart';
import 'package:chat/features/conversations/domain/conversation_repository.dart';
import 'package:chat/features/conversations/domain/mute.dart';
import 'package:chat/features/conversations/presentation/conversation_providers.dart';
import 'package:chat/features/conversations/presentation/mute_actions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class RecordingRepo implements ConversationRepository {
  final writes = <Map<String, Object?>>[];

  @override
  Future<void> updateMyState(
    String conversationId,
    String uid,
    Map<String, Object?> changes,
  ) async => writes.add(changes);

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

Future<RecordingRepo> pump(WidgetTester tester, {DateTime? mutedUntil}) async {
  final repo = RecordingRepo();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        currentUidProvider.overrideWithValue('me'),
        conversationRepositoryProvider.overrideWithValue(repo),
        myMemberStatesProvider.overrideWith(
          (ref) => Stream.value({
            'c': MemberState(
              conversationId: 'c',
              uid: 'me',
              role: 'member',
              mutedUntil: mutedUntil,
            ),
          }),
        ),
      ],
      child: const MaterialApp(
        home: Scaffold(body: MuteTile(conversationId: 'c')),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

void main() {
  testWidgets(
    'offers 8 hours, 1 week and Always; Always stores the far future',
    (tester) async {
      final repo = await pump(tester);
      expect(find.text('Mute notifications'), findsOneWidget);
      await tester.tap(find.byKey(const Key('muteTile')));
      await tester.pumpAndSettle();
      expect(find.text('8 hours'), findsOneWidget);
      expect(find.text('1 week'), findsOneWidget);
      await tester.tap(find.byKey(const Key('mute_always')));
      await tester.pumpAndSettle();
      expect(repo.writes.single['mutedUntil'], MutePolicy.forever);
    },
  );

  testWidgets('a muted chat shows its label and unmutes on tap', (
    tester,
  ) async {
    final repo = await pump(tester, mutedUntil: MutePolicy.forever);
    expect(find.text('Muted'), findsOneWidget);
    await tester.tap(find.byKey(const Key('muteTile')));
    await tester.pumpAndSettle();
    expect(repo.writes.single, {'mutedUntil': null});
  });
}
