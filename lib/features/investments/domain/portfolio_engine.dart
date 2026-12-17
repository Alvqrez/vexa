import 'money.dart';
import 'models/investment_models.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Portfolio valuation engine — pure, deterministic, fully unit-tested.
//
// FINANCIAL RULES (also in docs/architecture/FINANCIAL_RULES.md)
//
// R1  Deposits and withdrawals are contributions, never returns.
//       netContributions = Σdeposits − Σwithdrawals (+ implicit flows, R6)
//       totalReturn      = value − netContributions
// R2  Cost basis uses the weighted-average-cost method. Buy fees are added
//     to basis; sell fees are deducted from proceeds.
//       realized on sell = (proceeds − fee) − basis × (qtySold / qtyHeld)
// R3  Cost basis is conserved: Σ basis removed by sells + remaining basis
//     = Σ buy costs. Hence realized + unrealized + income − fees = totalReturn
//     for market-priced accounts (tested as an invariant).
// R4  Selling more than is held is rejected and reported — never clamped.
// R5  No implicit currency conversion. A price or entry in a currency other
//     than the account's makes that part UNVALUED and is reported.
// R6  Accounts that do not track cash (e.g. a BTC wallet): each buy is an
//     implicit contribution of (cost + fee); each sell's net proceeds an
//     implicit withdrawal; cash income an implicit withdrawal of a return.
// R7  Balance-snapshot accounts (e.g. Mercado Pago): value = latest recorded
//     balance + flows recorded after it (marked estimated). Yield per period
//     = Δbalance − net flows in the period. Without any snapshot, value is
//     estimated as net contributions and total return is UNKNOWN (null) —
//     never assumed to be zero.
// R8  An entry at the same instant as a snapshot is considered included in
//     that snapshot.
// R9  Ordering is by timestamp (UTC), then by type (deposit → buy → sell →
//     income/fee → snapshot), then by insertion order. Stable.
// R10 Any figure that cannot be computed honestly is null, not 0.
// ─────────────────────────────────────────────────────────────────────────────

class ValidationIssue {
  const ValidationIssue(this.message, {this.entryId});
  final String message;
  final String? entryId;

  @override
  String toString() => entryId == null ? message : '$message [$entryId]';
}

enum ValuationStatus {
  /// Every component has a value.
  complete,

  /// Some holdings could not be priced; [AccountValuation.value] covers only
  /// the priced part and [AccountValuation.totalReturn] is null.
  partial,

  /// Value is inferred (snapshot + later flows, or contributions only).
  estimated,

  /// Nothing recorded yet.
  empty,
}

class PositionValuation {
  const PositionValuation({
    required this.asset,
    required this.quantity,
    required this.costBasis,
    required this.realizedPnl,
    this.quote,
  });

  final Asset asset;
  final Quantity quantity;
  final Money costBasis;
  final Money realizedPnl;
  final PriceQuote? quote;

  Money? get averageCost => quantity.unitPriceFor(costBasis);
  Money? get marketValue {
    final q = quote;
    if (q == null) return null;
    return quantity.valueAt(q.price);
  }

  Money? get unrealizedPnl {
    final mv = marketValue;
    if (mv == null) return null;
    return mv - costBasis;
  }

  /// Unrealized return as a fraction of cost basis (null if basis is 0).
  double? get unrealizedPct {
    return unrealizedPnl?.ratioTo(costBasis);
  }

  bool get isOpen => quantity.isPositive;
}

/// One interval between two balance snapshots (or from the first entry to
/// the first snapshot).
class YieldPeriod {
  const YieldPeriod({
    required this.start,
    required this.end,
    required this.startBalance,
    required this.endBalance,
    required this.netFlows,
  });

  final DateTime start;
  final DateTime end;
  final Money startBalance;
  final Money endBalance;
  final Money netFlows;

  /// Return earned in the period, excluding deposits/withdrawals.
  Money get yieldAmount => endBalance - startBalance - netFlows;

  Duration get length => end.difference(start);
}

class AccountValuation {
  const AccountValuation({
    required this.account,
    required this.value,
    required this.netContributions,
    required this.realizedPnl,
    required this.income,
    required this.fees,
    required this.positions,
    required this.status,
    required this.issues,
    this.cash,
    this.valueAsOf,
    this.yieldPeriods = const [],
    this.hasSnapshot = false,
  });

  final InvestmentAccount account;

