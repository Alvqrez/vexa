/// Exact monetary arithmetic for the investment domain.
///
/// Why not `double`: binary floating point cannot represent most decimal
/// fractions (0.1 + 0.2 != 0.3). Over hundreds of buys, sells and yields those
/// errors accumulate into wrong cost bases and P/L. Every amount here is an
/// integer count of the currency's minor unit (centavos, cents, satoshis) and
/// every division states its rounding mode.
///
/// The cash ledger (accounts/transactions/…) persists integer cents too (see
/// `core/money/cash_money.dart`); values cross into this layer through
/// [Money.fromDouble] / [Money.toDouble], which round explicitly.
library;

import '../../../core/money/decimal.dart';

export '../../../core/money/decimal.dart';

/// ISO-4217 metadata needed for exact arithmetic.
class CurrencyInfo {
  const CurrencyInfo(this.code, this.decimals, this.symbol);
  final String code;
  final int decimals;
  final String symbol;
}

/// Currencies the app knows the minor-unit exponent for. Unknown codes are
/// rejected instead of guessed.
const Map<String, CurrencyInfo> kCurrencies = {
  'MXN': CurrencyInfo('MXN', 2, r'$'),
  'USD': CurrencyInfo('USD', 2, r'$'),
  'EUR': CurrencyInfo('EUR', 2, '€'),
  'GBP': CurrencyInfo('GBP', 2, '£'),
  'ARS': CurrencyInfo('ARS', 2, r'$'),
  'COP': CurrencyInfo('COP', 2, r'$'),
  'CLP': CurrencyInfo('CLP', 0, r'$'),
  'BRL': CurrencyInfo('BRL', 2, r'R$'),
  'PEN': CurrencyInfo('PEN', 2, 'S/'),
  'CAD': CurrencyInfo('CAD', 2, r'$'),
  'JPY': CurrencyInfo('JPY', 0, '¥'),
  'CHF': CurrencyInfo('CHF', 2, 'CHF'),
};

CurrencyInfo currencyInfo(String code) {
  final info = kCurrencies[code.toUpperCase()];
  if (info == null) {
    throw ArgumentError.value(code, 'currency', 'Unsupported currency');
  }
  return info;
}

/// Thrown when two amounts in different currencies are combined.
class CurrencyMismatchError extends StateError {
  CurrencyMismatchError(String a, String b)
    : super('Currency mismatch: $a vs $b (convert explicitly first)');
}

String _formatScaled(BigInt value, int scale) {
  final negative = value.isNegative;
  final digits = value.abs().toString().padLeft(scale + 1, '0');
  if (scale == 0) return '${negative ? '-' : ''}$digits';
  final i = digits.length - scale;
  return '${negative ? '-' : ''}${digits.substring(0, i)}.${digits.substring(i)}';
}

/// An exact amount of money: [minor] units of [currency].
class Money implements Comparable<Money> {
  const Money(this.minor, this.currency);

  final int minor;
  final String currency;

  factory Money.zero(String currency) => Money(0, currency);

  /// Parses a user-entered decimal ("1,234.56"). Throws on excess precision.
  factory Money.parse(String input, String currency) {
    final info = currencyInfo(currency);
    final v = parseScaledDecimal(input, info.decimals);
    return Money(v.toInt(), info.code);
  }

  /// Boundary conversion from the legacy `double` layer and float-encoded
  /// API payloads. Goes through the shortest round-trip decimal string, so
  /// 0.1 becomes exactly 10 cents rather than 0.1000000000000000055…
  factory Money.fromDouble(double value, String currency) {
    if (value.isNaN || value.isInfinite) {
      throw ArgumentError.value(value, 'value', 'Not a finite number');
    }
    final info = currencyInfo(currency);
    final str = doubleToPlainString(value);
    final v = parseScaledDecimal(str, info.decimals, roundExcess: true);
    return Money(v.toInt(), info.code);
  }

  int get decimals => currencyInfo(currency).decimals;
  bool get isZero => minor == 0;
  bool get isNegative => minor < 0;
  bool get isPositive => minor > 0;

  void _check(Money other) {
    if (other.currency != currency) {
      throw CurrencyMismatchError(currency, other.currency);
    }
  }

