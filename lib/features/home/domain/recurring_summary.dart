import '../../../core/money/cash_money.dart';
import 'models/recurring_transaction.dart';
import 'models/transaction.dart';

const double _daysPerMonth = 365.25 / 12;
const double _weeksPerMonth = 365.25 / 7 / 12;

/// Average number of postings per month of a rule (an estimate: months
/// differ in length), counting [RecurringTransaction.timesPerOccurrence].
/// Rules with weekdays fire once on each selected weekday, as the shell's
/// processor does.
double recurringPostingsPerMonth(RecurringTransaction r) {
  final days = r.weekDays;
  final perMonth = (days != null && days.isNotEmpty)
      ? days.toSet().length * _weeksPerMonth
      : switch (r.frequency) {
          RecurrenceFrequency.daily => _daysPerMonth,
          RecurrenceFrequency.weekly => _weeksPerMonth,
          RecurrenceFrequency.monthly => 1.0,
          RecurrenceFrequency.yearly => 1.0 / 12,
        };
  final times = r.timesPerOccurrence < 1 ? 1 : r.timesPerOccurrence;
  return perMonth * times;
}

/// Estimated monthly amount of one rule, rounded to the cent.
double recurringMonthlyAmount(RecurringTransaction r) =>
    roundCash(r.amount * recurringPostingsPerMonth(r));

/// Estimated monthly income, expense and net of the active rules (each
/// rule rounded to the cent, then summed exactly in cents).
({double income, double expense, double net}) recurringMonthlyTotals(
  Iterable<RecurringTransaction> rules,
) {
  final active = rules.where((r) => r.isActive).toList();
  final income = sumCash(
    active
        .where((r) => r.type == TransactionType.income.name)
        .map(recurringMonthlyAmount),
  );
  final expense = sumCash(
    active
        .where((r) => r.type != TransactionType.income.name)
        .map(recurringMonthlyAmount),
  );
  return (income: income, expense: expense, net: subtractCash(income, expense));
}

/// Groups for the Recurrentes list: active rules due within [soonDays],
/// active rules later (both by next date) and paused rules.
({
  List<RecurringTransaction> soon,
  List<RecurringTransaction> later,
  List<RecurringTransaction> paused,
})
groupRecurring(
  Iterable<RecurringTransaction> rules,
  DateTime now, {
  int soonDays = 7,
}) {
  final active = rules.where((r) => r.isActive).toList()
    ..sort((a, b) => a.nextDate.compareTo(b.nextDate));
  bool isSoon(RecurringTransaction r) =>
      r.nextDate.difference(now).inDays <= soonDays;
  return (
    soon: active.where(isSoon).toList(),
    later: active.where((r) => !isSoon(r)).toList(),
    paused: rules.where((r) => !r.isActive).toList(),
  );
}