  /// Current value. See [status] for how complete it is.
  final Money value;
  final Money netContributions;
  final Money realizedPnl;
  final Money income;
  final Money fees;
  final Money? cash;
  final List<PositionValuation> positions;
  final ValuationStatus status;
  final List<ValidationIssue> issues;
  final DateTime? valueAsOf;
  final List<YieldPeriod> yieldPeriods;
  final bool hasSnapshot;

  /// value − net contributions. Null when it cannot be known (R7, R10).
  Money? get totalReturn {
    if (status == ValuationStatus.partial) return null;
    if (account.valuationMethod == ValuationMethod.balanceSnapshot &&
        !hasSnapshot) {
      return null;
    }
    if (status == ValuationStatus.empty) return null;
    return value - netContributions;
  }

  /// Total return as a fraction of net contributions. Simple (not
  /// time-weighted); see performance.dart for Modified Dietz.
  double? get totalReturnPct {
    final r = totalReturn;
    if (r == null || !netContributions.isPositive) return null;
    return r.ratioTo(netContributions);
  }

  Money? get unrealizedPnl {
    var sum = Money.zero(account.currency);
    for (final p in positions) {
      if (!p.isOpen) continue;
      final u = p.unrealizedPnl;
      if (u == null) return null;
      sum += u;
    }
    return sum;
  }

  List<PositionValuation> get openPositions =>
      positions.where((p) => p.isOpen).toList();

  /// Most recent completed yield period (balance-snapshot accounts).
  YieldPeriod? get lastYieldPeriod =>
      yieldPeriods.isEmpty ? null : yieldPeriods.last;
}

int _typeOrder(InvestmentEntryType t) => switch (t) {
  InvestmentEntryType.deposit => 0,
  InvestmentEntryType.withdrawal => 1,
  InvestmentEntryType.buy => 2,
  InvestmentEntryType.sell => 3,
  InvestmentEntryType.income => 4,
  InvestmentEntryType.fee => 5,
  InvestmentEntryType.balanceSnapshot => 6,
};

/// Stable chronological order (rule R9).
List<InvestmentEntry> sortEntries(List<InvestmentEntry> entries) {
  final indexed = [for (var i = 0; i < entries.length; i++) (i, entries[i])];
  indexed.sort((a, b) {
    final t = a.$2.timestamp.toUtc().compareTo(b.$2.timestamp.toUtc());
    if (t != 0) return t;
    final o = _typeOrder(a.$2.type).compareTo(_typeOrder(b.$2.type));
    if (o != 0) return o;
    return a.$1.compareTo(b.$1);
  });
  return [for (final e in indexed) e.$2];
}

/// Validates a single entry in isolation against its account. Returns null
/// when valid. Used by forms before persisting and by the engine.
String? validateEntry(
  InvestmentEntry e,
  InvestmentAccount account, {
  List<Asset> customAssets = const [],
}) {
  if (e.accountId != account.id) return 'La entrada no pertenece a la cuenta';
  if (e.amount.currency != account.currency) {
    return 'Moneda ${e.amount.currency} distinta a la de la cuenta (${account.currency})';
  }
  if (e.fee != null && e.fee!.currency != account.currency) {
    return 'La comisión está en otra moneda';
  }
  if (e.amount.isNegative) return 'El monto no puede ser negativo';
  if (e.fee != null && e.fee!.isNegative) {
    return 'La comisión no puede ser negativa';
  }

  final snapshotAccount =
      account.valuationMethod == ValuationMethod.balanceSnapshot;
  switch (e.type) {
    case InvestmentEntryType.deposit:
    case InvestmentEntryType.withdrawal:
      if (!e.amount.isPositive) return 'El monto debe ser mayor a cero';
      if (!snapshotAccount && !account.tracksCash) {
        return 'Esta cuenta no lleva efectivo: registra compras y ventas';
      }
    case InvestmentEntryType.buy:
    case InvestmentEntryType.sell:
      if (snapshotAccount) {
        return 'Las cuentas por saldo no registran compras/ventas';
      }
      if (e.assetId == null) return 'Falta el activo';
      final asset = Assets.byId(e.assetId!, customAssets);
      if (asset == null) return 'Activo desconocido: ${e.assetId}';
      final q = e.quantity;
      if (q == null || !q.isPositive) {
        return 'La cantidad debe ser mayor a cero';
      }
      if (q.scale != asset.quantityScale) {
        return 'Precisión de cantidad inválida para ${asset.symbol}';
      }
      if (!e.amount.isPositive) return 'El importe debe ser mayor a cero';
    case InvestmentEntryType.income:
    case InvestmentEntryType.fee:
      if (snapshotAccount) {
        return 'En cuentas por saldo el rendimiento se calcula con los saldos registrados';
      }
      if (!e.amount.isPositive) return 'El monto debe ser mayor a cero';
    case InvestmentEntryType.balanceSnapshot:
      if (!snapshotAccount) {
        return 'Solo las cuentas por saldo aceptan saldos registrados';
      }
  }
  return null;
}

