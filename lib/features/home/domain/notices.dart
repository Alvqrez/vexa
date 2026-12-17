import '../../../core/money/cash_money.dart';
import 'home_overview.dart';

/// What a notice in the bell sheet is about.
enum NoticeKind {
  onTrack,
  offTrack,
  budgetWarning,
  budgetReached,
  budgetOver,
  upcomingPayment,
  upcomingIncome,
}

/// Where a notice is listed: "Hoy" or "Esta semana".
enum NoticeGroup { today, week }

class Notice {
  const Notice({
    required this.id,
    required this.kind,
    required this.group,
    required this.title,
    this.amount,
    this.percent,
    this.date,
  });

  /// Stable while the situation lasts, so a dismissal sticks: the prediction
  /// per day, a budget per level per month, a payment per date.
  final String id;
  final NoticeKind kind;
  final NoticeGroup group;

  /// The subject: a budget name, a payment title, or empty for the
  /// prediction.
  final String title;

  /// Money the notice quotes (predicted savings, budget spent, payment).
  final double? amount;

  /// Budget use as a whole percentage.
  final int? percent;

  /// The payment's date.
  final DateTime? date;
}

/// A budget reduced to what the notices need.
class BudgetSnapshot {
  const BudgetSnapshot({
    required this.id,
    required this.name,
    required this.spent,
    required this.limit,
  });

  final String id;
  final String name;
  final double spent;
  final double limit;
}

String _day(DateTime d) =>
    '${d.year}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';

/// Builds the bell's notices from real data only.
///
/// * Prediction: only once there are movements this month.
/// * Budgets with a positive limit: 80 % or more is a warning, exactly the
///   limit is "reached", above it is "over".
/// * Scheduled movements from [upcoming] (already limited to the coming
///   days): today's go under "Hoy", the rest under "Esta semana".
List<Notice> buildNotices({
  required DateTime now,
  required bool hasMovementsThisMonth,
  required bool onTrack,
  required double predictedSavings,
  required Iterable<BudgetSnapshot> budgets,
  required Iterable<UpcomingItem> upcoming,
}) {
  final today = <Notice>[];
  final week = <Notice>[];
  final month = '${now.year}${now.month.toString().padLeft(2, '0')}';

  if (hasMovementsThisMonth) {
    today.add(
      Notice(
        id: 'pred-${onTrack ? 'on' : 'off'}-${_day(now)}',
        kind: onTrack ? NoticeKind.onTrack : NoticeKind.offTrack,
        group: NoticeGroup.today,
        title: '',
        amount: onTrack && predictedSavings > 0
            ? roundCash(predictedSavings)
            : null,
      ),
    );
  }

  final alerts = <(int, Notice)>[];
  for (final b in budgets) {
    if (b.limit <= 0) continue;
    final ratio = cashRatio(b.spent, b.limit) ?? 0;
    final spentC = toCents(b.spent);
    final limitC = toCents(b.limit);
    final NoticeKind kind;
    final int rank;
    if (spentC > limitC) {
      kind = NoticeKind.budgetOver;
      rank = 0;
    } else if (spentC == limitC) {
      kind = NoticeKind.budgetReached;
      rank = 1;
    } else if (ratio >= 0.8) {
      kind = NoticeKind.budgetWarning;
      rank = 2;
    } else {
      continue;
    }
    alerts.add((
      rank,
      Notice(
        id: 'budget-${b.id}-${kind.name}-$month',
        kind: kind,
        group: NoticeGroup.today,
        title: b.name,
        amount: roundCash(b.spent),
        percent: (ratio * 100).round(),
      ),
    ));
  }
  alerts.sort((a, b) => a.$1.compareTo(b.$1));
  today.addAll(alerts.map((a) => a.$2));

  final todayKey = _day(now);
  final sorted = [...upcoming]..sort((a, b) => a.date.compareTo(b.date));
  for (final u in sorted) {
    final n = Notice(
      id: 'up-${u.kind.name}-${u.title}-${_day(u.date)}',
      kind: u.isIncome ? NoticeKind.upcomingIncome : NoticeKind.upcomingPayment,
      group: _day(u.date) == todayKey ? NoticeGroup.today : NoticeGroup.week,
      title: u.title,
      amount: roundCash(u.amount),
      date: u.date,
    );
    (n.group == NoticeGroup.today ? today : week).add(n);
  }

  return [...today, ...week];
}
