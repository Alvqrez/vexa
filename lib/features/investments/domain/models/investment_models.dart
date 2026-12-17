import '../money.dart';

/// Institution an investment account lives at. Determines defaults and which
/// integrations are *possible*; it never implies an integration exists.
/// See docs/integrations/README.md for verified capabilities.
enum InvestmentInstitution { mercadoPago, gbm, bitcoin, other }

extension InvestmentInstitutionX on InvestmentInstitution {
  String get label => switch (this) {
    InvestmentInstitution.mercadoPago => 'Mercado Pago',
    InvestmentInstitution.gbm => 'GBM',
    InvestmentInstitution.bitcoin => 'Bitcoin',
    InvestmentInstitution.other => 'Otra',
  };

  /// Default valuation for new accounts at this institution.
  ValuationMethod get defaultValuation => switch (this) {
    InvestmentInstitution.mercadoPago => ValuationMethod.balanceSnapshot,
    _ => ValuationMethod.marketPriced,
  };

  /// Whether a brokerage-style cash balance is tracked by default.
  bool get defaultTracksCash => this == InvestmentInstitution.gbm;
}

/// How an account's value is determined.
enum ValuationMethod {
  /// Value = the most recent balance the user recorded (e.g. Mercado Pago
  /// remunerated balance). Returns are *derived*:
  ///   return = balance − (deposits − withdrawals).
  /// This is the only way to separate yield from deposits when the provider
  /// exposes no yield API.
  balanceSnapshot,

  /// Value = Σ(holding quantity × market price) (+ cash if tracked).
  marketPriced,
}

enum AssetClass { crypto, stock, etf, fund, cash }

extension AssetClassX on AssetClass {
  String get label => switch (this) {
    AssetClass.crypto => 'Cripto',
    AssetClass.stock => 'Acciones',
    AssetClass.etf => 'ETFs',
    AssetClass.fund => 'Fondos',
    AssetClass.cash => 'Efectivo / rendimiento',
  };
}

/// Where a custom instrument is listed. Informational: it never implies a
/// price feed exists (see docs/integrations/README.md, "GBM").
enum AssetVenue { bmv, biva, sic, other }

extension AssetVenueX on AssetVenue {
  String get label => switch (this) {
    AssetVenue.bmv => 'BMV',
    AssetVenue.biva => 'BIVA',
    AssetVenue.sic => 'SIC',
    AssetVenue.other => 'Otro',
  };
}

/// Prefix of user-defined asset ids, so they can never collide with the
/// built-in catalogue.
const kCustomAssetPrefix = 'custom:';

/// Price source label for prices typed by the user.
const kManualPriceSource = 'manual';

/// A tradable instrument.
class Asset {
  const Asset({
    required this.id,
    required this.symbol,
    required this.name,
    required this.assetClass,
    required this.quantityScale,
    this.marketDataId,
    this.venue,
  });

  /// User-defined (e.g. a GBM ticker). Priced only by manual valuations.
  bool get isCustom => id.startsWith(kCustomAssetPrefix);

  /// Listing venue for custom assets (null for built-ins).
  final AssetVenue? venue;

  final String id;
  final String symbol;
  final String name;
  final AssetClass assetClass;

  /// Decimal places of quantity (BTC 8 = satoshis).
  final int quantityScale;

  /// Identifier at the market-data provider (CoinGecko: "bitcoin").
  /// Null → no automatic pricing; value is unavailable until a price exists.
  final String? marketDataId;
}

/// Built-in asset catalogue. Custom assets (e.g. GBM tickers) are stored by
/// the repository with the same shape.
abstract final class Assets {
  static const btc = Asset(
    id: 'btc',
    symbol: 'BTC',
    name: 'Bitcoin',
    assetClass: AssetClass.crypto,
    quantityScale: 8,
    marketDataId: 'bitcoin',
  );

  static const builtIn = <Asset>[btc];

  /// Max decimals accepted for custom-asset quantities (fractional shares).
  static const maxCustomQuantityScale = 8;

  /// Validates a user-defined asset against the catalogue. Returns a
  /// user-facing error, or null when it can be saved.
  static String? validateCustom(Asset a, List<Asset> existing) {
    if (!a.isCustom) return 'Identificador de activo inválido';
    final symbol = a.symbol.trim();
    if (symbol.isEmpty) return 'Escribe la clave de pizarra (ticker)';
    if (symbol.length > 20) return 'La clave es demasiado larga';
    if (!RegExp(r'^[A-Z0-9][A-Z0-9 .\-/*&]*$').hasMatch(symbol)) {
      return 'Usa letras, números y . - / * & (ej. AMXB, GMEXICOB, VOO *)';
    }
    if (a.name.trim().isEmpty) return 'Escribe el nombre del activo';
    if (a.quantityScale < 0 || a.quantityScale > maxCustomQuantityScale) {
      return 'Decimales de cantidad entre 0 y $maxCustomQuantityScale';
    }
    if (a.marketDataId != null) {
      return 'Los activos personalizados se valúan con precio manual';
    }
    for (final other in [...builtIn, ...existing]) {
      if (other.id != a.id && other.symbol.toUpperCase() == symbol) {
        return 'Ya existe un activo con la clave $symbol';
      }
    }
    return null;
  }

