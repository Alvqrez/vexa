import 'package:flutter_test/flutter_test.dart';
import 'package:vexa_finance/features/coach/domain/vexa_score_calculator.dart';
import 'package:vexa_finance/features/home/domain/models/transaction.dart';

int _n = 0;
Transaction _tx(DateTime date, double amount,
        {TransactionType type = TransactionType.expense}) =>
    Transaction(
      id: 't${_n++}',
      merchant: 'x',
      amount: amount,
      type: type,
      category: 'c',
      date: date,
    );

void main() {
  final now = DateTime(2026, 6, 20, 12);

  test('no transactions → empty score', () {
    final s = computeVexaScore(
        income: 0, expenses: 0, savings: 0,
        transactions: const [], budgets: const [], now: now);
    expect(s.hasData, isFalse);
  });

  test('hand-computed example matches every factor and the weights', () {
    // 12 distinct active days in the last 30, all in June; one 600 spike.
    final txs = <Transaction>[
      for (var d = 1; d <= 11; d++) _tx(DateTime(2026, 6, d), 100),
      _tx(DateTime(2026, 6, 12), 600),
      _tx(DateTime(2026, 6, 1), 10000, type: TransactionType.income),
    ];
    final s = computeVexaScore(
      income: 10000,
      expenses: 1700,
      savings: 500,
      transactions: txs,
      budgets: const [
        (spent: 70, limit: 100), // 100
        (spent: 90, limit: 100), // 100 − 0.1×200 = 80
        (spent: 125, limit: 100), // 60 − 0.25×120 = 30
        (spent: 999, limit: 0), // ignored (no limit)
      ],
      now: now,
    );
    // net 8300 ≥ savings → 8300/10000 = 83 % ≥ 20 % target → 100.
    expect(s.savingsScore, 100);
    expect(s.budgetScore, closeTo((100 + 80 + 30) / 3, 1e-9));
    expect(s.consistencyScore, 100);
    // Median day = 100; 600 > 250 and > 50 → one excess day.
    expect(s.excessScore, 75);
    expect(s.healthScore, 100);
    expect(
        s.score,
        closeTo(
            100 * .25 + 70 * .25 + 100 * .20 + 75 * .15 + 100 * .15, 1e-9));
  });

  test('without budgets uses 1 − expenses/income, 40 without income', () {
    final txs = [_tx(DateTime(2026, 6, 10), 100)];
    final withIncome = computeVexaScore(
        income: 1000, expenses: 250, savings: 0,
        transactions: txs, budgets: const [], now: now);
    expect(withIncome.budgetScore, closeTo(75, 1e-9));
    expect(withIncome.healthScore, 75); // income>0, income≥expenses, no savings

    final noIncome = computeVexaScore(
        income: 0, expenses: 100, savings: 0,
        transactions: txs, budgets: const [], now: now);
    expect(noIncome.budgetScore, 40);
    expect(noIncome.savingsScore, 0);
    expect(noIncome.healthScore, 0);
  });

  test('excess control needs ≥3 days and ignores other months', () {
    final txs = [
      _tx(DateTime(2026, 6, 1), 10),
      _tx(DateTime(2026, 6, 2), 1000),
      _tx(DateTime(2026, 5, 3), 5000),
    ];
    final s = computeVexaScore(
        income: 0, expenses: 0, savings: 0,
        transactions: txs, budgets: const [], now: now);
    expect(s.excessScore, 100);
  });

  test('score stays within 0–100 and overspending floors at 0', () {
    final s = computeVexaScore(
        income: 100, expenses: 10000, savings: 0,
        transactions: [_tx(DateTime(2026, 6, 1), 10000)],
        budgets: const [(spent: 10000, limit: 10)],
        now: now);
    expect(s.budgetScore, 0);
    expect(s.score, inInclusiveRange(0, 100));
  });
}
