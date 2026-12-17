import 'package:flutter_test/flutter_test.dart';
import 'package:vexa_finance/features/home/domain/income_change.dart';
import 'package:vexa_finance/features/home/domain/models/transaction.dart';

int _n = 0;
Transaction _tx(DateTime date, double amount,
        {TransactionType type = TransactionType.income}) =>
    Transaction(
      id: 't${_n++}',
      merchant: 'x',
      amount: amount,
      type: type,
      category: 'c',
      date: date,
    );

void main() {
  test('compares the same day-span, not a full previous month', () {
    final now = DateTime(2026, 5, 10, 15);
    final txs = [
      _tx(DateTime(2026, 5, 3), 1000), // current window
      _tx(DateTime(2026, 4, 5), 800), // previous window (days 1–10)
      _tx(DateTime(2026, 4, 25), 5000), // outside previous window
    ];
    expect(incomeChangeMonthToDate(txs, now: now), closeTo(25.0, 1e-9));
  });

  test('includes the whole of today and the same day last month', () {
    final now = DateTime(2026, 5, 10, 0, 1);
    final txs = [
      _tx(DateTime(2026, 5, 10, 23, 59), 200),
      _tx(DateTime(2026, 4, 10, 23, 59), 100),
      _tx(DateTime(2026, 4, 11), 999), // excluded
    ];
    expect(incomeChangeMonthToDate(txs, now: now), closeTo(100.0, 1e-9));
  });

  test('clamps to a shorter previous month (31 Mar vs 1–28 Feb)', () {
    final now = DateTime(2026, 3, 31);
    final txs = [
      _tx(DateTime(2026, 3, 1), 100),
      _tx(DateTime(2026, 2, 28), 50),
    ];
    expect(incomeChangeMonthToDate(txs, now: now), closeTo(100.0, 1e-9));
  });

  test('January compares with December of the previous year', () {
    final now = DateTime(2027, 1, 15);
    final txs = [
      _tx(DateTime(2027, 1, 2), 90),
      _tx(DateTime(2026, 12, 2), 100),
    ];
    expect(incomeChangeMonthToDate(txs, now: now), closeTo(-10.0, 1e-9));
  });

  test('ignores expenses and returns null without a previous base', () {
    final now = DateTime(2026, 5, 10);
    expect(
        incomeChangeMonthToDate([
          _tx(DateTime(2026, 5, 2), 100),
          _tx(DateTime(2026, 4, 2), 100, type: TransactionType.expense),
        ], now: now),
        isNull);
    expect(incomeChangeMonthToDate(const [], now: now), isNull);
  });
}
