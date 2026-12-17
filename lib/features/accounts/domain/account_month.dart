import '../../home/domain/ledger_math.dart';
import '../../home/domain/models/transaction.dart';

/// What the back of an account card shows.
class AccountMonthSummary {
  const AccountMonthSummary({
    required this.income,
    required this.expenses,
    required this.count,
    required this.last,
  });

  /// Income and expenses of the account in the current calendar month
  /// (exact, through cents).
  final double income;
  final double expenses;

  /// Movements of the account this month.
  final int count;

  /// The account's most recent movement, of any month (null if none).
  final Transaction? last;
}

/// Summary of [accountId] for the month of [now]. Transfers are not
/// transactions, so they are not counted (they live in the transfer history).
AccountMonthSummary accountMonthSummary(
  Iterable<Transaction> transactions, {
  required String accountId,
  required DateTime now,
}) {
  final own = transactions.where((t) => t.accountId == accountId).toList();
  final month = own
      .where((t) => t.date.year == now.year && t.date.month == now.month)
      .toList();
  final totals = sumIncomeExpense(month);
  Transaction? last;
  for (final t in own) {
    if (last == null || t.date.isAfter(last.date)) last = t;
  }
  return AccountMonthSummary(
    income: totals.income,
    expenses: totals.expenses,
    count: month.length,
    last: last,
  );
}
