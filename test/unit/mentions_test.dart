import 'package:chat/features/chat/domain/mentions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('an "@" starts a mention only at the beginning of a word', () {
    String? query(String text, [int? cursor]) =>
        MentionPolicy.typing(text, cursor ?? text.length)?.query;
    expect(query('@'), '');
    expect(query('Hi @sa'), 'sa');
    expect(query('Hi @Sara A'), 'Sara A');
    expect(query('مرحبا @سا'), 'سا');
    expect(query('(@om'), 'om');
    // Written together with the name in Arabic: "and Sara", "to Sara".
    expect(query('عمر و@سا'), 'سا');
    expect(query('ل@سا'), 'سا');
    expect(query('اكتب@سا'), isNull);
    expect(query('me@example'), isNull);
    expect(query('Hi @ there'), isNull);
    expect(query('Hi @sa\nnext line'), isNull);
    expect(query('Hi'), isNull);
    // The cursor is before the "@", or somewhere in the middle.
    expect(query('Hi @sara', 2), isNull);
    expect(query('Hi @sara', 6), 'sa');
    expect(MentionPolicy.typing('@x', -1), isNull);
    expect(MentionPolicy.typing('@x', 9), isNull);
  });

  test('people are found by any word of their name, or their username', () {
    bool found(String q) =>
        MentionPolicy.matches(q, name: 'Sara Ali', username: 'sara_92');
    for (final q in ['', 'sa', 'SARA', 'al', 'sara a', 'sara_9']) {
      expect(found(q), isTrue, reason: q);
    }
    for (final q in ['ra', 'omar', 'ali s']) {
      expect(found(q), isFalse, reason: q);
    }
  });

  test('only people who are still named are sent', () {
    const picked = {'s': 'Sara', 'a': 'Sara Ali', 'o': 'Omar', 'm': 'منى'};
    List<String> sent(String text) => MentionPolicy.stillIn(text, picked);
    expect(sent('@Sara come here'), ['s']);
    // Picked "Sara" first, took it out, and picked "Sara Ali".
    expect(sent('@Sara Ali come here'), ['a']);
    expect(sent('@Sara and @Sara Ali'), ['s', 'a']);
    expect(sent('@Omar, @منى!'), ['o', 'm']);
    expect(sent('شكرًا ل@منى'), ['m']);
    expect(sent('@Omarion'), isEmpty);
    expect(sent('mail me@Omar'), isEmpty);
    expect(sent(''), isEmpty);
  });

  test('of two people with one name, the last one picked is meant', () {
    const picked = {'s1': 'Sara', 's2': 'Sara'};
    expect(MentionPolicy.stillIn('Hi @Sara', picked), ['s2']);
    expect(MentionPolicy.stillIn('Hi @Sara and @Sara', picked), ['s1', 's2']);
  });

  test('no more people than the rules accept', () {
    final many = {for (var i = 0; i < 60; i++) 'u$i': 'Person $i'};
    final text = many.values.map((n) => '@$n').join(' ');
    expect(MentionPolicy.stillIn(text, many), hasLength(50));
  });

  test('a text is cut at the names, the longest first', () {
    final parts = MentionPolicy.split('Hi @Sara Ali and @Sara (a+b)', [
      'Sara',
      'Sara Ali',
      '(a+b)',
      '',
    ]);
    expect(parts.map((p) => p.text).join(), 'Hi @Sara Ali and @Sara (a+b)');
    expect(parts.where((p) => p.mention).map((p) => p.text), [
      '@Sara Ali',
      '@Sara',
    ]);
    expect(MentionPolicy.split('plain', const []).single.mention, isFalse);
  });
}
