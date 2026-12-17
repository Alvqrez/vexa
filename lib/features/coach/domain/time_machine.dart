import 'dart:math' as math;

import '../../../core/money/cash_money.dart';

/// Horizons shown on the Time Machine timeline (years from today).
const List<int> kTimeMachineYears = [1, 3, 5, 10, 20];

/// What [amount] would grow to after [years] at [annualRate] compounded once
/// a year, rounded to the cent. An illustration of opportunity cost, not a
/// forecast: real returns vary and can be negative.
double compoundValue(double amount, double annualRate, int years) {
  if (amount <= 0 || years <= 0) return amount <= 0 ? 0 : roundCash(amount);
  return roundCash(amount * math.pow(1 + annualRate, years).toDouble());
}

/// Growth over the original amount as a whole percentage; null without an
/// amount (no meaningful ratio).
int? growthPercent(double amount, double futureValue) {
  final r = cashRatio(subtractCash(futureValue, amount), amount);
  return r == null ? null : (r * 100).round();
}
