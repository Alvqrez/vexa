import 'money.dart';
import 'models/investment_models.dart';

/// Effect of an investment entry on its linked *cash* account (Cartera).
///
/// Positive = money arrives in the cash account, negative = money leaves it.
/// These are transfers between the user's own pockets: they change account
/// balances but are deliberately NOT recorded as income/expense transactions,
/// so monthly income/expense stats and the Vexa Score never double-count
/// money that merely moved into or out of investments.
///
/// Returns null when the entry is not linked or has no cash effect.
Money? cashLinkEffect(InvestmentEntry e) {
  if (e.linkedCashAccountId == null) return null;
  final fee = e.fee ?? Money.zero(e.amount.currency);
  return switch (e.type) {
    InvestmentEntryType.deposit => -e.amount,
    InvestmentEntryType.withdrawal => e.amount,
    InvestmentEntryType.buy => -(e.amount + fee),
    InvestmentEntryType.sell => e.amount - fee,
    InvestmentEntryType.income => e.amount,
    InvestmentEntryType.fee => -e.amount,
    InvestmentEntryType.balanceSnapshot => null,
  };
}
