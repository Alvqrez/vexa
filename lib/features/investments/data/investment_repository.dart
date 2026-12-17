import 'package:isar/isar.dart';
import '../../../core/data/isar_service.dart';
import '../domain/money.dart';
import '../domain/models/investment_models.dart';

/// Persistence boundary for the investment domain. The interface keeps the
/// notifier testable with an in-memory fake (see test/investments/fakes.dart).
abstract interface class InvestmentRepository {
  Future<List<InvestmentAccount>> loadAccounts();
  Future<List<InvestmentEntry>> loadEntries();
  Future<void> putAccount(InvestmentAccount account);

  /// Deletes the account AND all of its entries atomically.
  Future<void> deleteAccount(String accountId);
  Future<void> putEntry(InvestmentEntry entry);
  Future<void> deleteEntry(String entryId);
}

/// Historical price storage.
abstract interface class PriceStore {
  Future<void> saveAll(List<PriceQuote> quotes);
  Future<PriceQuote?> latest(String assetId, String currency);
  Future<List<PriceQuote>> history(
    String assetId,
    String currency, {
    DateTime? since,
  });
}

/// User-defined instruments (GBM/BMV tickers…). Separate from
/// [InvestmentRepository] so existing fakes and callers are unaffected.
abstract interface class AssetCatalogRepository {
  Future<List<Asset>> loadCustomAssets();
  Future<void> putCustomAsset(Asset asset);
  Future<void> deleteCustomAsset(String assetId);
}

class MemoryAssetCatalog implements AssetCatalogRepository {
  final assets = <String, Asset>{};
  @override
  Future<List<Asset>> loadCustomAssets() async => assets.values.toList();
  @override
  Future<void> putCustomAsset(Asset a) async => assets[a.id] = a;
  @override
  Future<void> deleteCustomAsset(String id) async => assets.remove(id);
}

// ── Isar mapping ─────────────────────────────────────────────────────────────

T _enumByName<T extends Enum>(List<T> values, String name, T fallback) {
  for (final v in values) {
    if (v.name == name) return v;
  }
  return fallback;
}

IsarInvestmentAccount accountToRow(InvestmentAccount a) =>
    IsarInvestmentAccount()
      ..accountId = a.id
      ..name = a.name
      ..institutionStr = a.institution.name
      ..currency = a.currency
      ..valuationStr = a.valuationMethod.name
      ..tracksCash = a.tracksCash
      ..createdAt = a.createdAt.toUtc()
      ..archived = a.archived;

InvestmentAccount rowToAccount(IsarInvestmentAccount r) => InvestmentAccount(
  id: r.accountId,
  name: r.name,
  institution: _enumByName(
    InvestmentInstitution.values,
    r.institutionStr,
    InvestmentInstitution.other,
  ),
  currency: r.currency,
  valuationMethod: _enumByName(
    ValuationMethod.values,
    r.valuationStr,
    ValuationMethod.marketPriced,
  ),
  tracksCash: r.tracksCash,
  createdAt: r.createdAt.toUtc(),
  archived: r.archived,
);

IsarInvestmentEntry entryToRow(InvestmentEntry e) => IsarInvestmentEntry()
  ..entryId = e.id
  ..accountId = e.accountId
  ..typeStr = e.type.name
  ..timestamp = e.timestamp.toUtc()
  ..amountMinor = e.amount.minor
  ..currency = e.amount.currency
  ..assetId = e.assetId
  ..quantityUnits = e.quantity?.units
  ..quantityScale = e.quantity?.scale
  ..feeMinor = e.fee?.minor
  ..linkedCashAccountId = e.linkedCashAccountId
  ..sourceStr = e.source.name
  ..note = e.note
  ..externalRef = e.externalRef
  ..createdAt = DateTime.now().toUtc();

/// Rows with an unknown type are skipped by the caller (returns null) rather
/// than being coerced into a wrong meaning.
InvestmentEntry? rowToEntry(IsarInvestmentEntry r) {
  InvestmentEntryType? type;
  for (final t in InvestmentEntryType.values) {
    if (t.name == r.typeStr) type = t;
  }
  if (type == null) return null;
  return InvestmentEntry(
    id: r.entryId,
    accountId: r.accountId,
    type: type,
    timestamp: r.timestamp.toUtc(),
    amount: Money(r.amountMinor, r.currency),
    assetId: r.assetId,
    quantity: (r.quantityUnits != null && r.quantityScale != null)
        ? Quantity(r.quantityUnits!, r.quantityScale!)
        : null,
    fee: r.feeMinor == null ? null : Money(r.feeMinor!, r.currency),
    linkedCashAccountId: r.linkedCashAccountId,
    source: _enumByName(EntrySource.values, r.sourceStr, EntrySource.manual),
    note: r.note,
    externalRef: r.externalRef,
  );
}

