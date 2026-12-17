import 'package:flutter_test/flutter_test.dart';
import 'package:vexa_finance/features/accounts/domain/account_breakdown.dart';
import 'package:vexa_finance/features/goals/domain/goal_plan.dart';
import 'package:vexa_finance/features/home/domain/models/transaction.dart';
import 'package:vexa_finance/features/home/domain/models/transfer_record.dart';

Transaction tx(String id, double amount, String cat, {bool income = false}) =>
    Transaction(
      id: id,
      merchant: id,
      amount: amount,
      type: income ? TransactionType.income : TransactionType.expense,
      category: cat,
      date: DateTime(2026, 12, 10),
    );

void main() {
  final now = DateTime(2026, 12, 15, 10);

  group('expensesByCategory', () {
    test('sums each category exactly, largest first, ignores income', () {
      final rows = expensesByCategory([
        tx('a', 0.1, 'food'),
        tx('b', 0.2, 'food'),
        tx('c', 0.7, 'bus'),
        tx('d', 500, 'pay', income: true),
      ]);
      expect(rows.map((r) => r.category), ['bus', 'food']);
      expect(rows[1].amount, 0.3);
      expect(rows[0].share, 0.7);
      expect(rows[1].share, closeTo(0.3, 1e-12));
    });

    test('no expenses gives an empty list', () {
      expect(expensesByCategory([tx('x', 5, 'pay', income: true)]), isEmpty);
    });
  });

  test('transferNetFor: received minus sent, exact', () {
    TransferRecord t(String from, String to, double a) => TransferRecord(
      id: '$from$to$a',
      fromAccountId: from,
      toAccountId: to,
      amount: a,
      date: now,
    );
    expect(
      transferNetFor([t('x', 'me', 100.1), t('me', 'y', 40.05), t('x', 'y', 9)],
          'me'),
      60.05,
    );
  });

  group('goal plan', () {
    test('months left count a partial month as whole; 0 when past', () {
      expect(goalMonthsLeft(DateTime(2026, 12, 20), now), 1);
      expect(goalMonthsLeft(DateTime(2027, 6, 15), now), 6);
      expect(goalMonthsLeft(DateTime(2026, 12, 15), now), 0);
      expect(goalMonthsLeft(DateTime(2026, 11, 1), now), 0);
    });

    test('monthly saving rounds up to the cent so the plan never falls short',
        () {
      // 1000 over 3 months = 333.33… → 333.34
      expect(
        monthlySavingNeeded(
          current: 0,
          target: 1000,
          deadline: DateTime(2027, 3, 15),
          now: now,
        ),
        333.34,
      );
    });

    test('no monthly figure when reached or past the deadline', () {
      expect(
        monthlySavingNeeded(
          current: 1000,
          target: 1000,
          deadline: DateTime(2027, 3, 15),
          now: now,
        ),
        isNull,
      );
      expect(
        monthlySavingNeeded(
          current: 10,
          target: 1000,
          deadline: DateTime(2026, 12, 1),
          now: now,
        ),
        isNull,
      );
    });

    test('untracked savings = current minus the logged contributions', () {
      final log = [
        GoalContribution(date: now, amount: 100.1),
        GoalContribution(date: now, amount: 0.2),
      ];
      expect(untrackedSavings(500, log), 399.7);
      expect(untrackedSavings(50, log), 0);
    });

    test('contributions round-trip through JSON in cents; bad rows skipped',
        () {
      final c = GoalContribution(date: DateTime(2026, 12, 1, 9), amount: 12.34);
      final back = GoalContribution.fromJson(c.toJson())!;
      expect(back.amount, 12.34);
      expect(back.date, DateTime(2026, 12, 1, 9));
      expect(GoalContribution.fromJson({'date': 'nope', 'cents': 1}), isNull);
      expect(GoalContribution.fromJson({'date': '2026-01-01', 'cents': 1.5}),
          isNull);
      expect(GoalContribution.fromJson('x'), isNull);
    });
  });
}
