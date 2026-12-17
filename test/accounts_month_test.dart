import 'package:flutter_test/flutter_test.dart';
import 'package:vexa_finance/features/accounts/domain/account_month.dart';
import 'package:vexa_finance/features/home/domain/models/transaction.dart';

Transaction _t(String id, double amount, TransactionType type, DateTime date,
        {String acc = 'a1'}) =>
    Transaction(
      id: id,
      merchant: 'm$id',
      amount: amount,
      type: type,
      category: 'wc1',
      date: date,
      accountId: acc,
    );

void main() {
  final now = DateTime(2026, 12, 16);

  test('sums only this month of this account, exactly', () {
    final s = accountMonthSummary([
      _t('1', 0.1, TransactionType.expense, DateTime(2026, 12, 1)),
      _t('2', 0.2, TransactionType.expense, DateTime(2026, 12, 2)),
      _t('3', 500, TransactionType.income, DateTime(2026, 12, 3)),
      _t('4', 99, TransactionType.expense, DateTime(2026, 11, 30)),
      _t('5', 77, TransactionType.expense, DateTime(2026, 12, 4), acc: 'a2'),
    ], accountId: 'a1', now: now);
    expect(s.expenses, 0.3);
    expect(s.income, 500);
    expect(s.count, 3);
  });

  test('last movement is the newest of any month; none without movements',
      () {
    final s = accountMonthSummary([
      _t('old', 5, TransactionType.expense, DateTime(2026, 10, 1)),
      _t('new', 5, TransactionType.expense, DateTime(2026, 11, 20)),
    ], accountId: 'a1', now: now);
    expect(s.last?.id, 'new');
    expect(s.count, 0);
    expect(s.income, 0);

    final empty = accountMonthSummary(const [], accountId: 'a1', now: now);
    expect(empty.last, isNull);
  });
}
