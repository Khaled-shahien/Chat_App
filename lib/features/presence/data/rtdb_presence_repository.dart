import 'dart:async';
import 'dart:math';

import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';

import '../domain/presence.dart';
import '../domain/presence_repository.dart';

/// Presence over Realtime Database, as laid out in database.rules.json:
/// `/status/{uid}/sessions/{sid}` (online = any session), `/lastSeen/{uid}`, `/privacy/{uid}`,
/// `/typing/{typingKey}/{uid}`. Disconnect cleanup runs on the server via `onDisconnect`.
class RtdbPresenceRepository implements PresenceRepository {
  RtdbPresenceRepository(this._db);

  final FirebaseDatabase _db;
  final _sid = List.generate(
    16,
    (_) => Random.secure().nextInt(36).toRadixString(36),
  ).join();

  String? _uid;
  bool _active = true;
  bool _connected = false;
  StreamSubscription<DatabaseEvent>? _connSub;
  final _typingArmed = <String>{};

  DatabaseReference get _session => _db.ref('status/$_uid/sessions/$_sid');
  DatabaseReference get _lastSeen => _db.ref('lastSeen/$_uid');

  @override
  Future<void> connect(String uid) async {
    if (_uid == uid) return;
    await disconnect();
    _uid = uid;
    _connSub = _db.ref('.info/connected').onValue.listen((e) {
      _connected = e.snapshot.value == true;
      // After a reconnect the server has already run the onDisconnect handlers: re-arm them.
      if (_connected && _active) unawaited(_attach());
    });
  }

  Future<void> _attach() async {
    if (_uid == null) return;
    try {
      await _session.onDisconnect().remove();
      await _lastSeen.onDisconnect().set(ServerValue.timestamp);
      await _session.set({
        'connectedAt': ServerValue.timestamp,
        'platform': defaultTargetPlatform.name,
      });
    } catch (_) {
      // Signed out or offline: the next connection event retries.
    }
  }

  Future<void> _detach() async {
    if (_uid == null) return;
    try {
      await _session.onDisconnect().cancel();
      await _lastSeen.onDisconnect().cancel();
      await _session.remove();
      await _lastSeen.set(ServerValue.timestamp);
    } catch (_) {
      // Offline: the server-side onDisconnect handlers (if still armed) do the same.
    }
  }

  @override
  Future<void> setActive(bool active) async {
    if (_active == active) return;
    _active = active;
    if (!_connected) return;
    await (active ? _attach() : _detach());
  }

  @override
  Future<void> disconnect() async {
    await _connSub?.cancel();
    _connSub = null;
    if (_uid != null) {
      for (final key in _typingArmed) {
        await _db.ref('typing/$key/$_uid').remove().catchError((Object _) {});
      }
      await _detach();
    }
    _typingArmed.clear();
    _uid = null;
  }

  @override
  Stream<Presence> watch(String uid) {
    late final StreamController<Presence> c;
    var p = Presence.unknown;
    final subs = <StreamSubscription<DatabaseEvent>>[];
    void emit(Presence next) {
      p = next;
      c.add(p);
    }

    c = StreamController<Presence>(
      onListen: () {
        subs
          ..add(
            _db
                .ref('status/$uid/sessions')
                .onValue
                .listen(
                  (e) => emit(
                    p.copyWith(online: e.snapshot.exists, onlineHidden: false),
                  ),
                  // Permission denied: they hide their online status.
                  onError: (Object _) =>
                      emit(p.copyWith(online: false, onlineHidden: true)),
                ),
          )
          ..add(
            _db.ref('lastSeen/$uid').onValue.listen((e) {
              final v = e.snapshot.value;
              emit(
                Presence(
                  online: p.online,
                  onlineHidden: p.onlineHidden,
                  lastSeen: v is int
                      ? DateTime.fromMillisecondsSinceEpoch(v)
                      : null,
                ),
              );
            }, onError: (Object _) => emit(p.copyWith(lastSeenHidden: true))),
          );
      },
      onCancel: () async {
        for (final s in subs) {
          await s.cancel();
        }
      },
    );
    return c.stream.distinct();
  }

  @override
  Stream<PrivacySettings> watchPrivacy(String uid) => _db
      .ref('privacy/$uid')
      .onValue
      .map(
        (e) =>
            PrivacySettings.fromMap(e.snapshot.value as Map<Object?, Object?>?),
      );

  @override
  Future<void> setPrivacy(String uid, PrivacySettings settings) =>
      _db.ref('privacy/$uid').set(settings.toMap());

  @override
  Future<void> setTyping(
    String typingKey,
    String uid, {
    required bool typing,
  }) async {
    final ref = _db.ref('typing/$typingKey/$uid');
    if (!typing) {
      _typingArmed.remove(typingKey);
      await ref.onDisconnect().cancel();
      await ref.remove();
      return;
    }
    if (_typingArmed.add(typingKey)) await ref.onDisconnect().remove();
    await ref.set(ServerValue.timestamp);
  }

  @override
  Stream<Map<String, int>> watchTyping(String typingKey) =>
      _db.ref('typing/$typingKey').onValue.map((e) {
        final v = e.snapshot.value;
        if (v is! Map) return const <String, int>{};
        return {
          for (final entry in v.entries)
            if (entry.value is int) entry.key.toString(): entry.value as int,
        };
      });

  @override
  Stream<int> serverTimeOffset() => _db
      .ref('.info/serverTimeOffset')
      .onValue
      .map((e) => (e.snapshot.value as num?)?.toInt() ?? 0);
}
