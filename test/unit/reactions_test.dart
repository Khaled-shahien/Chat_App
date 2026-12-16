import 'package:chat/features/chat/domain/reactions.dart';
import 'package:chat/features/chat/presentation/reaction_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ReactionPolicy', () {
    test('toggle: the same emoji removes, another replaces', () {
      expect(ReactionPolicy.toggle(null, '👍'), '👍');
      expect(ReactionPolicy.toggle('👍', '👍'), isNull);
      expect(ReactionPolicy.toggle('👍', '❤️'), '❤️');
    });

    test('summarize groups by emoji, most used first, and marks mine', () {
      final g = ReactionPolicy.summarize({
        'c': '❤️',
        'a': '👍',
        'me': '❤️',
        'b': '👍',
        'd': '❤️',
      }, me: 'me');
      expect(g.map((x) => (x.emoji, x.count, x.mine)), [
        ('❤️', 3, true),
        ('👍', 2, false),
      ]);
      expect(g.first.uids, ['c', 'd', 'me']);
    });

    test('equal counts keep a stable order; hidden people are left out', () {
      final g = ReactionPolicy.summarize(
        {'a': '😂', 'b': '👍', 'x': '👍', 'y': '👍'},
        me: 'me',
        hidden: {'x', 'y'},
      );
      expect(g.map((x) => (x.emoji, x.count)), [('😂', 1), ('👍', 1)]);
      expect(
        ReactionPolicy.summarize({'x': '👍'}, me: 'me', hidden: {'x'}),
        isEmpty,
      );
    });
  });

  group('normalizeEmoji', () {
    test('keeps the first emoji whole, including flags and ZWJ families', () {
      expect(normalizeEmoji(' 👍 '), '👍');
      expect(normalizeEmoji('🎉🎉'), '🎉');
      expect(normalizeEmoji('🇪🇬'), '🇪🇬');
      expect(normalizeEmoji('👨‍👩‍👧 hi'), '👨‍👩‍👧');
      expect(normalizeEmoji('❤️'), '❤️');
    });

    test('refuses text, digits and empty input', () {
      for (final bad in ['', '   ', 'a', 'ok 👍', '5', 'م', ':)']) {
        expect(normalizeEmoji(bad), isNull, reason: bad);
      }
    });
  });
}
