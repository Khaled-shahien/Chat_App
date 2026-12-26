import 'dart:math';

import 'package:chat/features/chat/domain/message.dart';
import 'package:chat/features/invites/domain/invite.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/texts.dart';

void main() {
  const code = 'Abcdefghij0123456789xy';

  test('new codes are 22 letters and digits, and differ', () {
    final a = InviteLinks.newCode(Random(1));
    expect(InviteLinks.isCode(a), isTrue);
    expect(InviteLinks.newCode(), isNot(InviteLinks.newCode()));
  });

  test('links round-trip; foreign or malformed input is refused', () {
    expect(
      InviteLinks.linkFor(code),
      'https://khaledshahien-chat-dev.web.app/join/$code',
    );
    expect(InviteLinks.parse(InviteLinks.linkFor(code)), code);
    expect(InviteLinks.parse('  ${InviteLinks.linkFor(code)}/ '), code);
    expect(InviteLinks.parse(code), code);
    expect(InviteLinks.parse('https://evil.example/join/$code'), isNull);
    expect(
      InviteLinks.parse('https://khaledshahien-chat-dev.web.app/x/$code'),
      isNull,
    );
    expect(
      InviteLinks.parse('https://khaledshahien-chat-dev.web.app/join/short'),
      isNull,
    );
    expect(InviteLinks.parse('hello'), isNull);
  });

  test('join line wording', () {
    const e = SystemEvent(action: 'join');
    expect(
      en.event(e, actor: 'me', actorName: 'Me', me: 'me'),
      'You joined via invite link',
    );
    expect(
      en.event(e, actor: 's', actorName: 'Sara Ali', me: 'me'),
      'Sara Ali joined via invite link',
    );
  });
}
