import 'models/transaction.dart';

/// Month-to-date income change versus the same span of the previous month,
/// as a percentage (e.g. 12.5 means +12.5 %).
///
/// Both windows cover whole calendar days 1…D, where D is today's day of the
/// month (clamped to the previous month's length, so 31 March compares with
/// 1–28/29 February). Comparing a partial current month against a *complete*
/// previous month — what the badge did before — biases the figure downward
/// for most of the month.
///
/// Returns null when the previous window has no income (no meaningful base),
/// rather than an infinite or misleading percentage.
double? incomeChangeMonthToDate(
  Iterable<Transaction> transactions, {
  required DateTime now,
}) {
  final day = now.day;
  final currentStart = DateTime(now.year, now.month, 1);
  final currentEnd = DateTime(now.year, now.month, day + 1); // exclusive

  final prevStart = DateTime(now.year, now.month - 1, 1);
  final prevLength = DateTime(now.year, now.month, 0).day;
  final prevDay = day < prevLength ? day : prevLength;
  final prevEnd = DateTime(prevStart.year, prevStart.month, prevDay + 1);

  bool within(DateTime d, DateTime start, DateTime endExclusive) =>
      !d.isBefore(start) && d.isBefore(endExclusive);

  var current = 0.0;
  var previous = 0.0;
  for (final t in transactions) {
    if (!t.isIncome) continue;
    if (within(t.date, currentStart, currentEnd)) {
      current += t.amount;
    } else if (within(t.date, prevStart, prevEnd)) {
      previous += t.amount;
    }
  }
  if (previous <= 0) return null;
  return (current - previous) / previous * 100;
}
