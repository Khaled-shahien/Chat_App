import 'package:chat/features/auth/presentation/auth_providers.dart';
import 'package:chat/features/chat/domain/hidden.dart';
import 'package:chat/features/chat/domain/starred.dart';
import 'package:chat/features/chat/presentation/chat_providers.dart';
import 'package:chat/features/chat/presentation/hidden_actions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class Calls implements HiddenRepository {
  final log = <String>[];
  late final stars = Stars(log);

  @override
  Future<void> hide(
    String uid,
    String conversationId,
    String messageId,
  ) async => log.add('hide:$uid:$conversationId:$messageId');

  @override
  Future<void> clear(String uid, String conversationId) async =>
      log.add('clear:$uid:$conversationId');

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class Stars implements StarRepository {
  Stars(this.log);

  final List<String> log;

  @override
  Future<void> unstar(
    String uid,
    String conversationId,
    String messageId,
  ) async => log.add('unstar:$messageId');

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

Future<Calls> pump(
  WidgetTester tester,
  Widget Function(WidgetRef ref) body,
) async {
  final calls = Calls();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        currentUidProvider.overrideWithValue('me'),
        hiddenRepositoryProvider.overrideWithValue(calls),
        starRepositoryProvider.overrideWithValue(calls.stars),
      ],
      child: MaterialApp(
        home: Scaffold(body: Consumer(builder: (_, ref, _) => body(ref))),
      ),
    ),
  );
  return calls;
}

void main() {
  testWidgets('Delete for me asks first, then hides and unstars', (
    tester,
  ) async {
    final calls = await pump(
      tester,
      (ref) => Builder(
        builder: (context) => TextButton(
          onPressed: () =>
              deleteForMe(context, ref, conversationId: 'c', messageId: 'm'),
          child: const Text('go'),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(calls.log, isEmpty);
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirmHide')));
    await tester.pumpAndSettle();
    expect(calls.log, ['hide:me:c:m', 'unstar:m']);
  });

  testWidgets('Clear chat asks first, then clears for me', (tester) async {
    final calls = await pump(
      tester,
      (_) => const ClearChatTile(conversationId: 'c'),
    );
    await tester.tap(find.byKey(const Key('clearChat')));
    await tester.pumpAndSettle();
    expect(find.text('Clear this chat?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('confirmHide')));
    await tester.pumpAndSettle();
    expect(calls.log, ['clear:me:c']);
    expect(find.text('Chat cleared.'), findsOneWidget);
  });
}
