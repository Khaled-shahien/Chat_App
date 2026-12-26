import 'dart:math';

import 'package:chat/app/theme.dart';
import 'package:chat/core/chat_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double _contrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance(), b.computeLuminance());
  return (max(x, y) + 0.05) / (min(x, y) + 0.05);
}

void main() {
  for (final (name, theme) in [
    ('light', AppTheme.light()),
    ('dark', AppTheme.dark()),
  ]) {
    test('texts can be read in the $name theme', () {
      final s = theme.colorScheme;
      final c = theme.extension<ChatColors>()!;
      final pairs = {
        'my text': (c.onMine, c.mine),
        'my time': (c.onMineSoft, c.mine),
        'read ticks': (c.read, c.mine),
        'link and quote on mine': (s.primary, c.mine),
        'their text': (c.onTheirs, c.theirs),
        'their time': (c.onTheirsSoft, c.theirs),
        'link and quote on theirs': (s.primary, c.theirs),
        'quiet list text': (s.onSurfaceVariant, s.surface),
        'badge': (s.onPrimary, s.primary),
        'muted badge': (s.surface, s.onSurfaceVariant),
        'day': (s.onSurfaceVariant, s.surfaceContainerHigh),
        'error in a bubble': (s.error, c.mine),
        for (final (i, p) in c.people.indexed) 'person $i': (p, c.theirs),
        for (final (i, p) in ChatColors.avatars.indexed)
          'avatar $i': (Colors.white, p),
      };
      for (final MapEntry(:key, value: (text, behind)) in pairs.entries) {
        expect(
          _contrast(text, behind),
          greaterThanOrEqualTo(4.5),
          reason: '$name: $key',
        );
      }
    });
  }

  test('a name keeps its color, and names differ', () {
    expect(ChatColors.indexFor('Sara Ali'), ChatColors.indexFor('Sara Ali'));
    expect(
      {
        for (final n in ['Sara Ali', 'Omar', 'Weekend trip', 'منى', 'Khaled'])
          ChatColors.indexFor(n),
      }.length,
      greaterThan(2),
    );
  });
}
