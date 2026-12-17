import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:vexa_finance/features/investments/data/investment_repository.dart';
import 'package:vexa_finance/features/investments/data/market_data/market_data.dart';
import 'package:vexa_finance/features/investments/domain/cash_link.dart';
import 'package:vexa_finance/features/investments/domain/money.dart';
import 'package:vexa_finance/features/investments/domain/models/investment_models.dart';
import 'package:vexa_finance/features/investments/presentation/providers/investments_providers.dart';

// ── Fakes ────────────────────────────────────────────────────────────────────

class FakeRepo implements InvestmentRepository {
  final accounts = <String, InvestmentAccount>{};
  final entries = <String, InvestmentEntry>{};
  bool failNextPutEntry = false;

  @override
  Future<List<InvestmentAccount>> loadAccounts() async => accounts.values.toList();
  @override
  Future<List<InvestmentEntry>> loadEntries() async => entries.values.toList();
  @override
  Future<void> putAccount(InvestmentAccount a) async => accounts[a.id] = a;
  @override
  Future<void> deleteAccount(String id) async {
    accounts.remove(id);
    entries.removeWhere((_, e) => e.accountId == id);
  }

  @override
  Future<void> putEntry(InvestmentEntry e) async {
    if (failNextPutEntry) {
      failNextPutEntry = false;
      throw StateError('disk full');
    }
    entries[e.id] = e;
  }

  @override
  Future<void> deleteEntry(String id) async => entries.remove(id);
}

class FakeStore implements PriceStore {
  final saved = <PriceQuote>[];
  @override
  Future<void> saveAll(List<PriceQuote> q) async => saved.addAll(q);
  @override
  Future<PriceQuote?> latest(String assetId, String currency) async {
    final m = saved.where((q) => q.assetId == assetId && q.currency == currency).toList()
      ..sort((a, b) => a.asOf.compareTo(b.asOf));
    return m.isEmpty ? null : m.last;
  }

  @override
  Future<List<PriceQuote>> history(String assetId, String currency,
          {DateTime? since}) async =>
      saved
          .where((q) => q.assetId == assetId && q.currency == currency &&
              (since == null || q.asOf.isAfter(since)))
          .toList();
}

Money m(String v) => Money.parse(v, 'MXN');

final mp = InvestmentAccount(
  id: 'mp', name: 'MP', institution: InvestmentInstitution.mercadoPago,
  currency: 'MXN', valuationMethod: ValuationMethod.balanceSnapshot,
  createdAt: DateTime.utc(2026, 1, 1),
);

final wallet = InvestmentAccount(
  id: 'w', name: 'BTC', institution: InvestmentInstitution.bitcoin,
  currency: 'MXN', valuationMethod: ValuationMethod.marketPriced,
  createdAt: DateTime.utc(2026, 1, 1),
);

InvestmentEntry deposit(String id, String amt, {String? link, DateTime? at}) =>
    InvestmentEntry(
      id: id, accountId: 'mp', type: InvestmentEntryType.deposit,
      timestamp: at ?? DateTime.utc(2026, 1, 2), amount: m(amt),
      linkedCashAccountId: link,
    );

Future<InvestmentsNotifier> ready(FakeRepo repo, CashAdjuster adj) async {
  final n = InvestmentsNotifier(repo, adj);
  await Future<void>.delayed(Duration.zero);
  return n;
}

