import 'package:chat/features/auth/presentation/auth_providers.dart';
import 'package:chat/features/chat/domain/message.dart';
import 'package:chat/features/chat/presentation/chat_providers.dart';
import 'package:chat/features/chat/presentation/message_search_screen.dart';
import 'package:chat/features/profile/domain/profile.dart';
import 'package:chat/features/profile/presentation/profile_providers.dart';
import 'package:chat/features/safety/presentation/safety_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeSearch implements MessageSearch {
  FakeSearch(this.results);
  final List<Message> results;
  final queries = <String>[];

  @override
  void prepare(String conversationId) {}

  @override
  Future<List<Message>> search(String conversationId, String query) async {
    queries.add(query);
    return results;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

void main() {
  Future<({FakeSearch search, Future<String?> Function() result})> open(
    WidgetTester tester,
    List<Message> results, {
    bool group = false,
    Set<String> blocked = const {},
  }) async {
    final search = FakeSearch(results);
    String? picked;
    var done = false;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUidProvider.overrideWithValue('me'),
          messageSearchProvider.overrideWithValue(search),
          blockedUidsProvider.overrideWith((ref) => Stream.value(blocked)),
          profileProvider.overrideWith(
            (ref, uid) => Stream.value(
              Profile(uid: uid, displayName: 'Sara', username: uid),
            ),
          ),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                picked = await Navigator.push<String>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => MessageSearchScreen(
                      conversationId: 'c1',
                      isGroup: group,
                    ),
                  ),
                );
                done = true;
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return (
      search: search,
      result: () async {
        expect(done, isTrue);
        return picked;
      },
    );
  }

  final at = DateTime(2026, 1, 1, 9);

  testWidgets(
    'waits for typing to pause, lists results and returns the picked one',
    (tester) async {
      final s = await open(tester, [
        Message(
          id: 'm1',
          senderId: 'u2',
          type: MessageType.text,
          text: 'Meet at 6pm',
          createdAt: at,
        ),
        Message(
          id: 'm2',
          senderId: 'me',
          type: MessageType.text,
          text: 'meeting moved',
          createdAt: at,
        ),
      ]);
      expect(find.textContaining('start of words'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('searchField')), 'me');
      await tester.enterText(find.byKey(const Key('searchField')), 'meet');
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pumpAndSettle();
      expect(s.search.queries, ['meet']);
      expect(find.text('Sara'), findsOneWidget);
      expect(find.text('You'), findsOneWidget);
      await tester.tap(find.byKey(const Key('searchResult_m2')));
      await tester.pumpAndSettle();
      expect(await s.result(), 'm2');
    },
  );

  testWidgets(
    'says when nothing matched, and hides people I blocked in groups',
    (tester) async {
      final s = await open(
        tester,
        [
          Message(
            id: 'm1',
            senderId: 'bad',
            type: MessageType.text,
            text: 'hello there',
            createdAt: at,
          ),
        ],
        group: true,
        blocked: {'bad'},
      );
      await tester.enterText(find.byKey(const Key('searchField')), 'hello');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(s.search.queries, ['hello']);
      expect(find.byKey(const Key('searchEmpty')), findsOneWidget);
    },
  );

  testWidgets('a query without a searchable word asks nothing', (tester) async {
    final s = await open(tester, const []);
    await tester.enterText(find.byKey(const Key('searchField')), 'a');
    await tester.pump(const Duration(milliseconds: 450));
    expect(s.search.queries, isEmpty);
  });
}
