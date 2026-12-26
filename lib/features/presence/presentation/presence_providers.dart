import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/backend_config.dart';
import '../../../core/local_backend.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/rtdb_presence_repository.dart';
import '../domain/presence.dart';
import '../../safety/presentation/safety_providers.dart';
import '../domain/presence_repository.dart';

final firebaseDatabaseProvider = Provider<FirebaseDatabase>((ref) {
  final db = FirebaseDatabase.instanceFor(
    app: Firebase.app(),
    databaseURL: BackendConfig.realtimeDatabaseUrl,
  );
  if (LocalBackend.enabled) {
    db.useDatabaseEmulator(LocalBackend.host, LocalBackend.databasePort);
  }
  return db;
});

final presenceRepositoryProvider = Provider<PresenceRepository>(
  (ref) => RtdbPresenceRepository(ref.watch(firebaseDatabaseProvider)),
);

final presenceProvider = StreamProvider.autoDispose.family<Presence, String>((
  ref,
  uid,
) {
  // Re-subscribe at once when I block or unblock this person (the rules change what I may read).
  ref.watch(blockedUidsProvider.select((b) => b.value?.contains(uid)));
  return ref.watch(presenceRepositoryProvider).watch(uid);
});

final myPrivacyProvider = StreamProvider.autoDispose<PrivacySettings>(
  (ref) => ref
      .watch(presenceRepositoryProvider)
      .watchPrivacy(ref.watch(currentUidProvider)),
);

/// Local clock source; tests replace it.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Who is typing in a conversation (uids, excluding me). Re-evaluated every second while
/// anyone is typing, so an entry from a crashed client expires without a new event.
final typingUsersProvider = StreamProvider.autoDispose
    .family<List<String>, String>((ref, typingKey) {
      if (typingKey.length < 22) return Stream.value(const []);
      final repo = ref.watch(presenceRepositoryProvider);
      final me = ref.watch(currentUidProvider);
      final now = ref.watch(clockProvider);
      final out = StreamController<List<String>>();
      var raw = const <String, int>{};
      var offset = 0;
      List<String>? last;
      Timer? ticker;

      void recompute() {
        final active = TypingPolicy.activeTypers(
          raw,
          serverNowMs: now().millisecondsSinceEpoch + offset,
          me: me,
        );
        if (last == null || last!.join(',') != active.join(',')) {
          last = active;
          out.add(active);
        }
        if (active.isEmpty) {
          ticker?.cancel();
          ticker = null;
        } else {
          ticker ??= Timer.periodic(
            const Duration(seconds: 1),
            (_) => recompute(),
          );
        }
      }

      final subs = [
        repo.serverTimeOffset().listen((o) {
          offset = o;
          recompute();
        }, onError: (Object _) {}),
        repo.watchTyping(typingKey).listen((r) {
          raw = r;
          recompute();
        }, onError: (Object _) => out.add(const [])),
      ];
      ref.onDispose(() {
        ticker?.cancel();
        for (final s in subs) {
          unawaited(s.cancel());
        }
        unawaited(out.close());
      });
      return out.stream;
    });

/// Sends my typing state for one conversation: on at the first keystroke, refreshed at most
/// every [TypingPolicy.refreshEvery], off after [TypingPolicy.idleStop] idle, on send, or on leave.
class TypingSender {
  TypingSender({
    required Future<void> Function({required bool typing}) write,
    DateTime Function() now = DateTime.now,
  }) : _write = write, // ignore: prefer_initializing_formals
       _now = now; // ignore: prefer_initializing_formals

  final Future<void> Function({required bool typing}) _write;
  final DateTime Function() _now;
  DateTime? _lastSent;
  Timer? _idle;

  bool get isTyping => _lastSent != null;

  void onTextChanged(String text) {
    if (text.trim().isEmpty) {
      stop();
      return;
    }
    final t = _now();
    if (_lastSent == null ||
        t.difference(_lastSent!) >= TypingPolicy.refreshEvery) {
      _lastSent = t;
      unawaited(_write(typing: true).catchError((Object _) {}));
    }
    _idle?.cancel();
    _idle = Timer(TypingPolicy.idleStop, stop);
  }

  void stop() {
    _idle?.cancel();
    _idle = null;
    if (_lastSent == null) return;
    _lastSent = null;
    unawaited(_write(typing: false).catchError((Object _) {}));
  }
}