void main() {
  group('cashLinkEffect', () {
    test('deposits leave the cash account; withdrawals return to it', () {
      expect(cashLinkEffect(deposit('a', '100.00', link: 'c')), m('-100.00'));
      final w = InvestmentEntry(
        id: 'b', accountId: 'mp', type: InvestmentEntryType.withdrawal,
        timestamp: DateTime.utc(2026), amount: m('40.00'), linkedCashAccountId: 'c');
      expect(cashLinkEffect(w), m('40.00'));
    });

    test('buy includes fee; sell is net of fee', () {
      final buy = InvestmentEntry(
        id: 'b', accountId: 'w', type: InvestmentEntryType.buy,
        timestamp: DateTime.utc(2026), amount: m('1000.00'), fee: m('10.00'),
        assetId: 'btc', quantity: Quantity.parse('0.001', 8), linkedCashAccountId: 'c');
      final sell = InvestmentEntry(
        id: 's', accountId: 'w', type: InvestmentEntryType.sell,
        timestamp: DateTime.utc(2026), amount: m('1000.00'), fee: m('10.00'),
        assetId: 'btc', quantity: Quantity.parse('0.001', 8), linkedCashAccountId: 'c');
      expect(cashLinkEffect(buy), m('-1010.00'));
      expect(cashLinkEffect(sell), m('990.00'));
    });

    test('unlinked entries and snapshots have no cash effect', () {
      expect(cashLinkEffect(deposit('a', '1.00')), isNull);
      final snap = InvestmentEntry(
        id: 's', accountId: 'mp', type: InvestmentEntryType.balanceSnapshot,
        timestamp: DateTime.utc(2026), amount: m('5.00'), linkedCashAccountId: 'c');
      expect(cashLinkEffect(snap), isNull);
    });
  });

  group('InvestmentsNotifier', () {
    test('adding a linked deposit persists it and debits the cash account', () async {
      final repo = FakeRepo()..accounts['mp'] = mp;
      final moves = <(String, double)>[];
      final n = await ready(repo, (id, d) async => moves.add((id, d)));

      final err = await n.addEntry(deposit('d1', '250.50', link: 'wallet_default'));
      expect(err, isNull);
      expect(repo.entries.keys, ['d1']);
      expect(moves, [('wallet_default', -250.5)]);
      expect(n.state.value!.entries.single.id, 'd1');
    });

    test('a failed cash adjustment rolls the entry back', () async {
      final repo = FakeRepo()..accounts['mp'] = mp;
      final n = await ready(repo, (id, d) async => throw StateError('nope'));
      final err = await n.addEntry(deposit('d1', '10.00', link: 'c'));
      expect(err, isNotNull);
      expect(repo.entries, isEmpty);
      expect(n.state.value!.entries, isEmpty);
    });

    test('a failed persist leaves state and cash untouched', () async {
      final repo = FakeRepo()
        ..accounts['mp'] = mp
        ..failNextPutEntry = true;
      final moves = <double>[];
      final n = await ready(repo, (id, d) async => moves.add(d));
      await expectLater(n.addEntry(deposit('d1', '10.00', link: 'c')), throwsStateError);
      expect(moves, isEmpty);
      expect(n.state.value!.entries, isEmpty);
    });

    test('invalid entries are refused before touching storage', () async {
      final repo = FakeRepo()..accounts['w'] = wallet;
      final n = await ready(repo, (id, d) async {});
      final err = await n.addEntry(InvestmentEntry(
        id: 'x', accountId: 'w', type: InvestmentEntryType.sell,
        timestamp: DateTime.utc(2026, 1, 3), amount: m('100.00'),
        assetId: 'btc', quantity: Quantity.parse('0.1', 8)));
      expect(err, contains('supera'));
      expect(repo.entries, isEmpty);
    });

    test('deleting a buy that a later sell depends on is refused', () async {
      final repo = FakeRepo()..accounts['w'] = wallet;
      final n = await ready(repo, (id, d) async {});
      final buy = InvestmentEntry(
        id: 'b', accountId: 'w', type: InvestmentEntryType.buy,
        timestamp: DateTime.utc(2026, 1, 2), amount: m('100.00'),
        assetId: 'btc', quantity: Quantity.parse('0.001', 8));
      final sell = InvestmentEntry(
        id: 's', accountId: 'w', type: InvestmentEntryType.sell,
        timestamp: DateTime.utc(2026, 1, 3), amount: m('120.00'),
        assetId: 'btc', quantity: Quantity.parse('0.001', 8));
      expect(await n.addEntry(buy), isNull);
      expect(await n.addEntry(sell), isNull);
      expect(await n.deleteEntry(buy), contains('No se puede eliminar'));
      expect(repo.entries.length, 2);
      // Deleting the sell first is fine.
      expect(await n.deleteEntry(sell), isNull);
      expect(await n.deleteEntry(buy), isNull);
    });

    test('deleting a linked entry reverses the cash movement', () async {
      final repo = FakeRepo()..accounts['mp'] = mp;
      final moves = <double>[];
      final n = await ready(repo, (id, d) async => moves.add(d));
      final d = deposit('d1', '75.00', link: 'c');
      await n.addEntry(d);
      await n.deleteEntry(d);
      expect(moves, [-75.0, 75.0]);
    });

    test('deleting an account reverses the net linked cash per account', () async {
      final repo = FakeRepo()..accounts['mp'] = mp;
      final moves = <(String, double)>[];
      final n = await ready(repo, (id, d) async => moves.add((id, d)));
      await n.addEntry(deposit('d1', '100.00', link: 'c'));
      await n.addEntry(InvestmentEntry(
        id: 'w1', accountId: 'mp', type: InvestmentEntryType.withdrawal,
        timestamp: DateTime.utc(2026, 1, 5), amount: m('30.00'), linkedCashAccountId: 'c'));
      moves.clear();
      expect(n.cashReversalFor('mp')['c'], m('70.00'));
      await n.deleteAccount('mp');
      expect(moves, [('c', 70.0)]);
      expect(repo.entries, isEmpty);
      expect(n.state.value!.accounts, isEmpty);
    });
  });

  group('CoinGeckoSource', () {
    test('parses simple/price into exact minor units', () async {
      Uri? called;
      final src = CoinGeckoSource(httpGet: (uri) async {
        called = uri;
        return (
          status: 200,
          body: '{"bitcoin":{"mxn":1951234.56,"last_updated_at":1765540000}}'
        );
      });
      final q = await src.latestPrice(Assets.btc, 'MXN');
      expect(q.price, m('1951234.56'));
      expect(q.asOf, DateTime.fromMillisecondsSinceEpoch(1765540000000, isUtc: true));
      expect(called!.queryParameters['vs_currencies'], 'mxn');
      expect(called!.queryParameters.containsKey('x_cg_demo_api_key'), isFalse);
    });

    test('maps HTTP 429 to rateLimited', () async {
      final src = CoinGeckoSource(httpGet: (_) async => (status: 429, body: ''));
      expect(
        () => src.latestPrice(Assets.btc, 'MXN'),
        throwsA(isA<MarketDataException>()
            .having((e) => e.kind, 'kind', MarketDataErrorKind.rateLimited)),
      );
    });

    test('missing currency in payload → unsupported (no fabricated price)', () async {
      final src = CoinGeckoSource(
          httpGet: (_) async => (status: 200, body: '{"bitcoin":{}}'));
      expect(
        () => src.latestPrice(Assets.btc, 'COP'),
        throwsA(isA<MarketDataException>()
            .having((e) => e.kind, 'kind', MarketDataErrorKind.unsupported)),
      );
    });

    test('socket errors → network', () async {
      final src = CoinGeckoSource(
          httpGet: (_) async => throw const SocketException('offline'));
      expect(
        () => src.latestPrice(Assets.btc, 'MXN'),
        throwsA(isA<MarketDataException>()
            .having((e) => e.kind, 'kind', MarketDataErrorKind.network)),
      );
    });

    test('daily history is parsed, sorted and filtered', () async {
      final src = CoinGeckoSource(httpGet: (_) async => (
            status: 200,
            body: '{"prices":[[1765540000000,2000000.5],[1765450000000,1990000],[1,0]]}'
          ));
      final pts = await src.dailyHistory(Assets.btc, 'MXN');
      expect(pts.length, 2); // zero price dropped
      expect(pts.first.price, m('1990000.00'));
      expect(pts.last.price, m('2000000.50'));
    });
  });

  group('MarketDataService', () {
    test('caches within TTL and coalesces concurrent calls', () async {
      var calls = 0;
      final src = CoinGeckoSource(httpGet: (_) async {
        calls++;
        return (status: 200, body: '{"bitcoin":{"mxn":100.0}}');
      });
      final svc = MarketDataService(source: src, store: FakeStore());
      await Future.wait([svc.quote(Assets.btc, 'MXN'), svc.quote(Assets.btc, 'MXN')]);
      await svc.quote(Assets.btc, 'MXN');
      expect(calls, 1);
      await svc.quote(Assets.btc, 'MXN', force: true);
      expect(calls, 2);
    });

    test('falls back to the last stored price, marked stale', () async {
      final store = FakeStore()
        ..saved.add(PriceQuote(
            assetId: 'btc', price: m('99.00'),
            asOf: DateTime.utc(2026, 1, 1), source: 'coingecko'));
      final svc = MarketDataService(
        source: CoinGeckoSource(httpGet: (_) async => (status: 500, body: '')),
        store: store,
      );
      final r = await svc.quote(Assets.btc, 'MXN');
      expect(r.freshness, QuoteFreshness.stale);
      expect(r.quote!.price, m('99.00'));
      expect(r.error, isNotNull);
    });

    test('no stored price → unavailable, quote null', () async {
      final svc = MarketDataService(
        source: CoinGeckoSource(httpGet: (_) async => (status: 500, body: '')),
        store: FakeStore(),
      );
      final r = await svc.quote(Assets.btc, 'MXN');
      expect(r.freshness, QuoteFreshness.unavailable);
      expect(r.quote, isNull);
    });

    test('live quotes are persisted for history', () async {
      final store = FakeStore();
      final svc = MarketDataService(
        source: CoinGeckoSource(
            httpGet: (_) async => (status: 200, body: '{"bitcoin":{"mxn":5.0}}')),
        store: store,
      );
      await svc.quote(Assets.btc, 'MXN');
      expect(store.saved.single.price, m('5.00'));
    });
  });
}
