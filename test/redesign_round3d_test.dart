import 'package:flutter_test/flutter_test.dart';
import 'package:vexa_finance/features/coach/domain/time_machine.dart';

void main() {
  group('compoundValue', () {
    test('compounds yearly and rounds to cents', () {
      expect(compoundValue(1000, 0.08, 1), 1080);
      expect(compoundValue(1000, 0.08, 10), 2158.92);
      expect(compoundValue(2000, 0.10, 3), 2662);
    });

    test('zero years keeps the amount; no amount is 0', () {
      expect(compoundValue(1234.567, 0.08, 0), 1234.57);
      expect(compoundValue(0, 0.08, 10), 0);
      expect(compoundValue(-50, 0.08, 10), 0);
    });
  });

  group('growthPercent', () {
    test('percentage gained over the amount', () {
      expect(growthPercent(1000, 2158.92), 116);
      expect(growthPercent(1000, 1000), 0);
    });

    test('null without an amount (no division by zero)', () {
      expect(growthPercent(0, 0), isNull);
    });
  });

  test('timeline horizons are ascending years', () {
    expect(kTimeMachineYears, [1, 3, 5, 10, 20]);
  });
}
