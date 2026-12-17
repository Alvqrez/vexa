import 'package:flutter_test/flutter_test.dart';
import 'package:vexa_finance/features/investments/domain/money.dart';

void main() {
  group('divRoundHalfEven', () {
    BigInt d(int n, int m) => divRoundHalfEven(BigInt.from(n), BigInt.from(m));

    test('rounds exact halves to even, both signs', () {
      expect(d(5, 2), BigInt.from(2)); // 2.5 → 2
      expect(d(7, 2), BigInt.from(4)); // 3.5 → 4
      expect(d(-5, 2), BigInt.from(-2));
      expect(d(-7, 2), BigInt.from(-4));
    });

    test('rounds non-halves to nearest', () {
      expect(d(10, 3), BigInt.from(3)); // 3.33
      expect(d(11, 3), BigInt.from(4)); // 3.67
      expect(d(-11, 3), BigInt.from(-4));
    });

    test('negative denominator', () {
      expect(d(7, -2), BigInt.from(-4));
    });

    test('division by zero throws', () {
      expect(() => d(1, 0), throwsArgumentError);
    });
  });

  group('Money', () {
    test('decimal arithmetic is exact (0.1 + 0.2 == 0.3)', () {
      final a = Money.parse('0.10', 'MXN');
      final b = Money.parse('0.20', 'MXN');
      expect(a + b, Money.parse('0.30', 'MXN'));
      // The double equivalent is famously not exact:
      expect(0.1 + 0.2 == 0.3, isFalse);
    });

    test('parse accepts grouping separators and partial decimals', () {
      expect(Money.parse('1,234.5', 'MXN').minor, 123450);
      expect(Money.parse('.75', 'MXN').minor, 75);
      expect(Money.parse('-12', 'USD').minor, -1200);
    });

    test('parse rejects excess precision instead of silently rounding', () {
      expect(() => Money.parse('1.005', 'MXN'), throwsFormatException);
      expect(() => Money.parse('abc', 'MXN'), throwsFormatException);
      expect(() => Money.parse('', 'MXN'), throwsFormatException);
    });

    test('zero-decimal currencies', () {
      expect(Money.parse('1500', 'CLP').minor, 1500);
      expect(() => Money.parse('1500.5', 'CLP'), throwsFormatException);
    });

    test('unknown currency is rejected, not guessed', () {
      expect(() => Money.parse('1', 'XYZ'), throwsArgumentError);
    });

    test('fromDouble uses the shortest decimal representation', () {
      expect(Money.fromDouble(0.1, 'MXN').minor, 10);
      expect(Money.fromDouble(2340.2, 'MXN').minor, 234020);
      expect(Money.fromDouble(1e-7, 'USD').minor, 0);
      expect(Money.fromDouble(1.005, 'USD').minor, 100); // half-even on .5
      expect(Money.fromDouble(1.015, 'USD').minor, 102);
      expect(() => Money.fromDouble(double.nan, 'USD'), throwsArgumentError);
    });

    test('mixing currencies throws', () {
      expect(() => Money(100, 'MXN') + Money(100, 'USD'),
          throwsA(isA<CurrencyMismatchError>()));
      expect(() => Money(100, 'MXN') < Money(100, 'USD'),
          throwsA(isA<CurrencyMismatchError>()));
    });

    test('ratioTo returns null on zero denominator', () {
      expect(Money(100, 'MXN').ratioTo(Money(0, 'MXN')), isNull);
      expect(Money(50, 'MXN').ratioTo(Money(200, 'MXN')), 0.25);
    });

    test('mulRatio rounds half-even', () {
      // 1.01 × 1/2 = 0.505 → 0.50 (even)
      expect(Money(101, 'MXN').mulRatio(BigInt.one, BigInt.two).minor, 50);
      // 1.03 × 1/2 = 0.515 → 0.52 (even)
      expect(Money(103, 'MXN').mulRatio(BigInt.one, BigInt.two).minor, 52);
    });

    test('toDecimalString', () {
      expect(Money(123450, 'MXN').toDecimalString(), '1234.50');
      expect(Money(-5, 'MXN').toDecimalString(), '-0.05');
      expect(Money(1500, 'CLP').toDecimalString(), '1500');
    });
  });

  group('Quantity', () {
    test('parses satoshi precision', () {
      expect(Quantity.parse('0.00012345', 8).units, 12345);
      expect(() => Quantity.parse('0.000000001', 8), throwsFormatException);
    });

    test('valueAt rounds half-even to the minor unit', () {
      // 0.00012345 BTC × 1,950,000.00 = 240.727 5 → 24072.75 minor → 24073
      final q = Quantity.parse('0.00012345', 8);
      final price = Money.parse('1950000.00', 'MXN');
      expect(q.valueAt(price), Money(24073, 'MXN'));
    });

    test('valueAt does not overflow for extreme values', () {
      // All 21M BTC (2.1e15 sats) × 2,000,000.00 MXN: intermediate ≈ 4.2e23.
      final q = Quantity.parse('21000000', 8);
      final price = Money.parse('2000000.00', 'MXN');
      expect(q.valueAt(price).minor, 4200000000000000); // 42 trillion MXN
    });

    test('unitPriceFor computes the average price per whole unit', () {
      final q = Quantity.parse('0.01', 8);
      expect(q.unitPriceFor(Money.parse('1000.00', 'MXN')),
          Money.parse('100000.00', 'MXN'));
      expect(Quantity.zero(8).unitPriceFor(Money(1, 'MXN')), isNull);
    });

    test('toDecimalString trims trailing zeros', () {
      expect(Quantity.parse('0.50000000', 8).toDecimalString(), '0.5');
      expect(Quantity.parse('3', 0).toDecimalString(), '3');
    });

    test('scale mismatch throws', () {
      expect(() => Quantity(1, 8) + Quantity(1, 2), throwsStateError);
    });
  });
}