class _PositionAcc {
  _PositionAcc(this.asset, String currency)
    : quantity = Quantity.zero(asset.quantityScale),
      basis = Money.zero(currency),
      realized = Money.zero(currency);

  final Asset asset;
  Quantity quantity;
  Money basis;
  Money realized;
}

/// Values a single account.
///
/// [quotes] maps assetId → latest quote. [asOf] is informational only;
/// entries are never filtered by it (future-dated entries are flagged).
AccountValuation valueAccount(
  InvestmentAccount account,
  List<InvestmentEntry> allEntries, {
  Map<String, PriceQuote> quotes = const {},
  List<Asset> customAssets = const [],
  DateTime? now,
}) {
  final cur = account.currency;
  final zero = Money.zero(cur);
  final issues = <ValidationIssue>[];
  final clock = (now ?? DateTime.now()).toUtc();

  final entries = <InvestmentEntry>[];
  for (final e in allEntries.where((e) => e.accountId == account.id)) {
    final err = validateEntry(e, account, customAssets: customAssets);
    if (err != null) {
      issues.add(ValidationIssue(err, entryId: e.id));
      continue;
    }
    if (e.timestamp.toUtc().isAfter(clock.add(const Duration(minutes: 5)))) {
      issues.add(ValidationIssue('Fecha en el futuro', entryId: e.id));
    }
    entries.add(e);
  }
  final ordered = sortEntries(entries);

  if (ordered.isEmpty) {
    return AccountValuation(
      account: account,
      value: zero,
      netContributions: zero,
      realizedPnl: zero,
      income: zero,
      fees: zero,
      positions: const [],
      status: ValuationStatus.empty,
      issues: issues,
    );
  }

  if (account.valuationMethod == ValuationMethod.balanceSnapshot) {
    return _valueSnapshotAccount(account, ordered, issues);
  }
  return _valueMarketAccount(account, ordered, issues, quotes, customAssets);
}

AccountValuation _valueSnapshotAccount(
  InvestmentAccount account,
  List<InvestmentEntry> ordered,
  List<ValidationIssue> issues,
) {
  final zero = Money.zero(account.currency);
  var netContrib = zero;
  var flowsSinceSnapshot = zero;
  Money? lastSnapshot;
  DateTime? lastSnapshotAt;
  final periods = <YieldPeriod>[];
  var periodStart = ordered.first.timestamp.toUtc();
  var periodStartBalance = zero;

  for (final e in ordered) {
    switch (e.type) {
      case InvestmentEntryType.deposit:
        netContrib += e.amount;
        flowsSinceSnapshot += e.amount;
      case InvestmentEntryType.withdrawal:
        netContrib -= e.amount;
        flowsSinceSnapshot -= e.amount;
      case InvestmentEntryType.balanceSnapshot:
        final at = e.timestamp.toUtc();
        periods.add(
          YieldPeriod(
            start: periodStart,
            end: at,
            startBalance: periodStartBalance,
            endBalance: e.amount,
            netFlows: flowsSinceSnapshot,
          ),
        );
        lastSnapshot = e.amount;
        lastSnapshotAt = at;
        periodStart = at;
        periodStartBalance = e.amount;
        flowsSinceSnapshot = zero;
      default:
        break; // rejected by validateEntry
    }
  }

  final hasSnapshot = lastSnapshot != null;
  final value = hasSnapshot ? lastSnapshot + flowsSinceSnapshot : netContrib;
  final estimated = !hasSnapshot || !flowsSinceSnapshot.isZero;
  if (value.isNegative) {
    issues.add(
      const ValidationIssue(
        'El saldo estimado es negativo: revisa retiros y saldos registrados',
      ),
    );
  }

  final totalYield = periods.fold<Money>(zero, (s, p) => s + p.yieldAmount);

  return AccountValuation(
    account: account,
    value: value,
    netContributions: netContrib,
    realizedPnl: zero,
    income: hasSnapshot ? totalYield : zero,
    fees: zero,
    positions: const [],
    status: estimated ? ValuationStatus.estimated : ValuationStatus.complete,
    issues: issues,
    valueAsOf: lastSnapshotAt,
    yieldPeriods: periods,
    hasSnapshot: hasSnapshot,
  );
}

