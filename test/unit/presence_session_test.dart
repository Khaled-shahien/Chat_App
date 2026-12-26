// The fakes stand in for Realtime Database classes that are marked as sealed.
// ignore_for_file: subtype_of_sealed_class
import 'dart:async';

import 'package:chat/features/presence/data/rtdb_presence_repository.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter_test/flutter_test.dart';

/// Writes in the order the app made them. While [offline] none is answered.
class _Db extends Fake implements FirebaseDatabase {
  final log = <String>[];
  final connected = StreamController<bool>.broadcast(sync: true);
  bool offline = false;
  final _waiting = <Completer<void>>[];

  Future<void> write(String what) {
    log.add(what);
    if (!offline) return Future.value();
    final c = Completer<void>();
    _waiting.add(c);
    return c.future;
  }

  void reconnect() {
    offline = false;
    for (final c in _waiting) {
      c.complete();
    }
    _waiting.clear();
    connected.add(true);
  }

  @override
  DatabaseReference ref([String? path]) => _Ref(this, path!);
}

class _Ref extends Fake implements DatabaseReference {
  _Ref(this.db, this.path);
  final _Db db;
  @override
  final String path;

  String get _name => path.replaceFirst(RegExp(r'sessions/.*'), 'session');

  @override
  Stream<DatabaseEvent> get onValue => db.connected.stream.map(_Event.new);
  @override
  OnDisconnect onDisconnect() => _OnDisconnect(db, _name);
  @override
  Future<void> set(Object? value) => db.write('set $_name');
  @override
  Future<void> remove() => db.write('remove $_name');
}

class _OnDisconnect extends Fake implements OnDisconnect {
  _OnDisconnect(this.db, this.name);
  final _Db db;
  final String name;

  @override
  Future<void> set(Object? value) => db.write('later set $name');
  @override
  Future<void> remove() => db.write('later remove $name');
  @override
  Future<void> cancel() => db.write('later cancel $name');
}

class _Event extends Fake implements DatabaseEvent {
  _Event(this.value);
  final bool value;
  @override
  DataSnapshot get snapshot => _Snapshot(value);
}

class _Snapshot extends Fake implements DataSnapshot {
  _Snapshot(this.value);
  @override
  final Object? value;
}

void main() {
  test('signing in again while the sign-out still waits for the server leaves '
      'me online', () async {
    final db = _Db();
    final presence = RtdbPresenceRepository(db);
    await presence.connect('me');
    db.connected.add(true);
    await pumpEventQueue();
    expect(db.log.last, 'set status/me/session');

    db.offline = true;
    db.connected.add(false);
    unawaited(presence.disconnect());
    await pumpEventQueue();
    await presence.connect('me');
    db.log.add('--- connected');
    db.reconnect();
    await pumpEventQueue();
    expect(
      db.log.sublist(db.log.indexOf('--- connected')),
      containsAllInOrder(['--- connected', 'set status/me/session']),
    );
    expect(db.log.last, 'set status/me/session');

    // And the app still knows who is signed in.
    await presence.setActive(false);
    expect(db.log, contains('remove status/me/session'));
    expect(db.log.last, 'set lastSeen/me');
  });

  test(
    'a session that was signed out while connecting does not come online',
    () async {
      final db = _Db()..offline = true;
      final presence = RtdbPresenceRepository(db);
      await presence.connect('me');
      db.connected.add(true);
      await pumpEventQueue();
      unawaited(presence.disconnect());
      db.reconnect();
      await pumpEventQueue();
      expect(db.log, isNot(contains('set status/me/session')));
    },
  );
}
