/// Money in the cash ledger (accounts, transactions, budgets, goals, loans,
/// subscriptions, transfers, recurring templates, savings tally).
///
/// REPRESENTATION
/// * Persisted source of truth: an `int` count of **cents** (fixed scale 2).
/// * The scale is fixed instead of following the display currency because the
///   ledger is single-currency per install and rows carry no currency code:
///   switching the display currency (Ajustes → Moneda) relabels amounts, it
///   does not convert them. A per-currency scale would reinterpret stored
///   integers on every switch. Every currency the app offers (EUR, USD, MXN,
///   GBP, JPY, BRL, ARS, COP) has ≤ 2 decimals, so scale 2 is lossless.
/// * Domain models still expose `double` for display and for the large body
///   of UI code, but every double they hold is *canonical*: exactly
///   `cents / 100`. Mutations and aggregations that are persisted or shown as
///   totals run on integers ([addCash], [sumCents], …) so float error cannot
///   accumulate into stored balances.
///
/// ROUNDING
/// * double → cents: shortest round-trip decimal string, then half-even at
///   2 decimals. So 0.1 → 10, 0.29 → 29 (not 28.999…), 2.675 → 268 because
///   the double 2.675 prints as "2.675" (half-even on the decimal string:
///   …7|5 → 8), 0.125 → 12 (half to even).
/// * Ratios (percentages, budget progress) are computed from cents and are
///   presentation values; they are never persisted.
library;

import 'decimal.dart';

const int kCashScale = 2;
const int _kCashFactor = 100;

/// Largest magnitude accepted (±90 trillion units): far above any personal
/// balance, and below 2^53 cents so `cents / 100` stays exactly representable
/// as the nearest double and round-trips.
const int kMaxCashCents = 9000000000000000;

/// Canonical cents for [value]. Throws [ArgumentError] for NaN/∞ or values
/// beyond [kMaxCashCents] instead of storing garbage.
int toCents(double value) {
  if (value.isNaN || value.isInfinite) {
    throw ArgumentError.value(value, 'value', 'Not a finite amount');
  }
  final cents = parseScaledDecimal(
    doubleToPlainString(value),
    kCashScale,
    roundExcess: true,
  );
  if (cents.abs() > BigInt.from(kMaxCashCents)) {
    throw ArgumentError.value(value, 'value', 'Amount out of range');
  }
  return cents.toInt();
}

/// [toCents] that maps non-finite input to 0 — only for reading legacy rows,
/// where a corrupt value must not crash the app (it is reported by the
/// migration instead).
int toCentsLenient(double value) {
  if (value.isNaN || value.isInfinite) return 0;
  try {
    return toCents(value);
  } on ArgumentError {
    return value.isNegative ? -kMaxCashCents : kMaxCashCents;
  }
}

double fromCents(int cents) => cents / _kCashFactor;

/// [value] rounded to the cent (canonical double).
double roundCash(double value) => fromCents(toCents(value));

/// Exact a + b.
double addCash(double a, double b) => fromCents(toCents(a) + toCents(b));

/// Exact a − b.
double subtractCash(double a, double b) => fromCents(toCents(a) - toCents(b));

/// Exact sum, in cents.
int sumCents(Iterable<double> values) {
  var total = 0;
  for (final v in values) {
    total += toCents(v);
  }
  return total;
}

/// Exact sum as a canonical double.
double sumCash(Iterable<double> values) => fromCents(sumCents(values));

/// Plain decimal string with exactly 2 decimals ("-1234.50"), for
/// serialisation and logs-free debugging. Never locale-formatted.
String centsToDecimalString(int cents) {
  final negative = cents < 0;
  final abs = cents.abs();
  final s =
      '${abs ~/ _kCashFactor}.${(abs % _kCashFactor).toString().padLeft(2, '0')}';
  return negative ? '-$s' : s;
}

/// Ratio a / b computed from cents; null when b is zero (never ∞/NaN).
double? cashRatio(double a, double b) {
  final d = toCents(b);
  if (d == 0) return null;
  return toCents(a) / d;
}
