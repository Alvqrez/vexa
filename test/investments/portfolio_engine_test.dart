import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:vexa_finance/features/investments/domain/money.dart';
import 'package:vexa_finance/features/investments/domain/models/investment_models.dart';
import 'package:vexa_finance/features/investments/domain/portfolio_engine.dart';

const cur = 'MXN';
Money m(String v) => Money.parse(v, cur);
Quantity btc(String v) => Quantity.parse(v, 8);
DateTime day(int d) => DateTime.utc(2026, 1, d, 12);

final btcWallet = InvestmentAccount(
  id: 'w',
  name: 'BTC',
  institution: InvestmentInstitution.bitcoin,
  currency: cur,
  valuationMethod: ValuationMethod.marketPriced,
  createdAt: day(1),
);

final broker = InvestmentAccount(
  id: 'g',
  name: 'GBM',
  institution: InvestmentInstitution.gbm,
  currency: cur,
  valuationMethod: ValuationMethod.marketPriced,
  tracksCash: true,
  createdAt: day(1),
);

final mp = InvestmentAccount(
  id: 'mp',
  name: 'Mercado Pago',
  institution: InvestmentInstitution.mercadoPago,
  currency: cur,
  valuationMethod: ValuationMethod.balanceSnapshot,
  createdAt: day(1),
);

int _seq = 0;
InvestmentEntry e(
  InvestmentAccount a,
  InvestmentEntryType type,
  DateTime at,
  String amount, {
  String? qty,
  String? fee,
  String assetId = 'btc',
}) =>
    InvestmentEntry(
      id: 'e${_seq++}',
      accountId: a.id,
      type: type,
      timestamp: at,
      amount: m(amount),
      assetId: qty == null ? null : assetId,
      quantity: qty == null ? null : btc(qty),
      fee: fee == null ? null : m(fee),
    );

PriceQuote quote(String price, {String currency = cur}) => PriceQuote(
      assetId: 'btc',
      price: Money.parse(price, currency),
      asOf: day(20),
      source: 'test',
    );

final now = DateTime.utc(2026, 2, 1);

