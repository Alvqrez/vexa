import '../../../core/money/cash_money.dart';

/// One amount added to (or, if negative, taken from) a goal.
class GoalContribution {
  const GoalContribution({required this.date, required this.amount});

  final DateTime date;

  /// Exact to the cent.
  final double amount;

  Map<String, dynamic> toJson() => {
    'date': date.toIso8601String(),
    'cents': toCents(amount),
  };

  /// Null for a malformed entry (it is skipped, never guessed).
  static GoalContribution? fromJson(Object? json) {
    if (json is! Map) return null;
    final date = DateTime.tryParse('${json['date']}');
    final cents = json['cents'];
    if (date == null || cents is! int) return null;
    return GoalContribution(date: date, amount: fromCents(cents));
  }
}

const double _daysPerMonth = 365.25 / 12;

/// Months left until [deadline], counting a partial month as a whole one;
/// 0 when the deadline has passed.
int goalMonthsLeft(DateTime deadline, DateTime now) {
  final a = DateTime.utc(now.year, now.month, now.day);
  final b = DateTime.utc(deadline.year, deadline.month, deadline.day);
  final days = b.difference(a).inDays;
  if (days <= 0) return 0;
  return (days / _daysPerMonth).ceil();
}

/// What to save each month to reach [target] by [deadline], rounded up to
/// the cent so the plan never falls short. Null when the goal is reached or
/// the deadline has passed (there is no honest monthly figure then).
double? monthlySavingNeeded({
  required double current,
  required double target,
  required DateTime deadline,
  required DateTime now,
}) {
  final remaining = toCents(target) - toCents(current);
  if (remaining <= 0) return null;
  final months = goalMonthsLeft(deadline, now);
  if (months == 0) return null;
  return fromCents((remaining / months).ceil());
}

/// Savings already in the goal that have no recorded contribution (they
/// were added before the history existed, or by editing the goal). Never
/// negative.
double untrackedSavings(double current, Iterable<GoalContribution> log) {
  final diff = subtractCash(current, sumCash(log.map((c) => c.amount)));
  return diff > 0 ? diff : 0.0;
}
