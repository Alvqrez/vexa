import '../../../core/money/cash_money.dart';
import '../../home/domain/models/transaction.dart';
import '../../home/domain/models/transfer_record.dart';

/// One category's share of an account's spending.
typedef CategorySpend = ({String category, double amount, double share});

/// Expenses grouped by category, largest first. Each amount is summed
/// exactly in cents; [CategorySpend.share] is the fraction of the total
/// (0 when there is no spending).
List<CategorySpend> expensesByCategory(Iterable<Transaction> transactions) {
  final byCat = <String, List<double>>{};
  for (final t in transactions.where((t) => !t.isIncome)) {
    byCat.putIfAbsent(t.category, () => []).add(t.amount);
  }
  final sums = {for (final e in byCat.entries) e.key: sumCash(e.value)};
  final total = sumCash(sums.values);
  final out = [
    for (final e in sums.entries)
      (
        category: e.key,
        amount: e.value,
        share: cashRatio(e.value, total) ?? 0.0,
      ),
  ]..sort((a, b) => b.amount.compareTo(a.amount));
  return out;
}

/// Net effect on [accountId] of a set of transfers: received minus sent,
/// exact in cents.
double transferNetFor(Iterable<TransferRecord> transfers, String accountId) =>
    sumCash(
      transfers.map(
        (r) => r.toAccountId == accountId
            ? r.amount
            : (r.fromAccountId == accountId ? -r.amount : 0.0),
      ),
    );
