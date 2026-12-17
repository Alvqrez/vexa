// Financial calculations — every test exercises PRODUCTION code (models,
// pure domain functions and the real Riverpod providers on a real Isar
// database). Expected values were computed by hand and are written out as
// literals; nothing here re-implements a formula.
//
// This file replaces an earlier version whose tests re-derived formulas
// inline without importing the app (see docs/architecture/AUDIT.md, A2).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:vexa_finance/core/data/isar_service.dart';
import 'package:vexa_finance/core/data/local_prefs_service.dart';
import 'package:vexa_finance/core/providers/isar_provider.dart';
import 'package:vexa_finance/features/budget/presentation/providers/budget_provider.dart';
import 'package:vexa_finance/features/coach/domain/vexa_score_calculator.dart';
import 'package:vexa_finance/features/goals/domain/models/financial_goal.dart';
import 'package:vexa_finance/features/home/domain/ledger_math.dart';
import 'package:vexa_finance/features/home/domain/models/transaction.dart';
import 'package:vexa_finance/features/home/presentation/providers/home_provider.dart';
import 'package:vexa_finance/features/investments/domain/money.dart';
import 'package:vexa_finance/features/investments/domain/models/investment_models.dart';
import 'package:vexa_finance/features/investments/domain/portfolio_engine.dart';
import 'package:vexa_finance/features/loans/domain/models/loan.dart';
import 'package:vexa_finance/features/subscriptions/domain/models/subscription.dart';

import 'helpers/test_isar.dart';

int _n = 0;
Transaction tx(double amount, DateTime date,
        {bool income = false, String cat = 'wc1', String? sub, String? acc}) =>
    Transaction(
      id: 'tx${_n++}',
      merchant: 'm',
      amount: amount,
      type: income ? TransactionType.income : TransactionType.expense,
      category: cat,
      subcategoryId: sub,
      date: date,
      accountId: acc,
    );

FinancialGoal goal(double current, double target) => FinancialGoal(
      id: 'g',
      title: 'g',
      icon: Icons.flag,
      color: Colors.green,
      current: current,
      target: target,
      deadline: DateTime(2030),
    );

Loan loan(double amount, double paid) => Loan(
      id: 'l',
      name: 'l',
      amount: amount,
      paidAmount: paid,
      type: LoanType.lentByMe,
      date: DateTime(2026),
      icon: Icons.handshake,
      color: Colors.blue,
    );

BudgetItemWithSpent budget(double limit, double spent) => BudgetItemWithSpent(
      item: BudgetItem(
          id: 'b', name: 'b', icon: Icons.pie_chart, color: Colors.red, limit: limit),
      spent: spent,
    );

Subscription subscription(double amount, SubscriptionFrequency f) => Subscription(
      id: 's',
      name: 's',
      amount: amount,
      nextBillingDate: DateTime(2026, 7, 1),
      category: 'wc4',
      icon: Icons.music_note,
      color: Colors.purple,
      frequency: f,
    );