  static Asset? byId(String id, [List<Asset> custom = const []]) {
    for (final a in builtIn) {
      if (a.id == id) return a;
    }
    for (final a in custom) {
      if (a.id == id) return a;
    }
    return null;
  }
}

class InvestmentAccount {
  const InvestmentAccount({
    required this.id,
    required this.name,
    required this.institution,
    required this.currency,
    required this.valuationMethod,
    required this.createdAt,
    this.tracksCash = false,
    this.archived = false,
  });

  final String id;
  final String name;
  final InvestmentInstitution institution;

  /// ISO-4217. All entries of the account are in this currency.
  final String currency;
  final ValuationMethod valuationMethod;

  /// Brokerage-style: buys draw from an in-account cash balance funded by
  /// deposits. When false (e.g. a BTC wallet), each buy is itself the
  /// contribution and each sell's proceeds are a withdrawal.
  final bool tracksCash;
  final DateTime createdAt;
  final bool archived;

  InvestmentAccount copyWith({String? name, bool? archived}) =>
      InvestmentAccount(
        id: id,
        name: name ?? this.name,
        institution: institution,
        currency: currency,
        valuationMethod: valuationMethod,
        tracksCash: tracksCash,
        createdAt: createdAt,
        archived: archived ?? this.archived,
      );
}

enum InvestmentEntryType {
  /// Money moved INTO the investment account. Not a return.
  deposit,

  /// Money moved OUT of the investment account. Not a loss.
  withdrawal,

  /// Asset acquired. [InvestmentEntry.amount] = gross cost (excl. fee).
  buy,

  /// Asset disposed. [InvestmentEntry.amount] = gross proceeds (excl. fee).
  sell,

  /// Interest / dividend / staking paid out in cash. This IS a return.
  income,

  /// Explicit fee or commission not attached to a trade.
  fee,

  /// "The balance was X at this moment" (balanceSnapshot accounts only).
  balanceSnapshot,
}

extension InvestmentEntryTypeX on InvestmentEntryType {
  String get label => switch (this) {
    InvestmentEntryType.deposit => 'Depósito',
    InvestmentEntryType.withdrawal => 'Retiro',
    InvestmentEntryType.buy => 'Compra',
    InvestmentEntryType.sell => 'Venta',
    InvestmentEntryType.income => 'Rendimiento / dividendo',
    InvestmentEntryType.fee => 'Comisión',
    InvestmentEntryType.balanceSnapshot => 'Saldo registrado',
  };
}

/// Where a record came from. Mock/demo data must never be stored with
/// [manual] or [api] provenance.
enum EntrySource { manual, csvImport, api }

class InvestmentEntry {
  const InvestmentEntry({
    required this.id,
    required this.accountId,
    required this.type,
    required this.timestamp,
    required this.amount,
    this.assetId,
    this.quantity,
    this.fee,
    this.linkedCashAccountId,
    this.source = EntrySource.manual,
    this.note,
    this.externalRef,
  });

  final String id;
  final String accountId;
  final InvestmentEntryType type;

  /// Always stored and compared in UTC to avoid DST / timezone drift.
  final DateTime timestamp;

  /// Cash leg. Meaning depends on [type] (see enum docs). Always ≥ 0; the
  /// type, not the sign, carries direction.
  final Money amount;

  final String? assetId;
  final Quantity? quantity;

  /// Trade commission (buy/sell only). Added to cost basis on buys and
  /// deducted from proceeds on sells.
  final Money? fee;

  /// Legacy cash account the money came from / went to. When set, the cash
  /// account balance moves by the same amount — a transfer, never an
  /// income/expense, so it cannot be double-counted in monthly stats.
  final String? linkedCashAccountId;

  final EntrySource source;
  final String? note;

  /// Provider-side id for idempotent imports (dedupe on re-import).
  final String? externalRef;
}

/// A market price observation: price of ONE whole unit of [assetId].
class PriceQuote {
  const PriceQuote({
    required this.assetId,
    required this.price,
    required this.asOf,
    required this.source,
  });

  final String assetId;
  final Money price;
  final DateTime asOf;
  final String source;

  String get currency => price.currency;
}
