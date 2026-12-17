import 'package:flutter_test/flutter_test.dart';
import 'package:vexa_finance/features/home/domain/funds_check.dart';
import 'package:vexa_finance/features/home/domain/models/transaction.dart';

Transaction _tx(double amount, TransactionType type, {String acc = 'a1'}) =>
    Transaction(
      id: 't',
      merchant: 'x',
      amount: amount,
      type: type,
      category: 'wc1',
      date: DateTime(2026, 12, 1),
      accountId: acc,
    );

void main() {
  group('fundsShortfall', () {
    test('200 from an account with 40 is short by 160', () {
      final s = fundsShortfall(available: 40, outflow: 200)!;
      expect(s.available, 40);
      expect(s.requested, 200);
      expect(s.missing, 160);
    });

    test('exact balance is allowed; one cent more is not', () {
      expect(fundsShortfall(available: 40.10, outflow: 40.10), isNull);
      expect(fundsShortfall(available: 40.10, outflow: 40.11)!.missing, 0.01);
    });

    test('no outflow never falls short, even on a negative balance', () {
      expect(fundsShortfall(available: -5, outflow: 0), isNull);
    });

    test('a negative balance needs the whole outflow plus the debt', () {
      expect(fundsShortfall(available: -5, outflow: 10)!.missing, 15);
    });

    test('is exact in cents (0.1 + 0.2 style sums)', () {
      expect(fundsShortfall(available: 0.3, outflow: 0.1 + 0.2), isNull);
    });
  });

  group('editOutflow', () {
    test('raising an expense takes only the difference', () {
      expect(
        editOutflow(
          original: _tx(100, TransactionType.expense),
          updated: _tx(250, TransactionType.expense),
          accountId: 'a1',
        ),
        150,
      );
    });

    test('lowering an expense takes nothing', () {
      expect(
        editOutflow(
          original: _tx(100, TransactionType.expense),
          updated: _tx(30, TransactionType.expense),
          accountId: 'a1',
        ),
        0,
      );
    });

    test('turning an income into an expense removes both', () {
      expect(
        editOutflow(
          original: _tx(100, TransactionType.income),
          updated: _tx(100, TransactionType.expense),
          accountId: 'a1',
        ),
        200,
      );
    });

    test('moving an expense to another account takes all of it there', () {
      expect(
        editOutflow(
          original: _tx(80, TransactionType.expense, acc: 'a1'),
          updated: _tx(80, TransactionType.expense, acc: 'a2'),
          accountId: 'a2',
        ),
        80,
      );
    });
  });
}
