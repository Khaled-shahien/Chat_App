import 'dart:async';
import 'dart:math';

import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';

import '../domain/presence.dart';
import '../domain/presence_repository.dart';
import '../../safety/domain/safety.dart';

/// Presence over Realtime Database, as laid out in database.rules.json:
/// `/status/{uid}/sessions/{sid}` (online = any session), `/lastSeen/{uid}`, `/privacy/{uid}`,
/// `/typing/{typingKey}/{uid}`. Disconnect cleanup runs on the server via `onDisconnect`.
class RtdbPresenceRepository implements PresenceRepository {
  RtdbPresenceRepository(
    this._db, {
    this.retryHiddenAfter = const Duration(seconds: 20),
  });

  final FirebaseDatabase _db;

  /// A denied read (privacy "nobody" or a block) cancels the listener for good, so it is retried
  /// on this timer; when the other person shows their status again or lifts a block, it reappears.
  final Duration retryHiddenAfter;
  final _sid = List.generate(
    16,
    (_) => Random.secure().nextInt(36).toRadixString(36),
  ).join();

  String? _uid;
  bool _active = true;
  bool _connected = false;
  StreamSubscription<DatabaseEvent>? _connSub;
  final _typingArmed = <String>{};

  DatabaseReference _session(String uid) =>
      _db.ref('status/$uid/sessions/$_sid');
  DatabaseReference _lastSeen(String uid) => _db.ref('lastSeen/$uid');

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
    final uid = _uid;
    if (uid == null) return;
    try {
      await _session(uid).onDisconnect().remove();
      await _lastSeen(uid).onDisconnect().set(ServerValue.timestamp);
      // Signed out while waiting: this session must not come back online.
      if (_uid != uid) return;
      await _session(uid).set({
        'connectedAt': ServerValue.timestamp,
        'platform': defaultTargetPlatform.name,
      });
    } catch (_) {
      // Signed out or offline: the next connection event retries.
    }
  }

  /// All at once: the server applies writes in the order they were made, so nothing written
  /// after this call (signing in again) can be undone by it.
  Future<void> _detach(String uid) async {
    try {
      await Future.wait([
        _session(uid).onDisconnect().cancel(),
        _lastSeen(uid).onDisconnect().cancel(),
        _session(uid).remove(),
        _lastSeen(uid).set(ServerValue.timestamp),
      ]);
    } catch (_) {
      // Offline: the server-side onDisconnect handlers (if still armed) do the same.
    }
  }

  @override
  Future<void> setActive(bool active) async {
    if (_active == active) return;
    _active = active;
    if (!_connected) return;
    final uid = _uid;
    if (uid == null) return;
    await (active ? _attach() : _detach(uid));
  }

  @override
  Future<void> disconnect() async {
    final uid = _uid;
    final conn = _connSub;
    final typing = {..._typingArmed};
    // Cleared before the first wait: without a connection the server answers only later, and
    // somebody may have signed in again by then.
    _uid = null;
    _connSub = null;
    _typingArmed.clear();
    unawaited(conn?.cancel());
    if (uid == null) return;
    await Future.wait([
      for (final key in typing)
        _db.ref('typing/$key/$uid').remove().catchError((Object _) {}),
      _detach(uid),
    ]);
  }

  @override
  Stream<Presence> watch(String uid) {
    late final StreamController<Presence> c;
    var p = Presence.unknown;
    StreamSubscription<DatabaseEvent>? status;
    StreamSubscription<DatabaseEvent>? lastSeen;
    final timers = <Timer>[];
    void emit(Presence next) {
      p = next;
      c.add(p);
    }

    void retry(void Function() listen) {
      if (c.hasListener) timers.add(Timer(retryHiddenAfter, listen));
    }

    void listenStatus() {
      status = _db
          .ref('status/$uid/sessions')
          .onValue
          .listen(
            (e) => emit(
              p.copyWith(online: e.snapshot.exists, onlineHidden: false),
            ),
            // Permission denied: they hide their online status, or one of us blocked the other.
            onError: (Object _) {
              emit(p.copyWith(online: false, onlineHidden: true));
              retry(listenStatus);
            },
          );
    }

    void listenLastSeen() {
      lastSeen = _db
          .ref('lastSeen/$uid')
          .onValue
          .listen(
            (e) {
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
            },
            onError: (Object _) {
              emit(p.copyWith(lastSeenHidden: true));
              retry(listenLastSeen);
            },
          );
    }

    c = StreamController<Presence>(
      onListen: () {
        listenStatus();
        listenLastSeen();
      },
      onCancel: () async {
        for (final t in timers) {
          t.cancel();
        }
        await status?.cancel();
        await lastSeen?.cancel();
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
  Future<void> syncBlocks(String me, Set<String> blocked) async {
    final ref = _db.ref('blocks/$me');
    final snap = await ref.get();
    final current = <String>{
      if (snap.value case final Map<Object?, Object?> m)
        ...m.keys.cast<String>(),
    };
    final update = BlockPolicy.mirrorUpdate(current, blocked);
    // Per-child update: the rules grant writes on `blocks/{me}/{other}`, not on the parent.
    if (update.isNotEmpty) await ref.update(update);
  }

  @override
  Stream<int> serverTimeOffset() => _db
      .ref('.info/serverTimeOffset')
      .onValue
      .map((e) => (e.snapshot.value as num?)?.toInt() ?? 0);
}
