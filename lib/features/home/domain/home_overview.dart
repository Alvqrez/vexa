import '../../../core/money/cash_money.dart';

/// Pure figures behind the redesigned Inicio. No widgets, no providers —
/// unit-tested in `test/home_overview_test.dart`.

/// Net worth shown on Inicio: cash accounts + investments − what the user
/// owes (active "me prestaron" loans). Money lent to others is not added:
/// it is a receivable the user may not recover, so the figure stays
/// conservative. Exact to the cent.
double netWorthTotal({
  required double cash,
  double? investments,
  double debts = 0,
}) => subtractCash(addCash(cash, investments ?? 0), debts < 0 ? 0 : debts);

/// What the month's pace bar measures against.
enum PaceBasis {
  /// The sum of the user's category budgets.
  budget,

  /// This month's income (no budgets set).
  income,

  /// Neither budgets nor income: the bar is not shown.
  none,
}

class MonthPace {
  const MonthPace({
    required this.basis,
    required this.spent,
    required this.limit,
    required this.dayFraction,
    required this.daysLeft,
  });

  final PaceBasis basis;
  final double spent;

  /// Budget total or income; `null` when [basis] is [PaceBasis.none].
  final double? limit;

  /// How far through the month today is (0–1, today counted as elapsed).
  final double dayFraction;

  /// Days left after today.
  final int daysLeft;

  /// Spent / limit. May exceed 1 (overspent). `null` without a limit.
  double? get fraction => limit == null || limit! <= 0 ? null : spent / limit!;

  /// Limit − spent (negative when overspent). `null` without a limit.
  double? get remaining => limit == null ? null : subtractCash(limit!, spent);

  /// True when spending runs ahead of the calendar.
  bool get ahead => fraction != null && fraction! > dayFraction;
}

MonthPace computeMonthPace({
  required double income,
  required double expenses,
  required double budgetLimit,
  required DateTime now,
}) {
  final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
  final dayFraction = now.day / daysInMonth;
  final daysLeft = daysInMonth - now.day;
  final PaceBasis basis;
  final double? limit;
  if (budgetLimit > 0) {
    basis = PaceBasis.budget;
    limit = budgetLimit;
  } else if (income > 0) {
    basis = PaceBasis.income;
    limit = income;
  } else {
    basis = PaceBasis.none;
    limit = null;
  }
  return MonthPace(
    basis: basis,
    spent: expenses,
    limit: limit,
    dayFraction: dayFraction,
    daysLeft: daysLeft,
  );
}

/// Kind of a scheduled money movement in "Próximos 7 días".
enum UpcomingKind { subscription, recurring, loanPayment, loanCollection }

class UpcomingItem {
  const UpcomingItem({
    required this.kind,
    required this.title,
    required this.date,
    required this.amount,
    required this.isIncome,
  });

  final UpcomingKind kind;
  final String title;
  final DateTime date;
  final double amount;
  final bool isIncome;
}

/// Items dated from today (inclusive) through [days] days ahead, sorted by
/// date then title. Past-due items are not listed here (they belong to
/// their own screens' overdue states).
List<UpcomingItem> upcomingWithin(
  Iterable<UpcomingItem> items, {
  required DateTime now,
  int days = 7,
}) {
  final today = DateTime(now.year, now.month, now.day);
  final end = today.add(Duration(days: days + 1));
  final list =
      items.where((i) {
        final d = DateTime(i.date.year, i.date.month, i.date.day);
        return !d.isBefore(today) && d.isBefore(end);
      }).toList()..sort((a, b) {
        final c = a.date.compareTo(b.date);
        return c != 0 ? c : a.title.compareTo(b.title);
      });
  return list;
}

/// Label for a day relative to [now]: "Hoy", "Mañana" or "Lun 15".
String relativeDayLabel(DateTime date, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final d = DateTime(date.year, date.month, date.day);
  final diff = d.difference(today).inDays;
  if (diff == 0) return 'Hoy';
  if (diff == 1) return 'Mañana';
  if (diff == -1) return 'Ayer';
  const wd = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
  return '${wd[d.weekday - 1]} ${d.day}';
}
