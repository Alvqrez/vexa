import '../../../core/money/cash_money.dart';
import 'models/transaction.dart';

/// Why a money movement cannot be made: the account would go below zero.
class FundsShortfall {
  const FundsShortfall({
    required this.available,
    required this.requested,
    required this.missing,
  });

  /// Balance before the movement.
  final double available;

  /// What would leave the account.
  final double requested;

  /// How much more the account would need (always > 0).
  final double missing;
}

/// Null when [outflow] fits in [available]; otherwise what is missing.
/// Exact in cents. An [outflow] of zero or less never falls short.
FundsShortfall? fundsShortfall({
  required double available,
  required double outflow,
}) {
  if (outflow <= 0) return null;
  final missing = subtractCash(outflow, available);
  if (missing <= 0) return null;
  return FundsShortfall(
    available: roundCash(available),
    requested: roundCash(outflow),
    missing: missing,
  );
}

double _effectOn(Transaction t, String accountId) {
  if (t.accountId != accountId) return 0;
  return t.isIncome ? t.amount : -t.amount;
}

/// Net money that editing [original] into [updated] takes out of
/// [accountId] (0 when the edit adds money or does not touch it).
/// Mirrors how `TransactionsNotifier.update` reconciles balances.
double editOutflow({
  required Transaction original,
  required Transaction updated,
  required String accountId,
}) {
  final delta = subtractCash(
    _effectOn(updated, accountId),
    _effectOn(original, accountId),
  );
  return delta < 0 ? -delta : 0;
}