AccountValuation _valueMarketAccount(
  InvestmentAccount account,
  List<InvestmentEntry> ordered,
  List<ValidationIssue> issues,
  Map<String, PriceQuote> quotes,
  List<Asset> customAssets,
) {
  final cur = account.currency;
  final zero = Money.zero(cur);
  var cash = zero;
  var netContrib = zero;
  var income = zero;
  var fees = zero;
  var cashWentNegative = false;
  final positions = <String, _PositionAcc>{};

  for (final e in ordered) {
    final fee = e.fee ?? zero;
    switch (e.type) {
      case InvestmentEntryType.deposit:
        cash += e.amount;
        netContrib += e.amount;
      case InvestmentEntryType.withdrawal:
        cash -= e.amount;
        netContrib -= e.amount;
      case InvestmentEntryType.buy:
        final asset = Assets.byId(e.assetId!, customAssets)!;
        final p = positions.putIfAbsent(
          asset.id,
          () => _PositionAcc(asset, cur),
        );
        final cost = e.amount + fee;
        p.quantity += e.quantity!;
        p.basis += cost;
        fees += fee;
        if (account.tracksCash) {
          cash -= cost;
        } else {
          netContrib += cost; // R6
        }
      case InvestmentEntryType.sell:
        final asset = Assets.byId(e.assetId!, customAssets)!;
        final p = positions[asset.id];
        final q = e.quantity!;
        if (p == null || q > p.quantity) {
          issues.add(
            ValidationIssue(
              'Venta de ${q.toDecimalString()} ${asset.symbol} supera lo que tenías '
              '(${(p?.quantity ?? Quantity.zero(asset.quantityScale)).toDecimalString()})',
              entryId: e.id,
            ),
          ); // R4
          continue;
        }
        // R2: pro-rata basis removal, exact rational then half-even.
        final removed = q == p.quantity
            ? p.basis
            : p.basis.mulRatio(
                BigInt.from(q.units),
                BigInt.from(p.quantity.units),
              );
        final net = e.amount - fee;
        p.realized += net - removed;
        p.basis -= removed;
        p.quantity -= q;
        fees += fee;
        if (account.tracksCash) {
          cash += net;
        } else {
          netContrib -= net; // R6
        }
      case InvestmentEntryType.income:
        income += e.amount;
        if (account.tracksCash) {
          cash += e.amount;
        } else {
          netContrib -= e.amount; // R6: return paid out of the account
        }
      case InvestmentEntryType.fee:
        fees += e.amount;
        if (account.tracksCash) {
          cash -= e.amount;
        } else {
          netContrib += e.amount;
        }
      case InvestmentEntryType.balanceSnapshot:
        break; // rejected by validateEntry
    }
    if (account.tracksCash && cash.isNegative) cashWentNegative = true;
  }

  if (cashWentNegative) {
    issues.add(
      const ValidationIssue(
        'El efectivo de la cuenta fue negativo en algún momento: '
        'probablemente falta registrar un depósito',
      ),
    );
  }

  var value = account.tracksCash ? cash : zero;
  var realized = zero;
  var partial = false;
  DateTime? oldestQuote;
  final result = <PositionValuation>[];

  for (final p in positions.values) {
    realized += p.realized;
    PriceQuote? quote = quotes[p.asset.id];
    if (quote != null && quote.currency != cur) {
      issues.add(
        ValidationIssue(
          'Precio de ${p.asset.symbol} en ${quote.currency}; la cuenta es en $cur. '
          'Sin conversión automática.',
        ),
      ); // R5
      quote = null;
    }
    if (p.quantity.isPositive) {
      if (quote == null) {
        partial = true;
      } else {
        value += p.quantity.valueAt(quote.price);
        final at = quote.asOf.toUtc();
        if (oldestQuote == null || at.isBefore(oldestQuote)) oldestQuote = at;
      }
    }
    result.add(
      PositionValuation(
        asset: p.asset,
        quantity: p.quantity,
        costBasis: p.basis,
        realizedPnl: p.realized,
        quote: quote,
      ),
    );
  }
  result.sort(
    (a, b) => (b.marketValue?.minor ?? b.costBasis.minor).compareTo(
      a.marketValue?.minor ?? a.costBasis.minor,
    ),
  );

  return AccountValuation(
    account: account,
    value: value,
    netContributions: netContrib,
    realizedPnl: realized,
    income: income,
    fees: fees,
    cash: account.tracksCash ? cash : null,
    positions: result,
    status: partial ? ValuationStatus.partial : ValuationStatus.complete,
    issues: issues,
    valueAsOf: oldestQuote,
  );
}

