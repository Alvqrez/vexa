import 'dart:math' as math;
import 'money.dart';
import 'portfolio_engine.dart';

/// External cash flow into (+) or out of (−) a portfolio at [at].
class CashFlow {
  const CashFlow(this.at, this.amount);
  final DateTime at;
  final Money amount;
}

/// Modified Dietz return for a period — the standard approximation of
/// time-weighted return when only start/end values and dated flows are known.
///
///   R = (EMV − BMV − ΣCFᵢ) / (BMV + Σ wᵢ·CFᵢ),  wᵢ = (T − tᵢ) / T
///
/// Flows outside (start, end] are ignored. Returns null when the weighted
/// capital base is ≤ 0 (the ratio would be meaningless) or the period is
/// empty.
double? modifiedDietz({
  required Money beginValue,
  required Money endValue,
  required List<CashFlow> flows,
  required DateTime start,
  required DateTime end,
}) {
  final s = start.toUtc();
  final e = end.toUtc();
  final total = e.difference(s).inSeconds;
  if (total <= 0) return null;

  var netFlow = 0;
  var weighted = 0.0;
  for (final f in flows) {
    final t = f.at.toUtc();
    if (!t.isAfter(s) || t.isAfter(e)) continue;
    if (f.amount.currency != beginValue.currency) {
      throw CurrencyMismatchError(beginValue.currency, f.amount.currency);
    }
    netFlow += f.amount.minor;
    final w = e.difference(t).inSeconds / total;
    weighted += w * f.amount.minor;
  }
  final gain = endValue.minor - beginValue.minor - netFlow;
  final base = beginValue.minor + weighted;
  if (base <= 0) return null;
  return gain / base;
}

/// Annualises a period return. Returns null for periods shorter than
/// [minDays] — annualising a few days of yield produces misleading figures.
double? annualize(double periodReturn, Duration period, {int minDays = 30}) {
  final days = period.inSeconds / 86400;
  if (days < minDays || periodReturn <= -1) return null;
  return math.pow(1 + periodReturn, 365 / days) - 1;
}

/// Simple annualised yield of one balance-snapshot period:
///   (yield / startBalance-adjusted base) scaled to a year, via Modified Dietz
///   with the period's net flows assumed at its midpoint (individual flow
///   dates inside a period are not known at this level).
///
/// Returns null when the period is shorter than one day or the capital base
/// is not positive.
double? periodYieldRate(YieldPeriod p) {
  final days = p.length.inSeconds / 86400;
  if (days < 1) return null;
  final base = p.startBalance.minor + 0.5 * p.netFlows.minor;
  if (base <= 0) return null;
  return p.yieldAmount.minor / base;
}

/// Average yield per day over a period (display: "rendimiento diario prom.").
Money? averageDailyYield(YieldPeriod p) {
  final days = p.length.inSeconds / 86400;
  if (days < 1) return null;
  return Money((p.yieldAmount.minor / days).round(), p.yieldAmount.currency);
}
