import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:vexa_finance/core/utils/due_label.dart';
import 'package:vexa_finance/features/calendar/domain/scheduled_events.dart';
import 'package:vexa_finance/features/home/domain/models/recurring_transaction.dart';
import 'package:vexa_finance/features/home/domain/recurring_summary.dart';
import 'package:vexa_finance/features/loans/domain/loan_list.dart';
import 'package:vexa_finance/features/loans/domain/models/loan.dart';
import 'package:vexa_finance/features/subscriptions/domain/models/subscription.dart';
import 'package:vexa_finance/features/subscriptions/domain/subscription_summary.dart';

Subscription sub(
  String id,
  double amount,
  DateTime next, {
  SubscriptionFrequency f = SubscriptionFrequency.monthly,
  bool active = true,
}) => Subscription(
  id: id,
  name: id,
  amount: amount,
  nextBillingDate: next,
  category: 'wc4',
  icon: Icons.star,
  color: Colors.red,
  frequency: f,
  isActive: active,
);

Loan loan(
  String id, {
  double amount = 100,
  double paid = 0,
  DateTime? due,
  LoanType type = LoanType.lentByMe,
}) => Loan(
  id: id,
  name: id,
  amount: amount,
  paidAmount: paid,
  type: type,
  date: DateTime(2026, 11, 1),
  icon: Icons.handshake,
  color: Colors.blue,
  dueDate: due,
);

RecurringTransaction rec(
  String id,
  double amount,
  RecurrenceFrequency f,
  DateTime next, {
  bool income = false,
  int times = 1,
  List<int>? weekDays,
  bool active = true,
}) => RecurringTransaction(
  id: id,
  merchant: id,
  amount: amount,
  type: income ? 'income' : 'expense',
  category: 'wc1',
  accountId: null,
  frequency: f,
  nextDate: next,
  isActive: active,
  timesPerOccurrence: times,
  weekDays: weekDays,
);

