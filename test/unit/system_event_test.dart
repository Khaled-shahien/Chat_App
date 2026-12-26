import 'package:chat/features/chat/domain/message.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/texts.dart';

void main() {
  String line(
    String action, {
    String actor = 'a',
    String? target,
    String? name,
    AppLocalizations? texts,
  }) => (texts ?? en).event(
    SystemEvent(action: action, target: target, name: name),
    actor: actor,
    actorName: 'Sara',
    me: 'me',
    targetName: 'Omar',
  );

  test('describes each event from my point of view', () {
    expect(line('add', target: 'o'), 'Sara added Omar');
    expect(line('add', target: 'me'), 'Sara added you');
    expect(line('add', actor: 'me', target: 'o'), 'You added Omar');
    expect(line('remove', target: 'o'), 'Sara removed Omar');
    expect(line('remove', target: 'a'), 'Sara left');
    expect(line('remove', actor: 'me', target: 'me'), 'You left');
    expect(line('promote', target: 'me'), 'Sara made you an admin');
    expect(line('demote', target: 'o'), 'Sara removed Omar as admin');
    expect(line('owner', target: 'o'), 'Sara made Omar the group owner');
    expect(
      line('rename', name: 'Crew'),
      'Sara changed the group name to "Crew"',
    );
    expect(line('photo'), 'Sara changed the group photo');
    expect(line('photo_removed', actor: 'me'), 'You removed the group photo');
    expect(line('mystery'), 'Sara updated the group');
  });

  test('parses only well-formed events', () {
    expect(SystemEvent.fromMap({'action': 'add', 'target': 'o'})?.target, 'o');
    expect(SystemEvent.fromMap({'target': 'o'}), isNull);
    expect(SystemEvent.fromMap('add'), isNull);
    expect(const SystemEvent(action: 'rename', name: 'X').toMap(), {
      'action': 'rename',
      'name': 'X',
    });
  });
}
