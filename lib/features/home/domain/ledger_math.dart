import '../../../core/money/cash_money.dart';
import 'models/transaction.dart';

/// Pure aggregation over the cash ledger. Every sum is accumulated in integer
/// cents and converted to a canonical double once, so totals are exact
/// (0.10 + 0.20 is 0.30, and 10 000 additions do not drift).
///
/// Transfers between the user's own accounts are not transactions (they
/// only move balances), so nothing here can count them as income/expense.

/// Income, expenses and expense breakdown of one calendar month.
class PeriodStats {
  const PeriodStats({
    required this.income,
    required this.expenses,
    required this.breakdown,
    required this.subBreakdown,
  });

  final double income;
  final double expenses;

  /// Expenses by category id.
  final Map<String, double> breakdown;

  /// Expenses by category id → subcategory id ('' = no subcategory).
  final Map<String, Map<String, double>> subBreakdown;

  /// income − expenses, exact.
  double get net => subtractCash(income, expenses);

  static const empty = PeriodStats(
    income: 0,
    expenses: 0,
    breakdown: {},
    subBreakdown: {},
  );
}

PeriodStats computePeriodStats(
  Iterable<Transaction> transactions, {
  required int year,
  required int month,
}) {
  var income = 0;
  var expenses = 0;
  final breakdown = <String, int>{};
  final sub = <String, Map<String, int>>{};
  for (final t in transactions) {
    if (t.date.year != year || t.date.month != month) continue;
    final c = toCents(t.amount);
    if (t.isIncome) {
      income += c;
    } else {
      expenses += c;
      breakdown[t.category] = (breakdown[t.category] ?? 0) + c;
      final s = sub.putIfAbsent(t.category, () => {});
      final key = t.subcategoryId ?? '';
      s[key] = (s[key] ?? 0) + c;
    }
  }
  return PeriodStats(
    income: fromCents(income),
    expenses: fromCents(expenses),
    breakdown: breakdown.map((k, v) => MapEntry(k, fromCents(v))),
    subBreakdown: sub.map(
      (k, m) => MapEntry(k, m.map((sk, v) => MapEntry(sk, fromCents(v)))),
    ),
  );
}

/// Total income and expenses of [transactions] (any period), exact.
({double income, double expenses}) sumIncomeExpense(
  Iterable<Transaction> transactions,
) {
  var income = 0;
  var expenses = 0;
  for (final t in transactions) {
    if (t.isIncome) {
      income += toCents(t.amount);
    } else {
      expenses += toCents(t.amount);
    }
  }
  return (income: fromCents(income), expenses: fromCents(expenses));
}

/// Signed effect of a transaction on its account balance.
double balanceEffect(Transaction t) => t.isIncome ? t.amount : -t.amount;

class BalancePoint {
  const BalancePoint({required this.date, required this.balance});
  final DateTime date;
  final double balance;
}

/// Daily total balance for the last [days] days (oldest first), rebuilt by
/// walking back from [currentBalance] and undoing each day's transactions.
/// Exact in cents. Transactions dated in the future are not undone (they are
/// not part of any past day).
List<BalancePoint> reconstructBalanceHistory({
  required double currentBalance,
  required Iterable<Transaction> transactions,
  required DateTime now,
  int days = 30,
}) {
  final today = DateTime(now.year, now.month, now.day);
  final byDay = <DateTime, int>{};
  for (final t in transactions) {
    final day = DateTime(t.date.year, t.date.month, t.date.day);
    byDay[day] = (byDay[day] ?? 0) + toCents(balanceEffect(t));
  }
  final points = <BalancePoint>[];
  var balance = toCents(currentBalance);
  for (var i = 0; i < days; i++) {
    final day = DateTime(today.year, today.month, today.day - i);
    points.add(BalancePoint(date: day, balance: fromCents(balance)));
    balance -= byDay[day] ?? 0;
  }
  return points.reversed.toList();
}