void main() {
  setUpAll(() => initializeDateFormatting('es', null));
  final now = DateTime(2026, 12, 15, 10);

  group('dueLabel', () {
    test('relative words near today, dates further away', () {
      expect(dueLabel(DateTime(2026, 12, 15, 23), now), 'Hoy');
      expect(dueLabel(DateTime(2026, 12, 16), now), 'Mañana');
      expect(dueLabel(DateTime(2026, 12, 19), now), 'En 4 días');
      expect(dueLabel(DateTime(2026, 12, 24), now), '24 dic');
      expect(dueLabel(DateTime(2027, 1, 12), now), '12 ene 2027');
      expect(dueLabel(DateTime(2026, 12, 14), now), 'Ayer');
      expect(dueLabel(DateTime(2026, 12, 11), now), 'Hace 4 días');
    });

    test('calendarDaysBetween ignores the time of day', () {
      expect(
        calendarDaysBetween(DateTime(2026, 12, 15, 23), DateTime(2026, 12, 16)),
        1,
      );
    });
  });

  group('subscriptions summary', () {
    test('annual cost is exact and ignores paused subscriptions', () {
      final total = annualSubscriptionsCost([
        sub('a', 99.99, now),
        sub('b', 120, now, f: SubscriptionFrequency.annual),
        sub('c', 50, now, active: false),
      ]);
      expect(total, 1319.88); // 99.99 × 12 + 120
    });

    test('groups by next charge: soon, later, paused', () {
      final g = groupSubscriptions([
        sub('later', 1, DateTime(2027, 1, 10)),
        sub('soon2', 1, DateTime(2026, 12, 20)),
        sub('soon1', 1, DateTime(2026, 12, 16)),
        sub('Zed', 1, now, active: false),
        sub('alpha', 1, now, active: false),
      ], now);
      expect(g.soon.map((s) => s.id), ['soon1', 'soon2']);
      expect(g.later.map((s) => s.id), ['later']);
      expect(g.paused.map((s) => s.id), ['alpha', 'Zed']);
    });
  });

  group('loan list', () {
    test('sorts overdue first, then by due date, undated last', () {
      final sorted = sortLoansForList([
        loan('none'),
        loan('late', due: DateTime(2026, 12, 30)),
        loan('overdue', due: DateTime(2026, 12, 1)),
        loan('soon', due: DateTime(2026, 12, 18)),
      ]);
      expect(sorted.map((l) => l.id), ['overdue', 'soon', 'late', 'none']);
    });

    test('nextDueLoan skips settled and undated loans', () {
      expect(nextDueLoan([loan('none')]), isNull);
      final next = nextDueLoan([
        loan('paid', paid: 100, due: DateTime(2026, 12, 2)),
        loan('b', due: DateTime(2027, 1, 2)),
        loan('a', due: DateTime(2026, 12, 20)),
      ]);
      expect(next?.id, 'a');
    });

    test('due text', () {
      expect(loanDueText(loan('x'), now), isNull);
      expect(
        loanDueText(loan('x', due: DateTime(2026, 12, 14)), now),
        'Vencido hace 1 día',
      );
      expect(
        loanDueText(loan('x', due: DateTime(2026, 12, 10)), now),
        'Vencido hace 5 días',
      );
      expect(loanDueText(loan('x', due: DateTime(2026, 12, 15)), now),
          'Vence hoy');
      expect(loanDueText(loan('x', due: DateTime(2026, 12, 16)), now),
          'Vence mañana');
      expect(loanDueText(loan('x', due: DateTime(2026, 12, 18)), now),
          'Vence en 3 días');
      expect(loanDueText(loan('x', due: DateTime(2027, 2, 1)), now),
          'Vence 1 feb 2027');
      expect(
        loanDueText(loan('x', paid: 100, due: DateTime(2026, 12, 1)), now),
        isNull,
      );
    });
  });

  group('recurring summary', () {
    test('postings per month follow frequency, weekdays and times', () {
      expect(
        recurringPostingsPerMonth(
          rec('m', 1, RecurrenceFrequency.monthly, now),
        ),
        1.0,
      );
      expect(
        recurringPostingsPerMonth(
          rec('y', 1, RecurrenceFrequency.yearly, now),
        ),
        closeTo(1 / 12, 1e-12),
      );
      // Mon–Fri, two trips a day.
      expect(
        recurringPostingsPerMonth(
          rec(
            'bus',
            1,
            RecurrenceFrequency.daily,
            now,
            times: 2,
            weekDays: [1, 2, 3, 4, 5],
          ),
        ),
        closeTo(5 * 365.25 / 7 / 12 * 2, 1e-9),
      );
    });

    test('monthly totals are exact and skip paused rules', () {
      final t = recurringMonthlyTotals([
        rec('rent', 8000.10, RecurrenceFrequency.monthly, now),
        rec('pay', 20000.20, RecurrenceFrequency.monthly, now, income: true),
        rec('gym', 500, RecurrenceFrequency.monthly, now, active: false),
      ]);
      expect(t.income, 20000.20);
      expect(t.expense, 8000.10);
      expect(t.net, 12000.10);
    });
  });

  group('scheduled events', () {
    test('projects monthly subscriptions into a future month only', () {
      final s = sub('Netflix', 199, DateTime(2026, 12, 20));
      expect(subscriptionDatesInMonth(s, 2026, 11), isEmpty);
      expect(subscriptionDatesInMonth(s, 2026, 12), [DateTime(2026, 12, 20)]);
      expect(subscriptionDatesInMonth(s, 2027, 2), [DateTime(2027, 2, 20)]);
      expect(
        subscriptionDatesInMonth(
          sub('w', 1, DateTime(2026, 12, 1), f: SubscriptionFrequency.weekly),
          2026,
          12,
        ).length,
        5, // 1, 8, 15, 22, 29
      );
      expect(
        subscriptionDatesInMonth(
          sub('p', 1, DateTime(2026, 12, 20), active: false),
          2026,
          12,
        ),
        isEmpty,
      );
    });

    test('recurring rules with weekdays fire on each selected day', () {
      // Next posting Tue 15 Dec 2026; Tuesdays and Thursdays.
      final r = rec(
        'gym',
        50,
        RecurrenceFrequency.weekly,
        DateTime(2026, 12, 15),
        weekDays: [2, 4],
      );
      expect(recurringDatesInMonth(r, 2026, 12).map((d) => d.day), [
        15,
        17,
        22,
        24,
        29,
        31,
      ]);
    });

    test('builds a per-day map with loans and a posting count', () {
      final map = scheduledEventsInMonth(
        year: 2026,
        month: 12,
        subscriptions: [sub('Spotify', 99, DateTime(2026, 12, 20))],
        recurring: [
          rec(
            'Metro',
            5,
            RecurrenceFrequency.monthly,
            DateTime(2026, 12, 20),
            times: 2,
          ),
        ],
        loans: [
          loan('Ana', amount: 300, paid: 100, due: DateTime(2026, 12, 20)),
          loan('Paid', paid: 100, due: DateTime(2026, 12, 20)),
        ],
      );
      final day = map[20]!;
      expect(day.map((e) => e.kind), [
        ScheduledKind.subscription,
        ScheduledKind.recurring,
        ScheduledKind.loanDue,
      ]);
      expect(day[1].count, 2);
      expect(day[2].amount, 200); // what is still pending
      expect(day[2].isIncome, isTrue); // lent by me: money coming back
      expect(map.keys, [20]);
    });
  });
}