  Money operator +(Money o) {
    _check(o);
    return Money(minor + o.minor, currency);
  }

  Money operator -(Money o) {
    _check(o);
    return Money(minor - o.minor, currency);
  }

  Money operator -() => Money(-minor, currency);

  Money abs() => Money(minor.abs(), currency);

  /// Multiplies by the exact rational [numerator]/[denominator], rounding
  /// half-even. Used for pro-rata cost-basis removal.
  Money mulRatio(BigInt numerator, BigInt denominator) => Money(
    divRoundHalfEven(BigInt.from(minor) * numerator, denominator).toInt(),
    currency,
  );

  bool operator <(Money o) {
    _check(o);
    return minor < o.minor;
  }

  bool operator >(Money o) {
    _check(o);
    return minor > o.minor;
  }

  bool operator <=(Money o) => !(this > o);
  bool operator >=(Money o) => !(this < o);

  @override
  int compareTo(Money o) {
    _check(o);
    return minor.compareTo(o.minor);
  }

  /// Ratio of two amounts in the same currency, for display (percentages).
  /// Returns null when [denominator] is zero instead of producing Infinity.
  double? ratioTo(Money denominator) {
    _check(denominator);
    if (denominator.minor == 0) return null;
    return minor / denominator.minor;
  }

  /// Display/bridge only. Never feed the result back into arithmetic here.
  double toDouble() => minor / pow10(decimals).toDouble();

  /// Exact decimal string, e.g. "1234.50".
  String toDecimalString() => _formatScaled(BigInt.from(minor), decimals);

  @override
  bool operator ==(Object other) =>
      other is Money && other.minor == minor && other.currency == currency;

  @override
  int get hashCode => Object.hash(minor, currency);

  @override
  String toString() => '${toDecimalString()} $currency';
}

/// An exact quantity of an asset: [units] at [scale] decimal places
/// (BTC: scale 8 → units are satoshis; whole shares: scale 0).
class Quantity implements Comparable<Quantity> {
  const Quantity(this.units, this.scale);

  final int units;
  final int scale;

  factory Quantity.zero(int scale) => Quantity(0, scale);

  factory Quantity.parse(String input, int scale) =>
      Quantity(parseScaledDecimal(input, scale).toInt(), scale);

  bool get isZero => units == 0;
  bool get isPositive => units > 0;
  bool get isNegative => units < 0;

  void _check(Quantity o) {
    if (o.scale != scale) {
      throw StateError('Quantity scale mismatch: $scale vs ${o.scale}');
    }
  }

  Quantity operator +(Quantity o) {
    _check(o);
    return Quantity(units + o.units, scale);
  }

  Quantity operator -(Quantity o) {
    _check(o);
    return Quantity(units - o.units, scale);
  }

  bool operator >(Quantity o) {
    _check(o);
    return units > o.units;
  }

  @override
  int compareTo(Quantity o) {
    _check(o);
    return units.compareTo(o.units);
  }

  /// Value of this quantity at [unitPrice] (price of ONE whole unit),
  /// rounded half-even to the currency's minor unit. Uses BigInt: e.g.
  /// 21M BTC in satoshis × a price in centavos overflows 64-bit ints.
  Money valueAt(Money unitPrice) => Money(
    divRoundHalfEven(
      BigInt.from(units) * BigInt.from(unitPrice.minor),
      pow10(scale),
    ).toInt(),
    unitPrice.currency,
  );

  /// Average price per whole unit for a total [cost] of this quantity.
  /// Returns null for a zero quantity.
  Money? unitPriceFor(Money cost) {
    if (units == 0) return null;
    return Money(
      divRoundHalfEven(
        BigInt.from(cost.minor) * pow10(scale),
        BigInt.from(units),
      ).toInt(),
      cost.currency,
    );
  }

  double toDouble() => units / pow10(scale).toDouble();

  String toDecimalString({bool trimZeros = true}) {
    var s = _formatScaled(BigInt.from(units), scale);
    if (trimZeros && s.contains('.')) {
      s = s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
    }
    return s;
  }

  @override
  bool operator ==(Object other) =>
      other is Quantity && other.units == units && other.scale == scale;

  @override
  int get hashCode => Object.hash(units, scale);

  @override
  String toString() => toDecimalString();
}
