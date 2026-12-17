import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/providers/isar_provider.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../../home/presentation/providers/home_provider.dart';
import '../../data/investment_repository.dart';
import '../../data/market_data/market_data.dart';
import '../../domain/cash_link.dart';
import '../../domain/money.dart';
import '../../domain/models/investment_models.dart';
import '../../domain/portfolio_engine.dart';
import '../../../../core/money/cash_money.dart';

// ── State ────────────────────────────────────────────────────────────────────

class InvestmentsState {
  const InvestmentsState({
    this.accounts = const [],
    this.entries = const [],
    this.customAssets = const [],
  });

  final List<InvestmentAccount> accounts;
  final List<InvestmentEntry> entries;

  /// User-defined instruments (GBM/BMV tickers…), priced manually.
  final List<Asset> customAssets;

  Asset? asset(String id) => Assets.byId(id, customAssets);

  List<InvestmentEntry> entriesFor(String accountId) =>
      entries.where((e) => e.accountId == accountId).toList();

  InvestmentAccount? account(String id) {
    for (final a in accounts) {
      if (a.id == id) return a;
    }
    return null;
  }

  InvestmentsState copyWith({
    List<InvestmentAccount>? accounts,
    List<InvestmentEntry>? entries,
    List<Asset>? customAssets,
  }) => InvestmentsState(
    accounts: accounts ?? this.accounts,
    entries: entries ?? this.entries,
    customAssets: customAssets ?? this.customAssets,
  );
}

/// Applies a signed delta to a legacy cash account (Cartera).
typedef CashAdjuster =
    Future<void> Function(String cashAccountId, double delta);

/// Owns investment accounts + entries. Write order mirrors the rest of the
/// app: persist first, then mutate state, then side-effects (cash links),
/// rolling back the persisted record if a side-effect fails.
class InvestmentsNotifier extends StateNotifier<AsyncValue<InvestmentsState>> {
  InvestmentsNotifier(
    this._repo,
    this._adjustCash, {
    AssetCatalogRepository? catalog,
  }) : _catalog = catalog ?? MemoryAssetCatalog(),
       super(const AsyncValue.loading()) {
    load();
  }

  final InvestmentRepository _repo;
  final CashAdjuster _adjustCash;
  final AssetCatalogRepository _catalog;

  InvestmentsState get _current =>
      state.valueOrNull ?? const InvestmentsState();

