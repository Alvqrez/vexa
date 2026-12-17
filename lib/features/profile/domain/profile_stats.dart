import '../../../core/money/cash_money.dart';

/// This month's savings rate as a whole percentage: (income − expenses) ÷
/// income, floored at 0 and capped at 100. Null without income, so the
/// screen shows "—" instead of a misleading 0 %.
int? monthSavingsRatePercent({
  required double income,
  required double expenses,
}) {
  if (income <= 0) return null;
  final ratio = cashRatio(subtractCash(income, expenses), income) ?? 0;
  return (ratio * 100).round().clamp(0, 100);
}
