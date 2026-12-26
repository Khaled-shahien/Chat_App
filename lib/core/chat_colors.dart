import 'package:flutter/material.dart';

/// The colors of a conversation, which a Material color scheme has no names for.
///
/// Texts on these colors keep a contrast of at least 4.5 to 1 (see `theme_test.dart`).
class ChatColors extends ThemeExtension<ChatColors> {
  const ChatColors({
    required this.background,
    required this.mine,
    required this.onMine,
    required this.onMineSoft,
    required this.theirs,
    required this.onTheirs,
    required this.onTheirsSoft,
    required this.read,
    required this.people,
  });

  /// Behind the messages.
  final Color background;

  /// My bubble, its text, and its small print (time, "edited").
  final Color mine;
  final Color onMine;
  final Color onMineSoft;

  /// The same for everybody else.
  final Color theirs;
  final Color onTheirs;
  final Color onTheirsSoft;

  /// The ticks of a message that was read.
  final Color read;

  /// Names of people in a group, on [theirs]. In step with [avatars].
  final List<Color> people;

  /// Behind white initials, in both themes.
  static const avatars = [
    Color(0xFFB3522C),
    Color(0xFF8A5A00),
    Color(0xFF4A761D),
    Color(0xFF0E7C66),
    Color(0xFF1F6FB2),
    Color(0xFF5B5BD6),
    Color(0xFF8E4EC6),
    Color(0xFFC2417C),
  ];

  static const light = ChatColors(
    background: Color(0xFFEFF4F1),
    mine: Color(0xFFCDEEDF),
    onMine: Color(0xFF062B22),
    onMineSoft: Color(0xFF3B5F54),
    theirs: Color(0xFFFFFFFF),
    onTheirs: Color(0xFF17211D),
    onTheirsSoft: Color(0xFF55635D),
    read: Color(0xFF125CB8),
    people: avatars,
  );

  static const dark = ChatColors(
    background: Color(0xFF0B1210),
    mine: Color(0xFF0D5143),
    onMine: Color(0xFFE6F7F0),
    onMineSoft: Color(0xFFADD2C6),
    theirs: Color(0xFF1F2926),
    onTheirs: Color(0xFFE3EAE6),
    onTheirsSoft: Color(0xFFA5B2AC),
    read: Color(0xFF8CCBFF),
    people: [
      Color(0xFFF2A183),
      Color(0xFFE5B65B),
      Color(0xFFA4D174),
      Color(0xFF6FD6BC),
      Color(0xFF8CC4F5),
      Color(0xFFB0B0FF),
      Color(0xFFD5A8F7),
      Color(0xFFF59CC4),
    ],
  );

  static ChatColors of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<ChatColors>() ??
        (theme.brightness == Brightness.dark ? dark : light);
  }

  /// The same person or group always gets the same color, on every phone.
  static int indexFor(String label) =>
      label.runes.fold(0, (h, c) => (h * 31 + c) & 0x3fffffff) % avatars.length;

  Color person(String label) => people[indexFor(label)];

  @override
  ChatColors copyWith() => this;

  /// The two themes are told apart at once; there is nothing in between.
  @override
  ChatColors lerp(ChatColors? other, double t) =>
      t < 0.5 ? this : other ?? this;
}
