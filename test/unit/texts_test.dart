import 'dart:convert';
import 'dart:io';

import 'package:chat/core/written_text.dart';
import 'package:chat/features/chat/domain/message.dart';
import 'package:chat/features/conversations/domain/mute.dart';
import 'package:chat/features/presence/domain/presence.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/texts.dart';

Map<String, dynamic> _arb(String language) =>
    jsonDecode(File('lib/l10n/app_$language.arb').readAsStringSync())
        as Map<String, dynamic>;

void main() {
  test('every text exists in both languages, with the same values in it', () {
    final english = _arb('en');
    final arabic = _arb('ar');
    Iterable<String> keys(Map<String, dynamic> m) =>
        m.keys.where((k) => !k.startsWith('@'));
    expect(keys(arabic).toSet(), keys(english).toSet());
    final names = RegExp(r'\{(\w+)(?=[},])');
    for (final k in keys(english)) {
      final ar = arabic[k] as String;
      expect(ar.trim(), isNotEmpty, reason: k);
      final declared = (english['@$k'] as Map?)?['placeholders'] as Map? ?? {};
      final used = {
        for (final m in names.allMatches(ar))
          if (declared.containsKey(m[1])) m[1],
      };
      // Arabic may say "two" without a number, but it may not leave out a name.
      expect(used, declared.keys.toSet(), reason: k);
    }
  });

  test('Arabic counts people the Arabic way', () {
    expect(ar.membersCount(1), 'عضو واحد');
    expect(ar.membersCount(2), 'عضوان');
    expect(ar.membersCount(3), '3 أعضاء');
    expect(ar.membersCount(11), '11 عضوًا');
    expect(ar.membersCount(100), '100 عضو');
    expect(ar.newMessages(2), 'رسالتان جديدتان');
    expect(ar.newMessages(5), '5 رسائل جديدة');
  });

  test('Arabic says when, with the digits used in the rest of the app', () {
    final now = DateTime(2026, 12, 13, 18);
    expect(ar.listTime(DateTime(2026, 12, 13, 9, 5), now: now), '09:05');
    expect(ar.listTime(DateTime(2026, 12, 12, 9), now: now), 'أمس');
    expect(ar.day(now, now: now), 'اليوم');
    expect(ar.day(DateTime(2026, 11, 2), now: now), contains('2026'));
    expect(
      ar.presence(Presence(lastSeen: DateTime(2026, 12, 13, 9, 5)), now: now),
      contains('09:05'),
    );
    expect(ar.muteState(MutePolicy.forever, now), ar.muted);
  });

  test('a stored preview is shown in the language on screen', () {
    // What the server keeps is written once, in English.
    expect(en.storedPreview(MessageType.image, '📷 Photo'), '📷 Photo');
    expect(ar.storedPreview(MessageType.image, '📷 Photo'), '📷 صورة');
    expect(
      ar.storedPreview(MessageType.text, 'This message was deleted'),
      ar.deletedMessage,
    );
    // A quote does not keep the type.
    expect(ar.storedPreview(null, '📷 Photo'), '📷 ${ar.photo}');
    expect(ar.storedPreview(null, '📍 Location'), '📍 ${ar.location}');
    // What a person wrote stays as it is, in its own direction.
    expect(ar.storedPreview(MessageType.text, 'Photo'), ltr('Photo'));
    expect(
      ar.storedPreview(MessageType.image, 'At the beach'),
      ltr('At the beach'),
    );
    expect(ar.storedPreview(null, 'From a newer app'), ltr('From a newer app'));
  });

  test('group events in Arabic name everybody', () {
    String line(String action, {String actor = 'a', String? target}) =>
        ar.event(
          SystemEvent(action: action, target: target, name: 'العائلة'),
          actor: actor,
          actorName: 'سارة',
          me: 'me',
          targetName: 'عمر',
        );
    for (final a in ['add', 'remove', 'promote', 'demote', 'owner']) {
      expect(line(a, target: 'o'), contains('سارة'), reason: a);
      expect(line(a, target: 'o'), contains('عمر'), reason: a);
      expect(
        line(a, actor: 'me', target: 'o'),
        contains('عمر'),
        reason: a,
      );
      expect(line(a, target: 'me'), contains('سارة'), reason: a);
    }
    expect(line('rename'), allOf(contains('سارة'), contains('العائلة')));
  });
}
