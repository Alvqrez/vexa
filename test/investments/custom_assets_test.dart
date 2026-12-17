import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:vexa_finance/features/investments/data/investment_repository.dart';
import 'package:vexa_finance/features/investments/data/market_data/market_data.dart';
import 'package:vexa_finance/features/investments/domain/money.dart';
import 'package:vexa_finance/features/investments/domain/models/investment_models.dart';
import 'package:vexa_finance/features/investments/domain/portfolio_engine.dart';
import 'package:vexa_finance/features/investments/presentation/providers/investments_providers.dart';

import '../helpers/test_isar.dart';

Money mxn(String v) => Money.parse(v, 'MXN');

const amx = Asset(
  id: '${kCustomAssetPrefix}amx',
  symbol: 'AMXB',
  name: 'América Móvil B',
  assetClass: AssetClass.stock,
  quantityScale: 0,
  venue: AssetVenue.bmv,
);

const voo = Asset(
  id: '${kCustomAssetPrefix}voo',
  symbol: 'VOO *',
  name: 'Vanguard S&P 500 ETF',
  assetClass: AssetClass.etf,
  quantityScale: 4,
  venue: AssetVenue.sic,
);

final gbm = InvestmentAccount(
  id: 'gbm',
  name: 'GBM',
  institution: InvestmentInstitution.gbm,
  currency: 'MXN',
  valuationMethod: ValuationMethod.marketPriced,
  tracksCash: true,
  createdAt: DateTime.utc(2026, 1, 1),
);

InvestmentEntry e(String id, InvestmentEntryType t, String amount,
        {Asset? asset, String? qty, String? fee, DateTime? at}) =>
    InvestmentEntry(
      id: id,
      accountId: 'gbm',
      type: t,
      timestamp: at ?? DateTime.utc(2026, 2, 1),
      amount: mxn(amount),
      assetId: asset?.id,
      quantity: qty == null ? null : Quantity.parse(qty, asset!.quantityScale),
      fee: fee == null ? null : mxn(fee),
    );

class _Repo implements InvestmentRepository {
  final accounts = <String, InvestmentAccount>{};
  final entries = <String, InvestmentEntry>{};
  @override
  Future<List<InvestmentAccount>> loadAccounts() async => accounts.values.toList();
  @override
  Future<List<InvestmentEntry>> loadEntries() async => entries.values.toList();
  @override
  Future<void> putAccount(InvestmentAccount a) async => accounts[a.id] = a;
  @override
  Future<void> deleteAccount(String id) async => accounts.remove(id);
  @override
  Future<void> putEntry(InvestmentEntry x) async => entries[x.id] = x;
  @override
  Future<void> deleteEntry(String id) async => entries.remove(id);
}

class _Store implements PriceStore {
  final saved = <PriceQuote>[];
  @override
  Future<void> saveAll(List<PriceQuote> q) async => saved.addAll(q);
  @override
  Future<PriceQuote?> latest(String assetId, String currency) async {
    final m = saved
        .where((q) => q.assetId == assetId && q.currency == currency)
        .toList()
      ..sort((a, b) => a.asOf.compareTo(b.asOf));
    return m.isEmpty ? null : m.last;
  }

  @override
  Future<List<PriceQuote>> history(String assetId, String currency,
          {DateTime? since}) async =>
      saved.where((q) => q.assetId == assetId && q.currency == currency).toList();
}