String priceKey(String assetId, String currency, DateTime asOf) =>
    '$assetId|$currency|${asOf.toUtc().millisecondsSinceEpoch}';

class IsarInvestmentRepository implements InvestmentRepository {
  IsarInvestmentRepository(this._isar);
  final Isar _isar;

  @override
  Future<List<InvestmentAccount>> loadAccounts() async {
    final rows = await _isar.isarInvestmentAccounts.where().findAll();
    return rows.map(rowToAccount).toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  }

  @override
  Future<List<InvestmentEntry>> loadEntries() async {
    final rows = await _isar.isarInvestmentEntrys.where().findAll();
    // Note: no `?element` syntax — isar_generator's parser rejects it.
    return rows.map(rowToEntry).whereType<InvestmentEntry>().toList();
  }

  @override
  Future<void> putAccount(InvestmentAccount account) => _isar.writeTxn(
    () => _isar.isarInvestmentAccounts.putByAccountId(accountToRow(account)),
  );

  @override
  Future<void> deleteAccount(String accountId) => _isar.writeTxn(() async {
    await _isar.isarInvestmentEntrys
        .filter()
        .accountIdEqualTo(accountId)
        .deleteAll();
    await _isar.isarInvestmentAccounts.deleteByAccountId(accountId);
  });

  @override
  Future<void> putEntry(InvestmentEntry entry) => _isar.writeTxn(
    () => _isar.isarInvestmentEntrys.putByEntryId(entryToRow(entry)),
  );

  @override
  Future<void> deleteEntry(String entryId) =>
      _isar.writeTxn(() => _isar.isarInvestmentEntrys.deleteByEntryId(entryId));
}

class IsarPriceStore implements PriceStore {
  IsarPriceStore(this._isar);
  final Isar _isar;

  @override
  Future<void> saveAll(List<PriceQuote> quotes) async {
    if (quotes.isEmpty) return;
    await _isar.writeTxn(
      () => _isar.isarPricePoints.putAll([
        for (final q in quotes)
          IsarPricePoint()
            ..key = priceKey(q.assetId, q.currency, q.asOf)
            ..assetId = q.assetId
            ..currency = q.currency
            ..asOf = q.asOf.toUtc()
            ..priceMinor = q.price.minor
            ..source = q.source,
      ]),
    );
  }

  PriceQuote _toQuote(IsarPricePoint r) => PriceQuote(
    assetId: r.assetId,
    price: Money(r.priceMinor, r.currency),
    asOf: r.asOf.toUtc(),
    source: r.source,
  );

  @override
  Future<PriceQuote?> latest(String assetId, String currency) async {
    final row = await _isar.isarPricePoints
        .filter()
        .assetIdEqualTo(assetId)
        .currencyEqualTo(currency)
        .sortByAsOfDesc()
        .findFirst();
    return row == null ? null : _toQuote(row);
  }

  @override
  Future<List<PriceQuote>> history(
    String assetId,
    String currency, {
    DateTime? since,
  }) async {
    var q = _isar.isarPricePoints
        .filter()
        .assetIdEqualTo(assetId)
        .currencyEqualTo(currency);
    if (since != null) q = q.asOfGreaterThan(since.toUtc());
    final rows = await q.sortByAsOf().findAll();
    return rows.map(_toQuote).toList();
  }
}

IsarCustomAsset customAssetToRow(Asset a) => IsarCustomAsset()
  ..assetId = a.id
  ..symbol = a.symbol
  ..name = a.name
  ..assetClassStr = a.assetClass.name
  ..quantityScale = a.quantityScale
  ..venueStr = a.venue?.name
  ..createdAt = DateTime.now().toUtc();

Asset rowToCustomAsset(IsarCustomAsset r) => Asset(
  id: r.assetId,
  symbol: r.symbol,
  name: r.name,
  assetClass: _enumByName(AssetClass.values, r.assetClassStr, AssetClass.stock),
  quantityScale: r.quantityScale,
  venue: r.venueStr == null
      ? null
      : _enumByName(AssetVenue.values, r.venueStr!, AssetVenue.other),
);

class IsarAssetCatalog implements AssetCatalogRepository {
  IsarAssetCatalog(this._isar);
  final Isar _isar;

  @override
  Future<List<Asset>> loadCustomAssets() async {
    final rows = await _isar.isarCustomAssets.where().findAll();
    return rows.map(rowToCustomAsset).toList()
      ..sort((a, b) => a.symbol.compareTo(b.symbol));
  }

  @override
  Future<void> putCustomAsset(Asset asset) => _isar.writeTxn(
    () => _isar.isarCustomAssets.putByAssetId(customAssetToRow(asset)),
  );

  @override
  Future<void> deleteCustomAsset(String assetId) =>
      _isar.writeTxn(() => _isar.isarCustomAssets.deleteByAssetId(assetId));
}
