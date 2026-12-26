/// Calendar days between [t] and today: 0 today, 1 yesterday. Counted on dates, so a day with
/// 23 or 25 hours is still one day.
int daysAgo(DateTime t, {DateTime? now}) {
  final n = (now ?? DateTime.now()).toLocal();
  final local = t.toLocal();
  return DateTime.utc(
    n.year,
    n.month,
    n.day,
  ).difference(DateTime.utc(local.year, local.month, local.day)).inDays;
}

bool isSameDay(DateTime a, DateTime b) => daysAgo(a, now: b) == 0;
