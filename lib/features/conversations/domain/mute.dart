enum MuteDuration { eightHours, oneWeek, always }

/// Mute lengths. "Always" is stored as a far-future `mutedUntil`, so the rules and the
/// `notify` function need no special case.
abstract final class MutePolicy {
  static final forever = DateTime.utc(9999);

  static DateTime until(MuteDuration d, DateTime now) => switch (d) {
    MuteDuration.eightHours => now.add(const Duration(hours: 8)),
    MuteDuration.oneWeek => now.add(const Duration(days: 7)),
    MuteDuration.always => forever,
  };
}
