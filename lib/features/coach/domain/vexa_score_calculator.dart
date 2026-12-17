import '../../home/domain/models/transaction.dart';
import 'models/vexa_score.dart';

/// Pure Vexa Score computation (0–100). Extracted verbatim from
/// `vexaScoreProvider` so the methodology is testable and documented in one
/// place; behaviour is unchanged. See docs/architecture/FINANCIAL_RULES.md.
///
/// Factors and weights:
/// 1. Ahorro (25 %) — max(net, savings transfers) / income, target 20 %.
/// 2. Presupuesto (25 %) — mean adherence of budgets with limit > 0
///    (≤80 % used → 100; 80–100 % → 100…60; >100 % → 60…0). Without budgets,
///    (1 − expenses/income), or 40 when there is no income.
/// 3. Consistencia (20 %) — distinct days with records in the last 30 days;
///    12 days = 100.
/// 4. Control de excesos (15 %) — current-month expense days above
///    2.5 × the median day and above 50; −25 per such day (needs ≥3 days).
/// 5. Salud general (15 %) — income > 0 (+40), income ≥ expenses (+35),
///    savings transfers > 0 (+25).
///
/// [budgets] are (spent, limit) pairs for the current month.
VexaScore computeVexaScore({
  required double income,
  required double expenses,
  required double savings,
  required List<Transaction> transactions,
  required List<({double spent, double limit})> budgets,
  required DateTime now,
}) {
  if (transactions.isEmpty) return VexaScore.empty;

  // 1. Ahorro
  double savingsScore;
  if (income > 0) {
    final net = (income - expenses).clamp(0.0, double.infinity);
    final effectiveSavings = savings > net ? savings : net;
    savingsScore = ((effectiveSavings / income) / 0.20 * 100).clamp(0.0, 100.0);
  } else {
    savingsScore = 0;
  }

  // 2. Presupuesto — raw ratio (not clamped) so overspending is penalised.
  double budgetScore;
  final active = budgets.where((b) => b.limit > 0).toList();
  if (active.isNotEmpty) {
    var total = 0.0;
    for (final b in active) {
      final ratio = b.spent / b.limit;
      if (ratio <= 0.8) {
        total += 100;
      } else if (ratio <= 1.0) {
        total += 100 - (ratio - 0.8) * 200; // 100 → 60
      } else {
        total += (60 - (ratio - 1.0) * 120).clamp(0.0, 60.0); // 60 → 0
      }
    }
    budgetScore = total / active.length;
  } else {
    budgetScore = income > 0
        ? ((1 - expenses / income) * 100).clamp(0.0, 100.0)
        : 40;
  }

  // 3. Consistencia
  final thirtyAgo = now.subtract(const Duration(days: 30));
  final activeDays = transactions
      .where((t) => t.date.isAfter(thirtyAgo))
      .map((t) => '${t.date.year}-${t.date.month}-${t.date.day}')
      .toSet()
      .length;
  final consistencyScore = (activeDays / 12 * 100).clamp(0.0, 100.0);

  // 4. Control de excesos
  final dayTotals = <String, double>{};
  for (final t in transactions) {
    if (t.isIncome) continue;
    if (t.date.month != now.month || t.date.year != now.year) continue;
    final key = '${t.date.day}';
    dayTotals[key] = (dayTotals[key] ?? 0) + t.amount;
  }
  double excessScore = 100;
  if (dayTotals.length >= 3) {
    final values = dayTotals.values.toList()..sort();
    final median = values[values.length ~/ 2];
    if (median > 0) {
      final excessDays = values.where((v) => v > median * 2.5 && v > 50).length;
      excessScore = (100.0 - excessDays * 25).clamp(0.0, 100.0);
    }
  }

  // 5. Salud general
  double healthScore = 0;
  if (income > 0) healthScore += 40;
  if (income >= expenses) healthScore += 35;
  if (savings > 0) healthScore += 25;

  final score =
      (savingsScore * 0.25 +
              budgetScore * 0.25 +
              consistencyScore * 0.20 +
              excessScore * 0.15 +
              healthScore * 0.15)
          .clamp(0.0, 100.0);

  return VexaScore(
    score: score,
    savingsScore: savingsScore,
    budgetScore: budgetScore,
    consistencyScore: consistencyScore,
    excessScore: excessScore,
    healthScore: healthScore,
    hasData: true,
  );
}
