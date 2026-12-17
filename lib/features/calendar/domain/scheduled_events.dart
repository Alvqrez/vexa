import '../../home/domain/models/recurring_transaction.dart';
import '../../home/domain/models/transaction.dart';
import '../../loans/domain/models/loan.dart';
import '../../subscriptions/domain/models/subscription.dart';

enum ScheduledKind { subscription, recurring, loanDue }

/// Something expected on a day of the calendar that has not happened yet:
/// a subscription charge, a recurring movement or a loan due date. These are
/// projections from the user's own rules, never recorded movements.
class ScheduledEvent {
  const ScheduledEvent({
    required this.day,
    required this.kind,
    required this.title,
    required this.amount,
    required this.isIncome,
    required this.source,
    this.count = 1,
  });

  /// Date only (local midnight).
  final DateTime day;
  final ScheduledKind kind;
  final String title;

  /// Expected amount of this one occurrence (a loan: what is still pending).
  final double amount;
  final bool isIncome;

  /// The [Subscription], [RecurringTransaction] or [Loan] it comes from.
  final Object source;

  /// Postings of [amount] on that day (a recurring rule "× 2").
  final int count;
}

const int _maxSteps = 400;

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

bool _inMonth(DateTime d, int year, int month) =>
    d.year == year && d.month == month;

/// Upcoming charges of an active subscription that fall in [year]/[month],
/// stepping from its next billing date with the app's own billing rule.
List<DateTime> subscriptionDatesInMonth(Subscription s, int year, int month) {
  if (!s.isActive) return const [];
  final monthEnd = DateTime(year, month + 1, 1);
  final out = <DateTime>[];
  var current = s;
  for (var i = 0; i < _maxSteps; i++) {
    final d = current.nextBillingDate;
    if (!d.isBefore(monthEnd)) break;
    if (_inMonth(d, year, month)) out.add(_dateOnly(d));
    current = current.copyWith(nextBillingDate: current.nextAfterCurrent);
  }
  return out;
}

/// Upcoming postings of an active recurring rule in [year]/[month], stepping
/// from its next date exactly as the shell's processor does.
List<DateTime> recurringDatesInMonth(
  RecurringTransaction r,
  int year,
  int month,
) {
  if (!r.isActive) return const [];
  final monthEnd = DateTime(year, month + 1, 1);
  final out = <DateTime>[];
  var d = r.nextDate;
  for (var i = 0; i < _maxSteps; i++) {
    if (!d.isBefore(monthEnd)) break;
    if (_inMonth(d, year, month)) out.add(_dateOnly(d));
    d = r.frequency.nextDateFrom(d, r.weekDays);
  }
  return out;
}

/// Every scheduled event of [year]/[month], keyed by day of month, each
/// day's list ordered subscriptions → recurring → loans, then by title.
Map<int, List<ScheduledEvent>> scheduledEventsInMonth({
  required int year,
  required int month,
  Iterable<Subscription> subscriptions = const [],
  Iterable<RecurringTransaction> recurring = const [],
  Iterable<Loan> loans = const [],
}) {
  final map = <int, List<ScheduledEvent>>{};
  void add(ScheduledEvent e) => map.putIfAbsent(e.day.day, () => []).add(e);

  for (final s in subscriptions) {
    for (final d in subscriptionDatesInMonth(s, year, month)) {
      add(
        ScheduledEvent(
          day: d,
          kind: ScheduledKind.subscription,
          title: s.name,
          amount: s.amount,
          isIncome: false,
          source: s,
        ),
      );
    }
  }
  for (final r in recurring) {
    final times = r.timesPerOccurrence < 1 ? 1 : r.timesPerOccurrence;
    for (final d in recurringDatesInMonth(r, year, month)) {
      add(
        ScheduledEvent(
          day: d,
          kind: ScheduledKind.recurring,
          title: r.merchant,
          amount: r.amount,
          isIncome: r.type == TransactionType.income.name,
          source: r,
          count: times,
        ),
      );
    }
  }
  for (final l in loans) {
    final due = l.dueDate;
    if (l.isSettled || due == null || !_inMonth(due, year, month)) continue;
    add(
      ScheduledEvent(
        day: _dateOnly(due),
        kind: ScheduledKind.loanDue,
        title: l.name,
        amount: l.remainingAmount,
        isIncome: l.type == LoanType.lentByMe,
        source: l,
      ),
    );
  }
  for (final list in map.values) {
    list.sort((a, b) {
      final k = a.kind.index.compareTo(b.kind.index);
      return k != 0 ? k : a.title.compareTo(b.title);
    });
  }
  return map;
}
