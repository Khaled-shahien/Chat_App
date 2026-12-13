import 'package:intl/intl.dart';

/// What I may see of another user's presence. Hidden fields come from their privacy choice
/// (the database rules deny the read), so the UI shows nothing rather than a wrong value.
class Presence {
  const Presence({
    this.online = false,
    this.lastSeen,
    this.onlineHidden = false,
    this.lastSeenHidden = false,
  });

  final bool online;
  final DateTime? lastSeen;
  final bool onlineHidden;
  final bool lastSeenHidden;

  static const unknown = Presence();

  Presence copyWith({
    bool? online,
    DateTime? lastSeen,
    bool? onlineHidden,
    bool? lastSeenHidden,
  }) => Presence(
    online: online ?? this.online,
    lastSeen: lastSeen ?? this.lastSeen,
    onlineHidden: onlineHidden ?? this.onlineHidden,
    lastSeenHidden: lastSeenHidden ?? this.lastSeenHidden,
  );

  @override
  bool operator ==(Object other) =>
      other is Presence &&
      other.online == online &&
      other.lastSeen == lastSeen &&
      other.onlineHidden == onlineHidden &&
      other.lastSeenHidden == lastSeenHidden;

  @override
  int get hashCode =>
      Object.hash(online, lastSeen, onlineHidden, lastSeenHidden);
}

/// Mirrors `/privacy/{uid}` in database.rules.json: `everyone` or `nobody`.
class PrivacySettings {
  const PrivacySettings({this.showOnline = true, this.showLastSeen = true});

  final bool showOnline;
  final bool showLastSeen;

  factory PrivacySettings.fromMap(Map<Object?, Object?>? m) => PrivacySettings(
    showOnline: m?['online'] != 'nobody',
    showLastSeen: m?['lastSeen'] != 'nobody',
  );

  Map<String, String> toMap() => {
    'online': showOnline ? 'everyone' : 'nobody',
    'lastSeen': showLastSeen ? 'everyone' : 'nobody',
  };

  @override
  bool operator ==(Object other) =>
      other is PrivacySettings &&
      other.showOnline == showOnline &&
      other.showLastSeen == showLastSeen;

  @override
  int get hashCode => Object.hash(showOnline, showLastSeen);
}

/// Header line for a direct chat: "online", "last seen …", or null when nothing may be shown.
String? presenceLabel(Presence p, {DateTime? now}) {
  if (p.online && !p.onlineHidden) return 'online';
  final seen = p.lastSeen;
  if (seen == null || p.lastSeenHidden) return null;
  final n = now ?? DateTime.now();
  final local = seen.toLocal();
  final days = DateTime(
    n.year,
    n.month,
    n.day,
  ).difference(DateTime(local.year, local.month, local.day)).inDays;
  final time = DateFormat.Hm().format(local);
  if (days <= 0) return 'last seen today at $time';
  if (days == 1) return 'last seen yesterday at $time';
  if (days < 7) return 'last seen ${DateFormat.EEEE().format(local)} at $time';
  return 'last seen ${DateFormat.yMMMd().format(local)}';
}

/// Timing for typing indicators (REALTIME_CHAT_ARCHITECTURE.md §5).
abstract final class TypingPolicy {
  /// Refresh my typing timestamp at most this often while I keep typing.
  static const refreshEvery = Duration(seconds: 3);

  /// Clear my indicator after this long without a keystroke.
  static const idleStop = Duration(seconds: 4);

  /// Ignore entries older than this (a client that crashed or lost its connection).
  static const staleAfter = Duration(seconds: 6);

  /// Users typing now, oldest first, excluding [me]. [serverNowMs] is the estimated server time.
  static List<String> activeTypers(
    Map<String, int> raw, {
    required int serverNowMs,
    required String me,
  }) {
    final active =
        raw.entries
            .where(
              (e) =>
                  e.key != me &&
                  serverNowMs - e.value < staleAfter.inMilliseconds,
            )
            .toList()
          ..sort((a, b) => a.value.compareTo(b.value));
    return [for (final e in active) e.key];
  }

  /// "typing…" for a direct chat; names for a group.
  static String? label(List<String> names, {required bool group}) {
    if (names.isEmpty) return null;
    if (!group) return 'typing…';
    return switch (names.length) {
      1 => '${names[0]} is typing…',
      2 => '${names[0]} and ${names[1]} are typing…',
      _ => '${names.length} people are typing…',
    };
  }
}
