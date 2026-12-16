import 'package:chat/features/chat/domain/message.dart';
import 'package:chat/features/chat/domain/search.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('tokens are lowercase words and their beginnings, words first', () {
    expect(SearchPolicy.tokensFor('Meet at 6pm!'), [
      'meet',
      'at',
      '6pm',
      'me',
      'mee',
      '6p',
    ]);
    expect(SearchPolicy.tokensFor('a b'), isEmpty);
    expect(SearchPolicy.tokensFor(null), isEmpty);
  });

  test('Arabic marks and letter variants fold together', () {
    expect(SearchPolicy.normalize('مُحَمَّد'), 'محمد');
    expect(SearchPolicy.normalize('أحمد إسلام آمال'), 'احمد اسلام امال');
    expect(SearchPolicy.normalize('مدرسة مستشفى'), 'مدرسه مستشفي');
    expect(SearchPolicy.tokensFor('المدرسة').contains('المدرسه'), isTrue);
    expect(SearchPolicy.words('ســـلام'), ['سلام']);
  });

  test('long words are cut and long messages capped', () {
    final long = 'x' * 30;
    expect(SearchPolicy.words(long), ['x' * 20]);
    final many = List.generate(150, (i) => 'word${i}xyz').join(' ');
    final t = SearchPolicy.tokensFor(many);
    expect(t.length, SearchPolicy.maxTokens);
    expect(t.take(150), everyElement(startsWith('word')));
  });

  test('a document is found by its name, a voice note by nothing', () {
    expect(
      SearchPolicy.indexedText(
        type: MessageType.file,
        fileName: 'Budget 2026.pdf',
      ),
      'Budget 2026.pdf',
    );
    expect(SearchPolicy.indexedText(type: MessageType.voice), isNull);
    expect(
      SearchPolicy.indexedText(type: MessageType.image, text: 'beach'),
      'beach',
    );
  });

  test('query token is the longest word; matching needs every word', () {
    expect(SearchPolicy.queryToken('at the station'), 'station');
    expect(SearchPolicy.queryToken('a'), isNull);
    const m = Message(
      id: '1',
      senderId: 'u',
      type: MessageType.text,
      text: 'Meeting at the station',
    );
    expect(SearchPolicy.matches(m, 'meet stat'), isTrue);
    expect(SearchPolicy.matches(m, 'eting'), isFalse);
    expect(SearchPolicy.matches(m, 'meet park'), isFalse);
    expect(
      SearchPolicy.matches(
        const Message(
          id: '2',
          senderId: 'u',
          type: MessageType.text,
          text: 'x',
          deletedForEveryone: true,
        ),
        'x',
      ),
      isFalse,
    );
  });
}