  Future<void> load() async {
    state = const AsyncValue.loading();
    try {
      final accounts = await _repo.loadAccounts();
      final entries = await _repo.loadEntries();
      final assets = await _catalog.loadCustomAssets();
      state = AsyncValue.data(
        InvestmentsState(
          accounts: accounts,
          entries: entries,
          customAssets: assets,
        ),
      );
    } catch (e, st) {
      debugPrint('InvestmentsNotifier.load failed: $e');
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> addAccount(InvestmentAccount account) async {
    await _repo.putAccount(account);
    final s = _current;
    state = AsyncValue.data(s.copyWith(accounts: [...s.accounts, account]));
  }

  Future<void> updateAccount(InvestmentAccount account) async {
    await _repo.putAccount(account);
    final s = _current;
    state = AsyncValue.data(
      s.copyWith(
        accounts: [
          for (final a in s.accounts) a.id == account.id ? account : a,
        ],
      ),
    );
  }

  /// Total cash that deleting [accountId] would return to Cartera accounts.
  Map<String, Money> cashReversalFor(String accountId) {
    final out = <String, Money>{};
    for (final e in _current.entriesFor(accountId)) {
      final eff = cashLinkEffect(e);
      if (eff == null) continue;
      final id = e.linkedCashAccountId!;
      out[id] = (out[id] ?? Money.zero(eff.currency)) - eff;
    }
    return out;
  }

  /// Deletes the account and its entries, undoing linked cash movements
  /// (same semantics as deleting each entry). Prefer archiving to keep
  /// history.
  Future<void> deleteAccount(String accountId) async {
    final reversal = cashReversalFor(accountId);
    await _repo.deleteAccount(accountId);
    final s = _current;
    state = AsyncValue.data(
      s.copyWith(
        accounts: s.accounts.where((a) => a.id != accountId).toList(),
        entries: s.entries.where((e) => e.accountId != accountId).toList(),
      ),
    );
    for (final r in reversal.entries) {
      if (r.value.isZero) continue;
      try {
        await _adjustCash(r.key, r.value.toDouble());
      } catch (e) {
        debugPrint('deleteAccount: cash reversal failed for ${r.key}: $e');
      }
    }
  }

  /// Validates [entry] in the context of the account's full history and
  /// persists it. Returns a user-facing error, or null on success.
  Future<String?> addEntry(InvestmentEntry entry) async {
    final s = _current;
    final account = s.account(entry.accountId);
    if (account == null) return 'Cuenta no encontrada';
    final err = validateEntry(entry, account, customAssets: s.customAssets);
    if (err != null) return err;
    final contextErr = _newIssueFor(account, [
      ...s.entriesFor(account.id),
      entry,
    ], s.entriesFor(account.id));
    if (contextErr != null) return contextErr;

    await _repo.putEntry(entry);
    state = AsyncValue.data(s.copyWith(entries: [...s.entries, entry]));

    final eff = cashLinkEffect(entry);
    if (eff != null && !eff.isZero) {
      try {
        await _adjustCash(entry.linkedCashAccountId!, eff.toDouble());
      } catch (e) {
        // Roll back so the investment record and the cash balance never
        // disagree.
        await _repo.deleteEntry(entry.id);
        state = AsyncValue.data(s);
        return 'No se pudo actualizar la cuenta vinculada. No se guardó el movimiento.';
      }
    }
    return null;
  }

  /// Deletes [entry], undoing its cash link. Refuses if removing it would
  /// make later history invalid (e.g. deleting a buy that a sell depends on).
  Future<String?> deleteEntry(InvestmentEntry entry) async {
    final s = _current;
    final account = s.account(entry.accountId);
    if (account != null) {
      final before = s.entriesFor(account.id);
      final after = before.where((e) => e.id != entry.id).toList();
      final err = _newIssueFor(account, after, before);
      if (err != null) {
        return 'No se puede eliminar: $err';
      }
    }
    await _repo.deleteEntry(entry.id);
    state = AsyncValue.data(
      s.copyWith(entries: s.entries.where((e) => e.id != entry.id).toList()),
    );
    final eff = cashLinkEffect(entry);
    if (eff != null && !eff.isZero) {
      try {
        await _adjustCash(entry.linkedCashAccountId!, -eff.toDouble());
      } catch (e) {
        await _repo.putEntry(entry);
        state = AsyncValue.data(s);
        return 'No se pudo revertir el saldo de la cuenta vinculada. No se eliminó.';
      }
    }
    return null;
  }

  /// Adds or edits a user-defined asset. Returns a user-facing error.
  Future<String?> putCustomAsset(Asset asset) async {
    final s = _current;
    final normalized = Asset(
      id: asset.id,
      symbol: asset.symbol.trim().toUpperCase(),
      name: asset.name.trim(),
      assetClass: asset.assetClass,
      quantityScale: asset.quantityScale,
      venue: asset.venue,
    );
    final err = Assets.validateCustom(normalized, s.customAssets);
    if (err != null) return err;
    final existing = s.asset(normalized.id);
    if (existing != null &&
        existing.quantityScale != normalized.quantityScale &&
        s.entries.any((e) => e.assetId == normalized.id)) {
      return 'No se pueden cambiar los decimales de un activo con movimientos';
    }
    await _catalog.putCustomAsset(normalized);
    state = AsyncValue.data(
      s.copyWith(
        customAssets: [
          for (final a in s.customAssets)
            if (a.id != normalized.id) a,
          normalized,
        ]..sort((a, b) => a.symbol.compareTo(b.symbol)),
      ),
    );
    return null;
  }

  /// Deletes a custom asset only when no movement references it (history
  /// is never orphaned).
  Future<String?> deleteCustomAsset(String assetId) async {
    final s = _current;
    if (s.entries.any((e) => e.assetId == assetId)) {
      return 'El activo tiene movimientos; elimínalos primero';
    }
    await _catalog.deleteCustomAsset(assetId);
    state = AsyncValue.data(
      s.copyWith(
        customAssets: s.customAssets.where((a) => a.id != assetId).toList(),
      ),
    );
    return null;
  }

  /// Returns the first validation issue present in [candidate] but not in
  /// [baseline] (e.g. an oversell introduced by the change).
  String? _newIssueFor(
    InvestmentAccount account,
    List<InvestmentEntry> candidate,
    List<InvestmentEntry> baseline,
  ) {
    String sig(ValidationIssue i) => '${i.entryId}|${i.message}';
    final now = DateTime.now();
    final assets = _current.customAssets;
    final base = valueAccount(
      account,
      baseline,
      now: now,
      customAssets: assets,
    ).issues.map(sig).toSet();
    for (final i in valueAccount(
      account,
      candidate,
      now: now,
      customAssets: assets,
    ).issues) {
      if (!base.contains(sig(i))) return i.message;
    }
    return null;
  }
}

final investmentRepositoryProvider = Provider<InvestmentRepository>(
  (ref) => IsarInvestmentRepository(ref.watch(isarProvider)),
);

final investmentsProvider =
    StateNotifierProvider<InvestmentsNotifier, AsyncValue<InvestmentsState>>((
      ref,
    ) {
      return InvestmentsNotifier(
        ref.watch(investmentRepositoryProvider),
        (id, delta) =>
            ref.read(accountsProvider.notifier).adjustBalance(id, delta),
        catalog: ref.watch(assetCatalogProvider),
      );
    });

final assetCatalogProvider = Provider<AssetCatalogRepository>(
  (ref) => IsarAssetCatalog(ref.watch(isarProvider)),
);

// ── Market data ──────────────────────────────────────────────────────────────

final priceStoreProvider = Provider<PriceStore>(
  (ref) => IsarPriceStore(ref.watch(isarProvider)),
);

final marketDataServiceProvider = Provider<MarketDataService>(
  (ref) => MarketDataService(
    source: CoinGeckoSource(),
    store: ref.watch(priceStoreProvider),
  ),
);

typedef QuoteKey = ({String assetId, String currency});

final quoteProvider = FutureProvider.family<QuoteResult, QuoteKey>((
  ref,
  key,
) async {
  final custom = ref.watch(
    investmentsProvider.select(
      (s) => s.valueOrNull?.customAssets ?? const <Asset>[],
    ),
  );
  final asset = Assets.byId(key.assetId, custom);
  if (asset == null) {
    return const QuoteResult(freshness: QuoteFreshness.unavailable);
  }
  if (asset.isCustom) {
    // Custom assets have no feed: only the user's own valuations, labelled
    // as manual — never presented as market data.
    final q = await ref
        .watch(priceStoreProvider)
        .latest(asset.id, key.currency);
    return q == null || q.source != kManualPriceSource
        ? const QuoteResult(freshness: QuoteFreshness.unavailable)
        : QuoteResult(quote: q, freshness: QuoteFreshness.manual);
  }
  if (asset.marketDataId == null) {
    return const QuoteResult(freshness: QuoteFreshness.unavailable);
  }
  return ref.watch(marketDataServiceProvider).quote(asset, key.currency);
});

/// Asset/currency pairs that need a price: auto-priceable positions and
/// custom assets (manual valuations).
final neededQuotesProvider = Provider<Set<QuoteKey>>((ref) {
  final s = ref.watch(investmentsProvider).valueOrNull;
  if (s == null) return const {};
  final out = <QuoteKey>{};
  for (final a in s.accounts) {
    if (a.archived || a.valuationMethod != ValuationMethod.marketPriced) {
      continue;
    }
    for (final e in s.entriesFor(a.id)) {
      if (e.assetId == null) continue;
      final asset = s.asset(e.assetId!);
      if (asset != null && (asset.isCustom || asset.marketDataId != null)) {
        out.add((assetId: e.assetId!, currency: a.currency));
      }
    }
  }
  return out;
});

/// Forces a provider refetch for every needed quote (pull-to-refresh).
/// Custom assets are only re-read from local storage.
Future<void> refreshQuotes(WidgetRef ref) async {
  final service = ref.read(marketDataServiceProvider);
  final custom =
      ref.read(investmentsProvider).valueOrNull?.customAssets ?? const [];
  for (final k in ref.read(neededQuotesProvider)) {
    final asset = Assets.byId(k.assetId, custom);
    if (asset != null && !asset.isCustom) {
      await service.quote(asset, k.currency, force: true);
    }
    ref.invalidate(quoteProvider(k));
  }
}

/// Validates and stores a manual valuation for a custom asset.
/// Returns a user-facing error, or null on success.
String? validateManualPrice(
  Asset asset,
  Money price,
  DateTime asOf, {
  DateTime? now,
}) {
  if (!asset.isCustom) {
    return 'Este activo tiene precio de mercado automático';
  }
  if (!price.isPositive) return 'El precio debe ser mayor a cero';
  final clock = (now ?? DateTime.now()).toUtc();
  if (asOf.toUtc().isAfter(clock.add(const Duration(minutes: 5)))) {
    return 'La fecha del precio no puede estar en el futuro';
  }
  return null;
}

Future<String?> recordManualPrice(
  WidgetRef ref, {
  required Asset asset,
  required Money price,
  required DateTime asOf,
}) async {
  final err = validateManualPrice(asset, price, asOf);
  if (err != null) return err;
  await ref.read(priceStoreProvider).saveAll([
    PriceQuote(
      assetId: asset.id,
      price: price,
      asOf: asOf.toUtc(),
      source: kManualPriceSource,
    ),
  ]);
  ref.invalidate(quoteProvider((assetId: asset.id, currency: price.currency)));
  return null;
}

// ── Valuation ────────────────────────────────────────────────────────────────

class PortfolioView {
  const PortfolioView({
    required this.portfolio,
    required this.valuations,
    required this.quotes,
    required this.quotesLoading,
  });

  final PortfolioValuation portfolio;
  final Map<String, AccountValuation> valuations;
  final Map<QuoteKey, QuoteResult> quotes;
  final bool quotesLoading;

  /// Worst freshness across the quotes in use (drives the provenance badge).
  QuoteFreshness? get worstFreshness {
    QuoteFreshness? worst;
    for (final q in quotes.values) {
      if (worst == null || q.freshness.index > worst.index) worst = q.freshness;
    }
    return worst;
  }
}

final portfolioProvider = Provider<AsyncValue<PortfolioView>>((ref) {
  final async = ref.watch(investmentsProvider);
  final base = ref.watch(currencyCodeProvider);
  return async.whenData((s) {
    final quotes = <QuoteKey, QuoteResult>{};
    var loading = false;
    for (final k in ref.watch(neededQuotesProvider)) {
      final q = ref.watch(quoteProvider(k));
      if (q.isLoading && !q.hasValue) loading = true;
      final v = q.valueOrNull;
      if (v != null) quotes[k] = v;
    }
    final valuations = <String, AccountValuation>{};
    for (final a in s.accounts) {
      final accountQuotes = <String, PriceQuote>{
        for (final entry in quotes.entries)
          if (entry.key.currency == a.currency && entry.value.quote != null)
            entry.key.assetId: entry.value.quote!,
      };
      valuations[a.id] = valueAccount(
        a,
        s.entriesFor(a.id),
        quotes: accountQuotes,
        customAssets: s.customAssets,
      );
    }
    return PortfolioView(
      portfolio: valuePortfolio(valuations.values.toList(), baseCurrency: base),
      valuations: valuations,
      quotes: quotes,
      quotesLoading: loading,
    );
  });
});

/// Net worth = cash accounts (Cartera) + investments in the base currency.
/// Investment money moved from Cartera via a cash link has already left the
/// cash balance, so nothing is counted twice.
class NetWorth {
  const NetWorth({
    required this.cash,
    required this.investments,
    required this.investmentsPartial,
    required this.investmentsEstimated,
  });

  final double cash;

  /// Null while loading or when there are no investment accounts.
  final double? investments;
  final bool investmentsPartial;
  final bool investmentsEstimated;

  /// Exact to the cent.
  double get total => addCash(cash, investments ?? 0);
}

final netWorthProvider = Provider<NetWorth>((ref) {
  final cash = ref.watch(totalBalanceProvider);
  final view = ref.watch(portfolioProvider).valueOrNull;
  final pf = view?.portfolio;
  final has = pf != null && pf.accounts.isNotEmpty && !pf.isEmpty;
  return NetWorth(
    cash: cash,
    investments: has ? pf.totalValue.toDouble() : null,
    investmentsPartial: pf?.isPartial ?? false,
    investmentsEstimated: pf?.isEstimated ?? false,
  );
});