void main() {
  // ── Income / expenses / breakdown ─────────────────────────────────────────
  group('computePeriodStats', () {
    final txs = [
      tx(1850.00, DateTime(2026, 6, 1), income: true, cat: 'wc7'),
      tx(0.10, DateTime(2026, 6, 2), cat: 'wc1', sub: 's1'),
      tx(0.20, DateTime(2026, 6, 3), cat: 'wc1', sub: 's1'),
      tx(62.40, DateTime(2026, 6, 4), cat: 'wc1'),
      tx(48.00, DateTime(2026, 6, 30, 23, 59), cat: 'wc2'),
      tx(999.99, DateTime(2026, 5, 31, 23, 59), cat: 'wc2'), // other month
      tx(300.00, DateTime(2026, 7, 1), income: true), // other month
    ];
    final s = computePeriodStats(txs, year: 2026, month: 6);

    test('sums only the month, exactly', () {
      expect(s.income, 1850.00);
      expect(s.expenses, 110.70); // 0.10 + 0.20 + 62.40 + 48.00
      expect(s.net, 1739.30);
    });

    test('category and subcategory breakdown', () {
      expect(s.breakdown, {'wc1': 62.70, 'wc2': 48.00});
      expect(s.subBreakdown['wc1'], {'s1': 0.30, '': 62.40});
    });

    test('empty month', () {
      final e = computePeriodStats(const [], year: 2026, month: 6);
      expect(e.income, 0);
      expect(e.expenses, 0);
      expect(e.breakdown, isEmpty);
    });
  });

  test('sumIncomeExpense is exact over many small amounts', () {
    final txs = [
      for (var i = 0; i < 1000; i++) tx(0.01, DateTime(2026, 1, 1)),
      tx(0.29, DateTime(2026, 1, 1), income: true),
    ];
    final t = sumIncomeExpense(txs);
    expect(t.expenses, 10.00);
    expect(t.income, 0.29);
  });

  // ── Balance history ─────────────────────────────────────────────────────────
  group('reconstructBalanceHistory', () {
    test('walks back from the current balance undoing each day', () {
      final now = DateTime(2026, 6, 10, 15);
      final pts = reconstructBalanceHistory(
        currentBalance: 1000.00,
        transactions: [
          tx(200.00, DateTime(2026, 6, 10, 9), income: true), // today
          tx(50.25, DateTime(2026, 6, 9)),
          tx(0.1, DateTime(2026, 6, 8)),
          tx(0.2, DateTime(2026, 6, 8)),
        ],
        now: now,
        days: 4,
      );
      expect(pts.map((p) => p.date.day), [7, 8, 9, 10]);
      // End of 10th: 1000. End of 9th: 1000 − 200 = 800.
      // End of 8th: 800 + 50.25 = 850.25. End of 7th: 850.25 + 0.30 = 850.55.
      expect(pts.map((p) => p.balance), [850.55, 850.25, 800.00, 1000.00]);
    });

    test('day keys are calendar days even across a DST change', () {
      // Europe/Madrid-style DST: 2026-03-29 has 23 hours. Calendar arithmetic
      // must still produce consecutive midnights.
      final pts = reconstructBalanceHistory(
        currentBalance: 0,
        transactions: const [],
        now: DateTime(2026, 3, 30, 1),
        days: 3,
      );
      expect(pts.map((p) => p.date),
          [DateTime(2026, 3, 28), DateTime(2026, 3, 29), DateTime(2026, 3, 30)]);
    });
  });

  // ── Goals / loans / budgets / subscriptions (production models) ─────────────
  group('FinancialGoal', () {
    test('progress and completion', () {
      expect(goal(0, 0).progress, 0);
      expect(goal(0, 0).isCompleted, isFalse);
      expect(goal(650, 1500).progress, closeTo(0.43333, 1e-5));
      expect(goal(2000, 1500).progress, 1.0);
      expect(goal(1500, 1500).isCompleted, isTrue);
    });
  });

  group('Loan', () {
    test('remaining is exact and never negative', () {
      expect(loan(1200, 400).remainingAmount, 800);
      expect(loan(100, 33.33 + 33.33 + 33.33).remainingAmount, 0.01);
      expect(loan(100, 150).remainingAmount, 0);
    });

    test('settled within the one-cent business tolerance only', () {
      expect(loan(100, 99.99).isSettled, isTrue);
      expect(loan(100, 99.98).isSettled, isFalse);
    });

    test('progress fraction guards a zero amount', () {
      expect(loan(0, 0).progressFraction, 0);
      expect(loan(200, 50).progressFraction, 0.25);
    });
  });

  group('Budget progress', () {
    test('ratio, remaining, warning and over', () {
      expect(budget(0, 50).ratio, 0);
      expect(budget(-10, 50).ratio, 0);
      expect(budget(250, 200).ratio, 0.8);
      expect(budget(250, 200).isWarning, isTrue);
      expect(budget(250, 199.99).isWarning, isFalse);
      expect(budget(250, 300).ratio, 1.0);
      expect(budget(250, 300).isOver, isTrue);
      expect(budget(250, 250).isOver, isFalse);
      expect(budget(250, 62.5).remaining, 187.5);
      expect(budget(250, 300).remaining, 0);
    });
  });

  group('Subscription.monthlyEquivalent', () {
    test('per frequency, rounded to the cent', () {
      expect(subscription(9.99, SubscriptionFrequency.monthly).monthlyEquivalent,
          9.99);
      // The app's weekly factor is 4.345 weeks/month (52.14 / 12):
      // 10 × 4.345 = 43.45.
      expect(subscription(10, SubscriptionFrequency.weekly).monthlyEquivalent,
          43.45);
      // 7.99 × 4.345 = 34.71655 → 34.72
      expect(subscription(7.99, SubscriptionFrequency.weekly).monthlyEquivalent,
          34.72);
      // 29.99 / 3 = 9.99666… → 10.00
      expect(subscription(29.99, SubscriptionFrequency.quarterly)
          .monthlyEquivalent, 10.00);
      // 1199 / 12 = 99.91666… → 99.92
      expect(subscription(1199, SubscriptionFrequency.annual).monthlyEquivalent,
          99.92);
    });
  });

  // ── Vexa Score cross-check (detailed tests in test/coach) ───────────────────
  test('Vexa Score: a month with no expenses and full savings', () {
    final now = DateTime(2026, 6, 20);
    final s = computeVexaScore(
      income: 1000,
      expenses: 0,
      savings: 300,
      transactions: [tx(1000, DateTime(2026, 6, 1), income: true)],
      budgets: const [],
      now: now,
    );
    // savings 100, budget (1−0)·100 = 100, consistency 1/12·100 = 8.333…,
    // excess 100 (<3 days), health 100.
    expect(s.score, closeTo(25 + 25 + 20 * (1 / 12) + 15 + 15, 1e-9));
  });

  // ── Investments ─────────────────────────────────────────────────────────────
  group('Portfolio: average cost, realized and unrealized P/L', () {
    const cur = 'MXN';
    final account = InvestmentAccount(
      id: 'w',
      name: 'BTC',
      institution: InvestmentInstitution.bitcoin,
      currency: cur,
      valuationMethod: ValuationMethod.marketPriced,
      createdAt: DateTime.utc(2026, 1, 1),
    );
    var seq = 0;
    InvestmentEntry trade(InvestmentEntryType t, int day, String amount,
            String qty, String fee) =>
        InvestmentEntry(
          id: 'e${seq++}',
          accountId: 'w',
          type: t,
          timestamp: DateTime.utc(2026, 1, day, 12),
          amount: Money.parse(amount, cur),
          assetId: 'btc',
          quantity: Quantity.parse(qty, 8),
          fee: Money.parse(fee, cur),
        );
    final entries = [
      trade(InvestmentEntryType.buy, 2, '500000.00', '0.5', '1000.00'),
      trade(InvestmentEntryType.buy, 3, '300000.00', '0.25', '500.00'),
      trade(InvestmentEntryType.sell, 4, '390000.00', '0.3', '600.00'),
    ];
    final v = valueAccount(account, entries,
        quotes: {
          'btc': PriceQuote(
              assetId: 'btc',
              price: Money.parse('1200000.00', cur),
              asOf: DateTime.utc(2026, 1, 5),
              source: 'test'),
        },
        now: DateTime.utc(2026, 1, 5));
    final p = v.positions.single;

    test('position after the sale', () {
      // basis 501 000 + 300 500 = 801 500 for 0.75; sale removes 0.3/0.75.
      expect(p.quantity, Quantity.parse('0.45', 8));
      expect(p.costBasis, Money.parse('480900.00', cur));
      expect(p.averageCost, Money.parse('1068666.67', cur)); // 480900/0.45
    });

    test('realized = (390 000 − 600) − 320 600 = 68 800', () {
      expect(v.realizedPnl, Money.parse('68800.00', cur));
    });

    test('unrealized = 0.45 × 1 200 000 − 480 900 = 59 100', () {
      expect(p.marketValue, Money.parse('540000.00', cur));
      expect(p.unrealizedPnl, Money.parse('59100.00', cur));
    });

    test('contributions and total return reconcile (R1, R3, R6)', () {
      // Implicit flows: 501 000 + 300 500 − 389 400 = 412 100.
      expect(v.netContributions, Money.parse('412100.00', cur));
      expect(v.value, Money.parse('540000.00', cur));
      expect(v.totalReturn, Money.parse('127900.00', cur)); // 68 800 + 59 100
    });
  });

  group('Currency handling', () {
    test('mixing currencies is refused, never converted implicitly', () {
      expect(() => Money.parse('1', 'MXN') + Money.parse('1', 'USD'),
          throwsA(isA<CurrencyMismatchError>()));
    });

    test('an explicit conversion rounds half-even once', () {
      // 100.00 USD × 17.2345 MXN/USD = 1723.45 MXN exactly;
      // 0.05 USD × 17.25 = 0.8625 → 0.86 (tie → even).
      final r1 = Money.parse('100.00', 'USD')
          .mulRatio(BigInt.from(172345), BigInt.from(10000));
      expect(r1.minor, 172345);
      final r2 = Money.parse('0.05', 'USD')
          .mulRatio(BigInt.from(1725), BigInt.from(100));
      expect(r2.minor, 86);
    });

    test('JPY has no minor unit; 3 decimals are rejected for MXN', () {
      expect(Money.parse('1500', 'JPY').minor, 1500);
      expect(() => Money.parse('1.005', 'MXN'), throwsFormatException);
    });
  });

  // ── Real providers on a real database ───────────────────────────────────────
  group('providers (real Isar)', () {
    late Isar isar;
    late ProviderContainer c;
    setUp(() async {
      LocalPrefsService.resetForTesting();
      isar = await openTestIsar();
      c = ProviderContainer(overrides: [isarProvider.overrideWithValue(isar)]);
      c.read(accountsProvider);
      c.read(transactionsProvider);
      await waitFor(() => c.read(accountsProvider).length == 2);
    });
    tearDown(() async {
      c.dispose();
      await closeTestIsar(isar);
    });

    test('add / edit / delete keep balance = Σ effects, exactly', () async {
      final txs = c.read(transactionsProvider.notifier);
      final now = DateTime.now();
      final a = tx(0.1, now, acc: 'wallet_default');
      final b = tx(0.2, now, acc: 'wallet_default');
      final inc = tx(1234.56, now, income: true, acc: 'wallet_default');
      await txs.add(a);
      await txs.add(b);
      await txs.add(inc);
      double wallet() => c
          .read(accountsProvider)
          .firstWhere((x) => x.id == 'wallet_default')
          .balance;
      expect(wallet(), 1234.26); // 1234.56 − 0.30
      expect(c.read(totalBalanceProvider), 1234.26);
      expect(c.read(monthlyIncomeProvider), 1234.56);
      expect(c.read(monthlyExpensesProvider), 0.30);

      // Edit an expense 0.20 → 10.20: balance −10.00.
      await txs.update(b.copyWith(amount: 10.20), b);
      expect(wallet(), 1224.26);

      // Move it to the savings account: wallet +10.20, savings −10.20.
      final moved = b.copyWith(amount: 10.20, accountId: 'savings_default');
      await txs.update(moved, b.copyWith(amount: 10.20));
      expect(wallet(), 1234.46);
      expect(c.read(accountsProvider)
          .firstWhere((x) => x.id == 'savings_default').balance, -10.20);

      await txs.delete(moved);
      await txs.delete(a);
      expect(wallet(), 1234.56);
      expect(c.read(totalBalanceProvider), 1234.56);

      // Persisted, not just in memory.
      final row = await isar.isarAccounts.getByAccountId('wallet_default');
      expect(row!.balanceCents, 123456);
    });

    test('transfers move money between accounts and are not income/expense',
        () async {
      await c.read(accountsProvider.notifier)
          .transfer('wallet_default', 'savings_default', 25.50);
      final acc = c.read(accountsProvider);
      expect(acc.firstWhere((x) => x.id == 'wallet_default').balance, -25.50);
      expect(acc.firstWhere((x) => x.id == 'savings_default').balance, 25.50);
      expect(c.read(totalBalanceProvider), 0);
      expect(c.read(monthlyIncomeProvider), 0);
      expect(c.read(monthlyExpensesProvider), 0);
    });

    test('user-typed sub-cent amounts are rounded once, half-even', () async {
      await c.read(transactionsProvider.notifier)
          .add(tx(10.125, DateTime.now(), acc: 'wallet_default'));
      expect(c.read(transactionsProvider).single.amount, 10.12);
      expect(c.read(accountsProvider)
          .firstWhere((x) => x.id == 'wallet_default').balance, -10.12);
    });

    test('budget spent comes from this month\'s category expenses', () async {
      final now = DateTime.now();
      await c.read(budgetProvider.notifier).add(BudgetItem(
          id: 'b1',
          name: 'Comida',
          icon: Icons.restaurant,
          color: Colors.orange,
          category: 'wc1',
          limit: 200));
      await c.read(transactionsProvider.notifier)
          .add(tx(150.10, now, cat: 'wc1'));
      await c.read(transactionsProvider.notifier)
          .add(tx(10.05, now, cat: 'wc2'));
      final b = c.read(budgetWithSpentProvider).single;
      expect(b.spent, 150.10);
      expect(b.remaining, 49.90);
      expect(b.isWarning, isFalse); // 0.7505 < 0.80
      expect(c.read(totalBudgetSpentProvider), 150.10);
    });
  });
}
