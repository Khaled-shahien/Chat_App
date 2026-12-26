import 'package:chat/core/written_text.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('text runs in the direction of its first letter', () {
    expect(writtenDirection('See you on Friday?'), TextDirection.ltr);
    expect(writtenDirection('أشوفك الجمعة؟'), TextDirection.rtl);
    expect(writtenDirection('😊 تمام'), TextDirection.rtl);
    expect(writtenDirection('12:30 ok'), TextDirection.ltr);
    expect(writtenDirection('😊 12'), isNull);
    expect(writtenDirection(''), isNull);
  });

  test('text is only marked inside a line that runs the other way', () {
    expect(inline('Hello!', rtl: false), 'Hello!');
    expect(inline('Hello!', rtl: true), '\u2066Hello!\u2069');
    expect(inline('أهلًا!', rtl: true), 'أهلًا!');
    expect(inline('أهلًا!', rtl: false), '\u2067أهلًا!\u2069');
    expect(inline('👍', rtl: true), '👍');
  });
}
