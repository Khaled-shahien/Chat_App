import 'package:chat/features/chat/domain/reactions.dart';
import 'package:chat/features/chat/presentation/reaction_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pump(WidgetTester tester, Widget child) =>
      tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));

  testWidgets(
    'the quick bar picks an emoji, marks mine, and keeps a custom one',
    (tester) async {
      final picked = <String>[];
      var more = 0;
      await pump(
        tester,
        ReactionBar(current: '🎉', onPick: picked.add, onMore: () => more++),
      );
      for (final e in ReactionPolicy.quick) {
        expect(find.byKey(Key('react_$e')), findsOneWidget);
      }
      expect(find.bySemanticsLabel('Remove reaction 🎉'), findsOneWidget);
      await tester.tap(find.byKey(const Key('react_❤️')));
      await tester.tap(find.byKey(const Key('reactMore')));
      expect(picked, ['❤️']);
      expect(more, 1);
    },
  );

  testWidgets('chips show counts and open who reacted', (tester) async {
    var taps = 0;
    final groups = ReactionPolicy.summarize({
      'a': '👍',
      'b': '👍',
      'me': '😂',
    }, me: 'me');
    await pump(
      tester,
      ReactionChips(groups: groups, mine: false, onTap: () => taps++),
    );
    expect(find.text('👍 2'), findsOneWidget);
    expect(find.text('😂'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('^3 reactions: 👍 2, 😂 1')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('reactionChips')));
    expect(taps, 1);
  });

  testWidgets('any-emoji dialog refuses text and returns one emoji', (
    tester,
  ) async {
    String? result = 'unset';
    await pump(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () async => result = await pickAnyEmoji(context),
          child: const Text('open'),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('anyEmoji')), 'ok');
    await tester.tap(find.byKey(const Key('anyEmojiOk')));
    await tester.pump();
    expect(find.text('Type one emoji.'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('anyEmoji')), '🔥🔥');
    await tester.tap(find.byKey(const Key('anyEmojiOk')));
    await tester.pumpAndSettle();
    expect(result, '🔥');
  });
}
