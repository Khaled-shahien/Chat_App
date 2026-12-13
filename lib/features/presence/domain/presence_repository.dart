import 'presence.dart';

abstract interface class PresenceRepository {
  /// Starts publishing my presence for [uid]; sessions survive reconnects via `onDisconnect`.
  Future<void> connect(String uid);

  /// Foreground (true) shows me online; background (false) ends the session and stamps last seen.
  Future<void> setActive(bool active);

  /// Ends my session while I am still signed in (the rules need auth to delete it).
  Future<void> disconnect();

  Stream<Presence> watch(String uid);

  /// Mirrors my Firestore block list into `blocks/{me}`, which the database rules use to hide
  /// presence and last seen between me and the people I blocked (both ways).
  Future<void> syncBlocks(String me, Set<String> blocked);

  Stream<PrivacySettings> watchPrivacy(String uid);
  Future<void> setPrivacy(String uid, PrivacySettings settings);

  /// Sets or clears my typing entry under the conversation's secret typing key.
  Future<void> setTyping(String typingKey, String uid, {required bool typing});

  /// Raw `uid -> server ms` typing entries of a conversation.
  Stream<Map<String, int>> watchTyping(String typingKey);

  /// Server clock minus local clock, in ms, for comparing typing timestamps.
  Stream<int> serverTimeOffset();
}
