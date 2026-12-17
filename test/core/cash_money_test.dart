import 'package:flutter_test/flutter_test.dart';
import 'package:vexa_finance/core/money/cash_money.dart';

void main() {
  group('toCents (double → canonical cents)', () {
    test('problem values convert exactly', () {
      expect(toCents(0.01), 1);
      expect(toCents(0.10), 10);
      expect(toCents(0.29), 29); // 0.29 * 100 = 28.999999999999996 in floats
      expect(toCents(1234.56), 123456);
      expect(toCents(0.1 + 0.2), 30); // 0.30000000000000004
      expect(toCents(-50.75), -5075);
      expect(toCents(0), 0);
      expect(toCents(-0.0), 0);
    });

    test('sub-cent values round half-even on the decimal string', () {
      expect(toCents(0.125), 12); // tie → even
      expect(toCents(0.135), 14); // tie → even
      expect(toCents(2.675), 268); // prints "2.675" → tie → even (268)
      expect(toCents(1.004), 100);
      expect(toCents(1.006), 101);
      expect(toCents(-0.125), -12);
      expect(toCents(33.333333), 3333);
    });

    test('large balances stay exact', () {
      expect(toCents(98765432109.99), 9876543210999);
      expect(fromCents(toCents(98765432109.99)), 98765432109.99);
      expect(toCents(1e-7), 0); // exponent notation handled
      expect(toCents(1.5e10), 1500000000000);
    });

    test('rejects non-finite and out-of-range instead of storing garbage', () {
      expect(() => toCents(double.nan), throwsArgumentError);
      expect(() => toCents(double.infinity), throwsArgumentError);
      expect(() => toCents(1e17), throwsArgumentError);
      expect(toCentsLenient(double.nan), 0);
      expect(toCentsLenient(-1e17), -kMaxCashCents);
    });
  });

  group('exact arithmetic', () {
    test('0.10 + 0.20 == 0.30 and subtraction is exact', () {
      expect(addCash(0.1, 0.2), 0.3);
      expect(subtractCash(0.3, 0.1), 0.2);
      expect(subtractCash(10, 10.01), -0.01);
    });

    test('10 000 alternating additions/subtractions return exactly to start',
        () {
      var naive = 1000.0;
      var exact = 1000.0;
      for (var i = 0; i < 10000; i++) {
        naive += 0.1;
        exact = addCash(exact, 0.1);
      }
      expect(naive, isNot(2000.0)); // the bug being prevented
      expect(exact, 2000.0);
      for (var i = 0; i < 10000; i++) {
        exact = subtractCash(exact, 0.1);
      }
      expect(exact, 1000.0);
    });

    test('sums are exact', () {
      expect(sumCash(List.filled(3, 0.1)), 0.3);
      expect(sumCents([0.29, 0.01, 1234.56]), 123486);
      expect(sumCash(const []), 0);
    });

    test('ratio is computed from cents and is null for a zero base', () {
      expect(cashRatio(0.29, 0.58), 0.5);
      expect(cashRatio(5, 0), isNull);
      expect(cashRatio(5, 0.004), isNull); // rounds to 0 cents
    });

    test('decimal string', () {
      expect(centsToDecimalString(-123450), '-1234.50');
      expect(centsToDecimalString(5), '0.05');
      expect(centsToDecimalString(0), '0.00');
    });
  });
}
