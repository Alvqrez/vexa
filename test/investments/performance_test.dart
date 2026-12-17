import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:vexa_finance/features/investments/domain/money.dart';
import 'package:vexa_finance/features/investments/domain/performance.dart';
import 'package:vexa_finance/features/investments/domain/portfolio_engine.dart';

Money m(String v) => Money.parse(v, 'MXN');

void main() {
  final start = DateTime.utc(2026, 1, 1);
  final end = DateTime.utc(2026, 1, 31);
  final mid = DateTime.utc(2026, 1, 16);

  group('modifiedDietz', () {
    test('no flows → simple return', () {
      expect(
        modifiedDietz(
            beginValue: m('1000'), endValue: m('1100'), flows: const [],
            start: start, end: end),
        closeTo(0.10, 1e-12),
      );
    });

    test('a mid-period deposit is weighted, not counted as gain', () {
      final r = modifiedDietz(
        beginValue: m('1000'),
        endValue: m('2100'),
        flows: [CashFlow(mid, m('1000'))],
        start: start,
        end: end,
      )!;
      // gain 100 / (1000 + 0.5·1000)
      expect(r, closeTo(100 / 1500, 1e-12));
    });

    test('flows outside the period are ignored', () {
      final r = modifiedDietz(
        beginValue: m('1000'),
        endValue: m('1050'),
        flows: [CashFlow(DateTime.utc(2025, 12, 1), m('999'))],
        start: start,
        end: end,
      );
      expect(r, closeTo(0.05, 1e-12));
    });

    test('non-positive capital base → null', () {
      expect(
        modifiedDietz(
            beginValue: m('0'), endValue: m('10'), flows: const [],
            start: start, end: end),
        isNull,
      );
    });

    test('empty period → null', () {
      expect(
        modifiedDietz(
            beginValue: m('1'), endValue: m('1'), flows: const [],
            start: start, end: start),
        isNull,
      );
    });
  });

  group('annualize', () {
    test('refuses periods shorter than the minimum', () {
      expect(annualize(0.01, const Duration(days: 7)), isNull);
    });

    test('compounds over a year', () {
      expect(annualize(0.01, const Duration(days: 30)),
          closeTo(math.pow(1.01, 365 / 30) - 1, 1e-12));
    });
  });

  group('snapshot period yield', () {
    final p = YieldPeriod(
      start: start,
      end: start.add(const Duration(days: 10)),
      startBalance: m('10000.00'),
      endBalance: m('11040.00'),
      netFlows: m('1000.00'),
    );

    test('yieldAmount excludes flows', () {
      expect(p.yieldAmount, m('40.00'));
    });

    test('average daily yield', () {
      expect(averageDailyYield(p), m('4.00'));
    });

    test('period rate uses midpoint-weighted flows', () {
      expect(periodYieldRate(p), closeTo(4000 / (1000000 + 50000), 1e-12));
    });

    test('sub-day periods give no rate', () {
      final short = YieldPeriod(
        start: start, end: start.add(const Duration(hours: 3)),
        startBalance: m('1'), endBalance: m('1'), netFlows: m('0'));
      expect(periodYieldRate(short), isNull);
      expect(averageDailyYield(short), isNull);
    });
  });
}