// ── Portfolio ────────────────────────────────────────────────────────────────

class AllocationSlice {
  const AllocationSlice(this.key, this.label, this.value, this.fraction);
  final String key;
  final String label;
  final Money value;
  final double fraction;
}

class PortfolioValuation {
  const PortfolioValuation({
    required this.baseCurrency,
    required this.accounts,
    required this.otherCurrencyAccounts,
    required this.totalValue,
    required this.netContributions,
    required this.totalReturn,
    required this.byClass,
    required this.byAsset,
    required this.isPartial,
    required this.isEstimated,
  });

  final String baseCurrency;

  /// Accounts in [baseCurrency], included in totals.
  final List<AccountValuation> accounts;

  /// Accounts in other currencies: shown separately, never summed (R5).
  final List<AccountValuation> otherCurrencyAccounts;

  final Money totalValue;
  final Money netContributions;

  /// Null if any included account's return is unknown.
  final Money? totalReturn;
  final List<AllocationSlice> byClass;
  final List<AllocationSlice> byAsset;
  final bool isPartial;
  final bool isEstimated;

  bool get isEmpty =>
      accounts.every((a) => a.status == ValuationStatus.empty) &&
      otherCurrencyAccounts.isEmpty;

  double? get totalReturnPct {
    final r = totalReturn;
    if (r == null || !netContributions.isPositive) return null;
    return r.ratioTo(netContributions);
  }
}

PortfolioValuation valuePortfolio(
  List<AccountValuation> valuations, {
  required String baseCurrency,
}) {
  final zero = Money.zero(baseCurrency);
  final included = <AccountValuation>[];
  final other = <AccountValuation>[];
  for (final v in valuations) {
    if (v.account.archived) continue;
    (v.account.currency == baseCurrency ? included : other).add(v);
  }

  var total = zero;
  var contrib = zero;
  Money? ret = zero;
  var partial = false;
  var estimated = false;
  final byClass = <AssetClass, Money>{};
  final byAsset = <String, (String, Money)>{};

  void addTo(AssetClass c, String key, String label, Money m) {
    if (m.isZero) return;
    byClass[c] = (byClass[c] ?? zero) + m;
    final prev = byAsset[key];
    byAsset[key] = (label, (prev?.$2 ?? zero) + m);
  }

  for (final v in included) {
    if (v.status == ValuationStatus.empty) continue;
    total += v.value;
    contrib += v.netContributions;
    final r = v.totalReturn;
    ret = (ret == null || r == null) ? null : ret + r;
    partial |= v.status == ValuationStatus.partial;
    estimated |= v.status == ValuationStatus.estimated;

    if (v.account.valuationMethod == ValuationMethod.balanceSnapshot) {
      addTo(AssetClass.cash, 'acct:${v.account.id}', v.account.name, v.value);
    } else {
      if (v.cash != null && v.cash!.isPositive) {
        addTo(
          AssetClass.cash,
          'cash:${v.account.id}',
          'Efectivo · ${v.account.name}',
          v.cash!,
        );
      }
      for (final p in v.openPositions) {
        final mv = p.marketValue;
        if (mv != null) {
          addTo(p.asset.assetClass, 'asset:${p.asset.id}', p.asset.symbol, mv);
        }
      }
    }
  }

  List<AllocationSlice> slices(Iterable<(String, String, Money)> items) {
    final positive = items.where((i) => i.$3.isPositive).toList()
      ..sort((a, b) => b.$3.minor.compareTo(a.$3.minor));
    final denom = positive.fold<int>(0, (s, i) => s + i.$3.minor);
    return [
      for (final i in positive)
        AllocationSlice(i.$1, i.$2, i.$3, denom == 0 ? 0 : i.$3.minor / denom),
    ];
  }

  return PortfolioValuation(
    baseCurrency: baseCurrency,
    accounts: included,
    otherCurrencyAccounts: other,
    totalValue: total,
    netContributions: contrib,
    totalReturn: ret,
    byClass: slices(
      byClass.entries.map((e) => (e.key.name, e.key.label, e.value)),
    ),
    byAsset: slices(
      byAsset.entries.map((e) => (e.key, e.value.$1, e.value.$2)),
    ),
    isPartial: partial,
    isEstimated: estimated,
  );
}
