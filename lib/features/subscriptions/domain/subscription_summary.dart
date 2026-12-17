import '../../../core/money/cash_money.dart';
import 'models/subscription.dart';

/// Yearly cost of the active subscriptions, exact to the cent: each one's
/// yearly figure is rounded to the cent first, then summed in cents.
double annualSubscriptionsCost(Iterable<Subscription> subs) => sumCash(
  subs
      .where((s) => s.isActive)
      .map((s) => roundCash(s.amount * s.frequency.monthlyFactor * 12)),
);

/// The three groups of the Suscripciones list.
typedef SubscriptionGroups = ({
  List<Subscription> soon,
  List<Subscription> later,
  List<Subscription> paused,
});

/// Splits subscriptions into due within [soonDays] (active), later (active)
/// and paused. Active groups are ordered by next billing date, paused by name.
SubscriptionGroups groupSubscriptions(
  Iterable<Subscription> subs,
  DateTime now, {
  int soonDays = 7,
}) {
  final active = subs.where((s) => s.isActive).toList()
    ..sort((a, b) => a.nextBillingDate.compareTo(b.nextBillingDate));
  bool isSoon(Subscription s) =>
      s.nextBillingDate.difference(now).inDays <= soonDays;
  return (
    soon: active.where(isSoon).toList(),
    later: active.where((s) => !isSoon(s)).toList(),
    paused: subs.where((s) => !s.isActive).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())),
  );
}