void main() {
  group('Average cost & P/L (BTC wallet, no cash tracking)', () {
    late AccountValuation v;

    setUp(() {
      v = valueAccount(
        btcWallet,
        [
          e(btcWallet, InvestmentEntryType.buy, day(2), '10000.00',
              qty: '0.01', fee: '50.00'),
          e(btcWallet, InvestmentEntryType.buy, day(5), '12000.00', qty: '0.01'),
          e(btcWallet, InvestmentEntryType.sell, day(9), '7000.00',
              qty: '0.005', fee: '20.00'),
        ],
        quotes: {'btc': quote('1400000.00')},
        now: now,
      );
    });

    test('cost basis includes buy fees; sell removes basis pro rata', () {
      final p = v.positions.single;
      expect(p.quantity, btc('0.015'));
      // 22,050 − 22,050 × 0.005/0.02 = 16,537.50
      expect(p.costBasis, m('16537.50'));
      expect(p.averageCost, m('1102500.00'));
    });

    test('realized P/L = net proceeds − removed basis', () {
      // (7,000 − 20) − 5,512.50
      expect(v.realizedPnl, m('1467.50'));
    });

    test('unrealized P/L at market price', () {
      expect(v.positions.single.marketValue, m('21000.00'));
      expect(v.unrealizedPnl, m('4462.50'));
    });

    test('buys are contributions, sells withdrawals (R6) — not returns', () {
      // 10,050 + 12,000 − 6,980
      expect(v.netContributions, m('15070.00'));
      expect(v.totalReturn, m('5930.00'));
    });

    test('invariant: realized + unrealized = total return', () {
      expect(v.realizedPnl + v.unrealizedPnl!, v.totalReturn);
      expect(v.status, ValuationStatus.complete);
      expect(v.issues, isEmpty);
    });
  });

  test('selling everything leaves exactly zero basis (no rounding residue)', () {
    final v = valueAccount(
      btcWallet,
      [
        e(btcWallet, InvestmentEntryType.buy, day(2), '333.33', qty: '0.00000003'),
        e(btcWallet, InvestmentEntryType.buy, day(3), '0.01', qty: '0.00000001'),
        e(btcWallet, InvestmentEntryType.sell, day(4), '100.00', qty: '0.00000001'),
        e(btcWallet, InvestmentEntryType.sell, day(5), '100.00', qty: '0.00000003'),
      ],
      now: now,
    );
    final p = v.positions.single;
    expect(p.quantity.isZero, isTrue);
    expect(p.costBasis.isZero, isTrue);
    // Total realized = proceeds − total cost exactly.
    expect(v.realizedPnl, m('200.00') - m('333.34'));
  });

  test('overselling is rejected and reported, never clamped (R4)', () {
    final v = valueAccount(
      btcWallet,
      [
        e(btcWallet, InvestmentEntryType.buy, day(2), '1000.00', qty: '0.001'),
        e(btcWallet, InvestmentEntryType.sell, day(3), '5000.00', qty: '0.002'),
      ],
      quotes: {'btc': quote('1000000.00')},
      now: now,
    );
    expect(v.positions.single.quantity, btc('0.001'));
    expect(v.realizedPnl.isZero, isTrue);
    expect(v.issues.single.message, contains('supera'));
  });

  test('missing price → partial status and unknown total return (R10)', () {
    final v = valueAccount(
      btcWallet,
      [e(btcWallet, InvestmentEntryType.buy, day(2), '1000.00', qty: '0.001')],
      now: now,
    );
    expect(v.status, ValuationStatus.partial);
    expect(v.totalReturn, isNull);
    expect(v.unrealizedPnl, isNull);
    expect(v.positions.single.marketValue, isNull);
  });

  test('price in another currency is not converted implicitly (R5)', () {
    final v = valueAccount(
      btcWallet,
      [e(btcWallet, InvestmentEntryType.buy, day(2), '1000.00', qty: '0.001')],
      quotes: {'btc': quote('100000.00', currency: 'USD')},
      now: now,
    );
    expect(v.status, ValuationStatus.partial);
    expect(v.issues.any((i) => i.message.contains('USD')), isTrue);
  });

  test('entry in another currency is rejected', () {
    final bad = InvestmentEntry(
      id: 'x',
      accountId: btcWallet.id,
      type: InvestmentEntryType.buy,
      timestamp: day(2),
      amount: Money.parse('10', 'USD'),
      assetId: 'btc',
      quantity: btc('0.0001'),
    );
    final v = valueAccount(btcWallet, [bad], now: now);
    expect(v.status, ValuationStatus.empty);
    expect(v.issues.single.entryId, 'x');
  });

  test('future-dated entries are flagged', () {
    final v = valueAccount(
      btcWallet,
      [e(btcWallet, InvestmentEntryType.buy, DateTime.utc(2027), '1.00', qty: '0.00000100')],
      now: now,
    );
    expect(v.issues.single.message, contains('futuro'));
  });

  group('Brokerage with cash (GBM-style)', () {
    test('cash = deposits − buys(+fees) + sells(−fees) + income − fees', () {
      final v = valueAccount(
        broker,
        [
          e(broker, InvestmentEntryType.deposit, day(1), '10000.00'),
          e(broker, InvestmentEntryType.buy, day(2), '6000.00',
              qty: '0.005', fee: '15.00'),
          e(broker, InvestmentEntryType.income, day(3), '12.40'),
          e(broker, InvestmentEntryType.fee, day(4), '5.00'),
        ],
        quotes: {'btc': quote('1300000.00')},
        now: now,
      );
      expect(v.cash, m('3992.40')); // 10000 − 6015 + 12.40 − 5
      expect(v.value, m('3992.40') + m('6500.00'));
      expect(v.netContributions, m('10000.00'));
      // return = 492.40 = unrealized 485 + income 12.40 − fee 5
      expect(v.totalReturn, m('492.40'));
      expect(v.unrealizedPnl! + v.income - m('5.00'), v.totalReturn);
    });

    test('buying without a recorded deposit warns about negative cash', () {
      final v = valueAccount(
        broker,
        [e(broker, InvestmentEntryType.buy, day(2), '100.00', qty: '0.0001')],
        quotes: {'btc': quote('1000000.00')},
        now: now,
      );
      expect(v.issues.any((i) => i.message.contains('depósito')), isTrue);
    });
  });

  group('Balance-snapshot account (Mercado Pago-style)', () {
    test('yield is Δbalance − flows; deposits never count as returns', () {
      final v = valueAccount(
        mp,
        [
          e(mp, InvestmentEntryType.deposit, day(1), '5000.00'),
          e(mp, InvestmentEntryType.balanceSnapshot, day(5), '5010.00'),
          e(mp, InvestmentEntryType.deposit, day(6), '1000.00'),
          e(mp, InvestmentEntryType.balanceSnapshot, day(10), '6025.00'),
          e(mp, InvestmentEntryType.withdrawal, day(11), '500.00'),
        ],
        now: now,
      );
      expect(v.yieldPeriods.map((p) => p.yieldAmount),
          [m('10.00'), m('15.00')]);
      expect(v.netContributions, m('5500.00'));
      // Latest snapshot + later withdrawal → estimated.
      expect(v.value, m('5525.00'));
      expect(v.status, ValuationStatus.estimated);
      expect(v.totalReturn, m('25.00'));
      expect(v.income, m('25.00')); // Σ yields == total return
    });

    test('deposit then identical snapshot → zero return', () {
      final v = valueAccount(
        mp,
        [
          e(mp, InvestmentEntryType.deposit, day(1), '10000.00'),
          e(mp, InvestmentEntryType.balanceSnapshot, day(2), '10000.00'),
        ],
        now: now,
      );
      expect(v.totalReturn, m('0.00'));
      expect(v.status, ValuationStatus.complete);
    });

    test('no snapshot → value estimated from contributions, return unknown', () {
      final v = valueAccount(
        mp,
        [e(mp, InvestmentEntryType.deposit, day(1), '2500.00')],
        now: now,
      );
      expect(v.value, m('2500.00'));
      expect(v.status, ValuationStatus.estimated);
      expect(v.totalReturn, isNull);
    });

    test('a deposit at the same instant as a snapshot is inside it (R8)', () {
      final v = valueAccount(
        mp,
        [
          e(mp, InvestmentEntryType.balanceSnapshot, day(3), '1001.00'),
          e(mp, InvestmentEntryType.deposit, day(3), '1000.00'),
        ],
        now: now,
      );
      expect(v.yieldPeriods.single.yieldAmount, m('1.00'));
      expect(v.value, m('1001.00'));
      expect(v.status, ValuationStatus.complete);
    });

    test('trades and income are rejected for snapshot accounts', () {
      final v = valueAccount(
        mp,
        [
          e(mp, InvestmentEntryType.buy, day(2), '1.00', qty: '0.00000100'),
          e(mp, InvestmentEntryType.income, day(2), '3.21'),
        ],
        now: now,
      );
      expect(v.issues, hasLength(2));
      expect(v.status, ValuationStatus.empty);
    });
  });

  test('validateEntry rejects deposits in a wallet without cash', () {
    final err = validateEntry(
        e(btcWallet, InvestmentEntryType.deposit, day(1), '100.00'), btcWallet);
    expect(err, isNotNull);
  });

  test('validateEntry rejects wrong quantity precision', () {
    final bad = InvestmentEntry(
      id: 'p',
      accountId: btcWallet.id,
      type: InvestmentEntryType.buy,
      timestamp: day(1),
      amount: m('1.00'),
      assetId: 'btc',
      quantity: const Quantity(1, 2),
    );
    expect(validateEntry(bad, btcWallet), contains('Precisión'));
  });

  test('sortEntries is stable and orders same-instant entries by type', () {
    final t = day(4);
    final snap = e(mp, InvestmentEntryType.balanceSnapshot, t, '1.00');
    final dep1 = e(mp, InvestmentEntryType.deposit, t, '1.00');
    final dep2 = e(mp, InvestmentEntryType.deposit, t, '2.00');
    final sorted = sortEntries([snap, dep1, dep2]);
    expect(sorted.map((x) => x.id), [dep1.id, dep2.id, snap.id]);
  });

  test('timestamps in different zones compare by instant', () {
    final local = DateTime.utc(2026, 1, 4, 12).toLocal();
    final a = e(btcWallet, InvestmentEntryType.buy, local, '10.00', qty: '0.00001000');
    final b = e(btcWallet, InvestmentEntryType.sell, DateTime.utc(2026, 1, 4, 11),
        '10.00', qty: '0.00001000');
    // The sell happened an hour BEFORE the buy → must be rejected.
    final v = valueAccount(btcWallet, [a, b], now: now);
    expect(v.issues.single.message, contains('supera'));
  });

  test('invariant holds over random trade sequences (R3)', () {
    final rnd = Random(42);
    for (var run = 0; run < 300; run++) {
      final entries = <InvestmentEntry>[];
      var held = 0;
      var explicitFees = 0;
      for (var i = 0; i < 25; i++) {
        final at = DateTime.utc(2025, 1, 1).add(Duration(hours: i));
        final kind = rnd.nextInt(10);
        if (kind < 5 || held == 0) {
          final q = 1 + rnd.nextInt(5000000);
          held += q;
          entries.add(InvestmentEntry(
            id: 'r$run-$i', accountId: btcWallet.id, type: InvestmentEntryType.buy,
            timestamp: at, amount: Money(1 + rnd.nextInt(9000000), cur),
            assetId: 'btc', quantity: Quantity(q, 8),
            fee: Money(rnd.nextInt(5000), cur),
          ));
        } else if (kind < 8) {
          final q = 1 + rnd.nextInt(held);
          held -= q;
          entries.add(InvestmentEntry(
            id: 'r$run-$i', accountId: btcWallet.id, type: InvestmentEntryType.sell,
            timestamp: at, amount: Money(10000 + rnd.nextInt(9000000), cur),
            assetId: 'btc', quantity: Quantity(q, 8),
            fee: Money(rnd.nextInt(5000), cur),
          ));
        } else if (kind == 8) {
          entries.add(InvestmentEntry(
            id: 'r$run-$i', accountId: btcWallet.id, type: InvestmentEntryType.income,
            timestamp: at, amount: Money(1 + rnd.nextInt(10000), cur)));
        } else {
          final f = 1 + rnd.nextInt(3000);
          explicitFees += f;
          entries.add(InvestmentEntry(
            id: 'r$run-$i', accountId: btcWallet.id, type: InvestmentEntryType.fee,
            timestamp: at, amount: Money(f, cur)));
        }
      }
      final v = valueAccount(btcWallet, entries,
          quotes: {'btc': PriceQuote(assetId: 'btc', price: Money(rnd.nextInt(300000000), cur), asOf: now, source: 't')},
          now: now);
      expect(v.issues, isEmpty, reason: 'run $run');
      final lhs = v.realizedPnl + v.unrealizedPnl! + v.income - Money(explicitFees, cur);
      expect(lhs, v.totalReturn, reason: 'run $run');
    }
  });

  group('Portfolio', () {
    final usdAccount = InvestmentAccount(
      id: 'usd', name: 'USD', institution: InvestmentInstitution.other,
      currency: 'USD', valuationMethod: ValuationMethod.balanceSnapshot,
      createdAt: day(1),
    );

    test('sums same-currency accounts; other currencies are excluded (R5)', () {
      final w = valueAccount(btcWallet,
          [e(btcWallet, InvestmentEntryType.buy, day(2), '1000.00', qty: '0.001')],
          quotes: {'btc': quote('1500000.00')}, now: now);
      final p = valueAccount(mp, [
        e(mp, InvestmentEntryType.deposit, day(1), '500.00'),
        e(mp, InvestmentEntryType.balanceSnapshot, day(3), '502.00'),
      ], now: now);
      final u = valueAccount(usdAccount, [
        InvestmentEntry(id: 'u1', accountId: 'usd', type: InvestmentEntryType.deposit,
            timestamp: day(1), amount: Money.parse('100', 'USD')),
      ], now: now);

      final pf = valuePortfolio([w, p, u], baseCurrency: cur);
      expect(pf.totalValue, m('2002.00'));
      expect(pf.netContributions, m('1500.00'));
      expect(pf.totalReturn, m('502.00'));
      expect(pf.otherCurrencyAccounts.single.account.id, 'usd');
      expect(pf.byClass.fold<double>(0, (s, x) => s + x.fraction),
          closeTo(1.0, 1e-9));
      expect(pf.byClass.first.key, 'crypto');
    });

    test('total return is unknown if any account return is unknown', () {
      final w = valueAccount(btcWallet,
          [e(btcWallet, InvestmentEntryType.buy, day(2), '1000.00', qty: '0.001')],
          now: now); // no quote
      final pf = valuePortfolio([w], baseCurrency: cur);
      expect(pf.totalReturn, isNull);
      expect(pf.isPartial, isTrue);
    });

    test('archived accounts are ignored', () {
      final archived = valueAccount(mp.copyWith(archived: true), [
        e(mp, InvestmentEntryType.deposit, day(1), '500.00'),
      ], now: now);
      final pf = valuePortfolio([archived], baseCurrency: cur);
      expect(pf.totalValue.isZero, isTrue);
    });
  });
}
