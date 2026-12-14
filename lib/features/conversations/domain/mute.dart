import 'package:intl/intl.dart';

enum MuteDuration { eightHours, oneWeek, always }

/// Mute lengths and labels. "Always" is stored as a far-future `mutedUntil`, so the rules and
/// the `notify` function need no special case.
abstract final class MutePolicy {
  static final forever = DateTime.utc(9999);

  static DateTime until(MuteDuration d, DateTime now) => switch (d) {
    MuteDuration.eightHours => now.add(const Duration(hours: 8)),
    MuteDuration.oneWeek => now.add(const Duration(days: 7)),
    MuteDuration.always => forever,
  };

  static String option(MuteDuration d) => switch (d) {
    MuteDuration.eightHours => '8 hours',
    MuteDuration.oneWeek => '1 week',
    MuteDuration.always => 'Always',
  };

  /// "Muted", "Muted until 20:30" (today) or "Muted until Mon 21 Dec".
  static String label(DateTime until, DateTime now) {
    if (until.year >= forever.year) return 'Muted';
    final local = until.toLocal();
    final today = now.toLocal();
    final sameDay =
        local.year == today.year &&
        local.month == today.month &&
        local.day == today.day;
    return 'Muted until ${sameDay ? DateFormat.Hm().format(local) : DateFormat('EEE d MMM').format(local)}';
  }
}
