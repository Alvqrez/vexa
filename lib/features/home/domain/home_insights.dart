import '../../../core/money/cash_money.dart';

/// What a "Para ti" card on Inicio talks about. The widget picks the icon,
/// colour and wording; this file only decides which cards apply and with
/// which figures.
enum HomeInsightKind {
  savingsGood,
  savingsStarted,
  overspending,
  topCategory,
  dailyAverage,
  weekDown,
  weekUp,
  projection,
  income,
}

class HomeInsight {
  const HomeInsight(this.kind, {this.amount = 0, this.percent = 0, this.label});

  final HomeInsightKind kind;

  /// The money figure the card quotes (already rounded to cents).
  final double amount;

  /// A whole percentage (savings rate, week-over-week change).
  final int percent;

  /// A name the card quotes (the top category).
  final String? label;
}

/// One movement, reduced to what the week comparison needs.
class InsightMovement {
  const InsightMovement({
    required this.date,
    required this.amount,
    required this.isIncome,
  });

  final DateTime date;
  final double amount;
  final bool isIncome;
}

/// Picks up to [max] insights for Inicio, in priority order.
///
/// * Savings: only money moved to the savings account counts; ≥ 20 % of
///   income is "good", anything above zero is "started". Without savings,
///   spending more than income is flagged instead.
/// * Week comparison: the last 7 days of this month against the 7 before,
///   shown only past −5 % or +10 % and when both weeks have spending.
/// * Nothing is produced from empty data: no income means no rate, no
///   spending means no daily average.
List<HomeInsight> buildHomeInsights({
  required double income,
  required double expenses,
  required double savedToAccount,
  required double dailyAvgExpense,
  required bool onTrack,
  required double predictedBalance,
  required Iterable<InsightMovement> movements,
  required DateTime now,
  String? topCategoryName,
  double topCategoryAmount = 0,
  int max = 5,
}) {
  final out = <HomeInsight>[];

  if (income > 0 && savedToAccount > 0) {
    final rate = savedToAccount / income;
    out.add(
      rate >= 0.2
          ? HomeInsight(
              HomeInsightKind.savingsGood,
              percent: (rate * 100).round(),
            )
          : HomeInsight(
              HomeInsightKind.savingsStarted,
              amount: roundCash(savedToAccount),
            ),
    );
  } else if (income > 0 && expenses > income) {
    out.add(const HomeInsight(HomeInsightKind.overspending));
  }

  if (topCategoryName != null && topCategoryAmount > 0) {
    out.add(
      HomeInsight(
        HomeInsightKind.topCategory,
        amount: roundCash(topCategoryAmount),
        label: topCategoryName,
      ),
    );
  }

  if (dailyAvgExpense > 0) {
    out.add(
      HomeInsight(
        HomeInsightKind.dailyAverage,
        amount: roundCash(dailyAvgExpense),
      ),
    );
  }

  final spending = movements.where((m) => !m.isIncome).toList();
  final thisWeek = sumCash(
    spending
        .where(
          (m) =>
              now.difference(m.date).inDays < 7 &&
              m.date.month == now.month &&
              m.date.year == now.year,
        )
        .map((m) => m.amount),
  );
  final lastWeek = sumCash(
    spending
        .where((m) {
          final d = now.difference(m.date).inDays;
          return d >= 7 && d < 14;
        })
        .map((m) => m.amount),
  );
  if (lastWeek > 0 && thisWeek > 0) {
    final delta = (thisWeek - lastWeek) / lastWeek;
    final pct = (delta * 100).abs().round();
    if (delta < -0.05) {
      out.add(HomeInsight(HomeInsightKind.weekDown, percent: pct));
    } else if (delta > 0.10) {
      out.add(HomeInsight(HomeInsightKind.weekUp, percent: pct));
    }
  }

  if (onTrack && predictedBalance > 0) {
    out.add(
      HomeInsight(
        HomeInsightKind.projection,
        amount: roundCash(predictedBalance),
      ),
    );
  }

  if (income > 0) {
    out.add(HomeInsight(HomeInsightKind.income, amount: roundCash(income)));
  }

  return out.take(max).toList();
}
