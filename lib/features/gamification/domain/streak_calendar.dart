import 'models/streak.dart';

/// Days (1–31) of [year]/[month] with at least one of [dates].
Set<int> activeDaysInMonth(Iterable<DateTime> dates, int year, int month) => {
  for (final d in dates)
    if (d.year == year && d.month == month) d.day,
};

/// The month as calendar cells, weeks starting on Monday: `null` pads the
/// first and last week, the rest are day numbers. Length is a multiple of 7.
List<int?> monthGrid(int year, int month) {
  final first = DateTime(year, month);
  final days = DateTime(year, month + 1, 0).day;
  final lead = first.weekday - 1; // Monday = 1
  final cells = <int?>[
    for (var i = 0; i < lead; i++) null,
    for (var d = 1; d <= days; d++) d,
  ];
  while (cells.length % 7 != 0) {
    cells.add(null);
  }
  return cells;
}

/// The streak as it stands on [now]: the stored count only holds while the
/// last active day is today or yesterday; after a missed day it is 0 (the
/// stored value is only reset at the next recorded movement).
int currentStreakAt(Streak streak, DateTime now) {
  // UTC calendar dates: a daylight-saving change cannot shift the gap.
  final today = DateTime.utc(now.year, now.month, now.day);
  final last = DateTime.utc(
    streak.lastActiveDate.year,
    streak.lastActiveDate.month,
    streak.lastActiveDate.day,
  );
  final gap = today.difference(last).inDays;
  return gap <= 1 ? streak.currentStreak : 0;
}

/// Next milestone above [current] (7, 30, 100, 365, then every 365 days).
int nextStreakMilestone(int current) {
  for (final m in const [7, 30, 100, 365]) {
    if (current < m) return m;
  }
  return (current ~/ 365 + 1) * 365;
}
