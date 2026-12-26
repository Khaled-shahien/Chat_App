import 'dart:ui' show TextDirection;

/// What people write keeps its own direction, whatever the language of the app: an English
/// message in the Arabic app still ends with its question mark on the right.
///
/// The direction of the first letter in [text], or null when it has none (digits, emoji).
TextDirection? writtenDirection(String text) {
  final letter = _letter.stringMatch(text);
  if (letter == null) return null;
  return _rightToLeft.hasMatch(letter) ? TextDirection.rtl : TextDirection.ltr;
}

// `Bidi` of the intl package takes emoji for letters that run from left to right.
final _letter = RegExp(r'\p{L}', unicode: true);
final _rightToLeft = RegExp(
  r'[\p{Script=Arabic}\p{Script=Hebrew}\p{Script=Syriac}\p{Script=Thaana}]',
  unicode: true,
);

/// [text] for use inside a line that runs the other way ("You: See you at 5!"). Unchanged
/// when both run the same way.
String inline(String text, {required bool rtl}) =>
    switch (writtenDirection(text)) {
      TextDirection.ltr when rtl => ltr(text),
      TextDirection.rtl when !rtl => '\u2067$text\u2069',
      _ => text,
    };

/// Something that is always read from left to right: a username, coordinates.
String ltr(String text) => '\u2066$text\u2069';