void main() {
  group('Assets.validateCustom', () {
    test('accepts BMV and SIC style tickers', () {
      expect(Assets.validateCustom(amx, const []), isNull);
      expect(Assets.validateCustom(voo, const []), isNull);
    });

    test('rejects bad input', () {
      Asset with_({String symbol = 'X', String name = 'n', int scale = 0,
              String id = '${kCustomAssetPrefix}x', String? md}) =>
          Asset(
              id: id,
              symbol: symbol,
              name: name,
              assetClass: AssetClass.stock,
              quantityScale: scale,
              marketDataId: md);
      expect(Assets.validateCustom(with_(symbol: ''), const []), isNotNull);
      expect(Assets.validateCustom(with_(symbol: 'amx'), const []), isNotNull,
          reason: 'must be upper-cased by the caller');
      expect(Assets.validateCustom(with_(symbol: 'A' * 21), const []), isNotNull);
      expect(Assets.validateCustom(with_(name: ' '), const []), isNotNull);
      expect(Assets.validateCustom(with_(scale: 9), const []), isNotNull);
      expect(Assets.validateCustom(with_(id: 'btc2'), const []), isNotNull);
      expect(Assets.validateCustom(with_(md: 'bitcoin'), const []), isNotNull);
      expect(Assets.validateCustom(with_(symbol: 'BTC'), const []), isNotNull,
          reason: 'collides with the built-in BTC');
      expect(Assets.validateCustom(with_(symbol: 'AMXB'), const [amx]), isNotNull);
    });

    test('custom ids never collide with built-ins', () {
      expect(amx.isCustom, isTrue);
      expect(Assets.btc.isCustom, isFalse);
    });
  });

  group('valuation with manual prices (independently computed)', () {
    // Deposit 50,000; buy 100 AMXB for 1,800.00 + 15.00 fee (basis 1,815.00);
    // buy 50 more for 950.00 + 10.00 (basis 2,775.00, avg 18.50);
    // sell 30 for 600.00 − 6.00 fee: removed basis = 2,775 × 30/150 = 555.00,
    // realized = 594 − 555 = 39.00. Remaining 120 @ basis 2,220.00.
    // Manual price 21.35 → market value 2,562.00, unrealized 342.00.
    // Cash = 50,000 − 1,815 − 960 + 594 = 47,819.00.
    // Value = 47,819 + 2,562 = 50,381.00; total return = 381.00
    //       = realized 39 + unrealized 342 (fees already in basis/proceeds).
    final entries = [
      e('d', InvestmentEntryType.deposit, '50000', at: DateTime.utc(2026, 1, 2)),
      e('b1', InvestmentEntryType.buy, '1800', asset: amx, qty: '100', fee: '15',
          at: DateTime.utc(2026, 1, 3)),
      e('b2', InvestmentEntryType.buy, '950', asset: amx, qty: '50', fee: '10',
          at: DateTime.utc(2026, 1, 4)),
      e('s1', InvestmentEntryType.sell, '600', asset: amx, qty: '30', fee: '6',
          at: DateTime.utc(2026, 1, 5)),
    ];
    final quote = PriceQuote(
        assetId: amx.id,
        price: mxn('21.35'),
        asOf: DateTime.utc(2026, 1, 6),
        source: kManualPriceSource);

    test('figures', () {
      final v = valueAccount(gbm, entries,
          quotes: {amx.id: quote}, customAssets: const [amx],
          now: DateTime.utc(2026, 2, 1));
      expect(v.issues, isEmpty);
      final p = v.openPositions.single;
      expect(p.quantity.toDecimalString(), '120');
      expect(p.costBasis, mxn('2220'));
      expect(p.averageCost, mxn('18.50'));
      expect(p.marketValue, mxn('2562'));
      expect(p.unrealizedPnl, mxn('342'));
      expect(v.realizedPnl, mxn('39'));
      expect(v.cash, mxn('47819'));
      expect(v.value, mxn('50381'));
      expect(v.totalReturn, mxn('381'));
      expect(v.status, ValuationStatus.complete);
    });

    test('without a manual price the position is unvalued, return unknown', () {
      final v = valueAccount(gbm, entries,
          customAssets: const [amx], now: DateTime.utc(2026, 2, 1));
      expect(v.status, ValuationStatus.partial);
      expect(v.openPositions.single.marketValue, isNull);
      expect(v.totalReturn, isNull);
    });

    test('unknown custom asset (deleted catalogue) is reported, not guessed',
        () {
      final v = valueAccount(gbm, entries, now: DateTime.utc(2026, 2, 1));
      expect(v.issues, isNotEmpty);
    });

    test('fractional SIC quantities use the asset scale', () {
      final v = valueAccount(
        gbm,
        [
          e('d', InvestmentEntryType.deposit, '10000',
              at: DateTime.utc(2026, 1, 2)),
          e('b', InvestmentEntryType.buy, '9000', asset: voo, qty: '0.9375',
              at: DateTime.utc(2026, 1, 3)),
        ],
        quotes: {
          voo.id: PriceQuote(
              assetId: voo.id,
              price: mxn('10000'),
              asOf: DateTime.utc(2026, 1, 4),
              source: kManualPriceSource)
        },
        customAssets: const [voo],
        now: DateTime.utc(2026, 2, 1),
      );
      expect(v.openPositions.single.marketValue, mxn('9375'));
      expect(v.openPositions.single.averageCost, mxn('9600'));
    });
  });

  group('validateManualPrice', () {
    final now = DateTime.utc(2026, 3, 1, 12);
    test('rules', () {
      expect(validateManualPrice(amx, mxn('21.35'), now, now: now), isNull);
      expect(validateManualPrice(amx, mxn('0'), now, now: now), isNotNull);
      expect(
          validateManualPrice(
              amx, mxn('1'), now.add(const Duration(days: 1)), now: now),
          isNotNull);
      expect(validateManualPrice(Assets.btc, mxn('1'), now, now: now), isNotNull,
          reason: 'BTC has a market feed; manual prices are custom-only');
    });
  });

  group('InvestmentsNotifier custom assets', () {
    late _Repo repo;
    late MemoryAssetCatalog catalog;
    late InvestmentsNotifier n;

    setUp(() async {
      repo = _Repo()..accounts['gbm'] = gbm;
      catalog = MemoryAssetCatalog();
      n = InvestmentsNotifier(repo, (_, _) async {}, catalog: catalog);
      await waitFor(() => n.state.hasValue);
    });

    test('put normalizes, persists and enables trades', () async {
      expect(
          await n.putCustomAsset(const Asset(
              id: '${kCustomAssetPrefix}g',
              symbol: ' gmexicob ',
              name: ' Grupo México ',
              assetClass: AssetClass.stock,
              quantityScale: 0)),
          isNull);
      final a = catalog.assets['${kCustomAssetPrefix}g']!;
      expect(a.symbol, 'GMEXICOB');
      expect(a.name, 'Grupo México');
      expect(await n.addEntry(e('d', InvestmentEntryType.deposit, '1000')), isNull);
      final g = n.state.value!.asset(a.id)!;
      expect(
          await n.addEntry(e('b', InvestmentEntryType.buy, '900', asset: g, qty: '10')),
          isNull);
    });

    test('trade with an unknown asset is rejected', () async {
      await n.addEntry(e('d', InvestmentEntryType.deposit, '1000'));
      expect(
          await n.addEntry(
              e('b', InvestmentEntryType.buy, '900', asset: amx, qty: '10')),
          contains('Activo desconocido'));
    });

    test('duplicate ticker is refused', () async {
      await n.putCustomAsset(amx);
      expect(
          await n.putCustomAsset(const Asset(
              id: '${kCustomAssetPrefix}other',
              symbol: 'amxb',
              name: 'dup',
              assetClass: AssetClass.stock,
              quantityScale: 0)),
          contains('Ya existe'));
    });

    test('delete is refused while movements reference it', () async {
      await n.putCustomAsset(amx);
      await n.addEntry(e('d', InvestmentEntryType.deposit, '5000'));
      await n.addEntry(e('b', InvestmentEntryType.buy, '1800', asset: amx, qty: '100'));
      expect(await n.deleteCustomAsset(amx.id), isNotNull);
      expect(catalog.assets, contains(amx.id));
      // Changing decimals would corrupt stored quantities.
      expect(
          await n.putCustomAsset(const Asset(
              id: '${kCustomAssetPrefix}amx',
              symbol: 'AMXB',
              name: 'América Móvil B',
              assetClass: AssetClass.stock,
              quantityScale: 2)),
          isNotNull);
      await n.deleteEntry(n.state.value!.entries.firstWhere((x) => x.id == 'b'));
      expect(await n.deleteCustomAsset(amx.id), isNull);
      expect(catalog.assets, isEmpty);
    });
  });

  group('quoteProvider for custom assets', () {
    test('manual price → manual freshness; nothing → unavailable', () async {
      final repo = _Repo()..accounts['gbm'] = gbm;
      final catalog = MemoryAssetCatalog()..assets[amx.id] = amx;
      final store = _Store();
      final c = ProviderContainer(overrides: [
        investmentRepositoryProvider.overrideWithValue(repo),
        assetCatalogProvider.overrideWithValue(catalog),
        priceStoreProvider.overrideWithValue(store),
      ]);
      addTearDown(c.dispose);
      c.listen(investmentsProvider, (_, _) {});
      await waitFor(() => c.read(investmentsProvider).hasValue);

      final key = (assetId: amx.id, currency: 'MXN');
      var r = await c.read(quoteProvider(key).future);
      expect(r.freshness, QuoteFreshness.unavailable);
      expect(r.quote, isNull);

      // A non-manual stored price for a custom asset is never used.
      await store.saveAll([
        PriceQuote(assetId: amx.id, price: mxn('99'),
            asOf: DateTime.utc(2026, 1, 1), source: 'coingecko'),
      ]);
      c.invalidate(quoteProvider(key));
      r = await c.read(quoteProvider(key).future);
      expect(r.freshness, QuoteFreshness.unavailable);

      await store.saveAll([
        PriceQuote(assetId: amx.id, price: mxn('21.35'),
            asOf: DateTime.utc(2026, 1, 2), source: kManualPriceSource),
      ]);
      c.invalidate(quoteProvider(key));
      r = await c.read(quoteProvider(key).future);
      expect(r.freshness, QuoteFreshness.manual);
      expect(r.quote!.price, mxn('21.35'));
    });
  });

  group('IsarAssetCatalog (real Isar)', () {
    late Isar isar;
    setUpAll(() async => isar = await openTestIsar());
    tearDownAll(() => closeTestIsar(isar));

    test('round-trip and delete', () async {
      final cat = IsarAssetCatalog(isar);
      await cat.putCustomAsset(voo);
      await cat.putCustomAsset(amx);
      final all = await cat.loadCustomAssets();
      expect(all.map((a) => a.symbol), ['AMXB', 'VOO *']);
      final v = all.last;
      expect(v.id, voo.id);
      expect(v.assetClass, AssetClass.etf);
      expect(v.quantityScale, 4);
      expect(v.venue, AssetVenue.sic);
      expect(v.isCustom, isTrue);
      await cat.deleteCustomAsset(amx.id);
      expect((await cat.loadCustomAssets()).single.id, voo.id);
    });

    test('manual prices persist with provenance in the price store', () async {
      final store = IsarPriceStore(isar);
      await store.saveAll([
        PriceQuote(assetId: amx.id, price: mxn('20.10'),
            asOf: DateTime.utc(2026, 1, 1), source: kManualPriceSource),
        PriceQuote(assetId: amx.id, price: mxn('21.35'),
            asOf: DateTime.utc(2026, 1, 8), source: kManualPriceSource),
      ]);
      final last = await store.latest(amx.id, 'MXN');
      expect(last!.price, mxn('21.35'));
      expect(last.source, kManualPriceSource);
    });
  });
}
