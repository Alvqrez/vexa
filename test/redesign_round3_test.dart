import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:vexa_finance/features/gamification/domain/models/streak.dart';
import 'package:vexa_finance/features/gamification/domain/streak_calendar.dart';
import 'package:vexa_finance/features/home/domain/day_groups.dart';
import 'package:vexa_finance/features/home/domain/models/home_config.dart';
import 'package:vexa_finance/features/home/domain/models/transaction.dart';

Transaction tx(
  String id,
  double amount,
  DateTime date, {
  bool income = false,
}) => Transaction(
  id: id,
  merchant: id,
  amount: amount,
  type: income ? TransactionType.income : TransactionType.expense,
  category: 'wc1',
  date: date,
);

void main() {
  setUpAll(() => initializeDateFormatting('es', null));
  final now = DateTime(2026, 12, 15, 10);

  group('groupByDay', () {
    test('groups by calendar day, newest first, with an exact net', () {
      final groups = groupByDay([
        tx('a', 0.1, DateTime(2026, 12, 15, 9)),
        tx('b', 0.2, DateTime(2026, 12, 15, 8)),
        tx('c', 100, DateTime(2026, 12, 14, 20), income: true),
        tx('d', 33.33, DateTime(2026, 12, 14, 7)),
      ]);
      expect(groups.map((g) => g.day), [
        DateTime(2026, 12, 15),
        DateTime(2026, 12, 14),
      ]);
      // 0.1 + 0.2 as doubles is 0.30000000000000004; cents make it exact.
      expect(groups[0].net, -0.3);
      expect(groups[0].items.map((t) => t.id), ['a', 'b']);
      expect(groups[1].net, 66.67);
    });

    test('totals and net are summed in cents', () {
      final list = [
        tx('a', 0.1, now),
        tx('b', 0.2, now),
        tx('c', 10.05, now, income: true),
      ];
      expect(totalOf(list, income: false), 0.3);
      expect(totalOf(list, income: true), 10.05);
      expect(netOf(list), 9.75);
      expect(netOf(const []), 0);
    });

    test('groupByDayOf keeps input order inside a day, either direction', () {
      final dates = [
        DateTime(2026, 12, 1, 9),
        DateTime(2026, 12, 3, 9),
        DateTime(2026, 12, 1, 8),
      ];
      final newest = groupByDayOf<DateTime>(dates, (d) => d);
      expect(newest.map((g) => g.$1.day), [3, 1]);
      expect(newest[1].$2, [DateTime(2026, 12, 1, 9), DateTime(2026, 12, 1, 8)]);
      final oldest = groupByDayOf<DateTime>(
        dates,
        (d) => d,
        newestFirst: false,
      );
      expect(oldest.map((g) => g.$1.day), [1, 3]);
    });

    test('labels: Hoy, Ayer, weekday with date, year only when another', () {
      expect(dayGroupLabel(DateTime(2026, 12, 15), now), 'Hoy');
      expect(dayGroupLabel(DateTime(2026, 12, 14), now), 'Ayer');
      expect(
        dayGroupLabel(DateTime(2026, 12, 8), now),
        'Martes 8 de diciembre',
      );
      expect(
        dayGroupLabel(DateTime(2025, 12, 8), now),
        'Lunes 8 de diciembre 2025',
      );
    });
  });

  group('streak calendar', () {
    test('active days only count the asked month', () {
      final days = activeDaysInMonth(
        [
          DateTime(2026, 12, 1),
          DateTime(2026, 12, 1, 18),
          DateTime(2026, 12, 9),
          DateTime(2026, 11, 30),
          DateTime(2025, 12, 9),
        ],
        2026,
        12,
      );
      expect(days, {1, 9});
    });

    test('month grid starts on Monday and pads to whole weeks', () {
      // 1 Dec 2026 is a Tuesday; December has 31 days.
      final grid = monthGrid(2026, 12);
      expect(grid.length % 7, 0);
      expect(grid.first, isNull);
      expect(grid[1], 1);
      expect(grid.whereType<int>().length, 31);
      // February 2027 starts on Monday and has 28 days: exactly 4 weeks.
      expect(monthGrid(2027, 2).length, 28);
      expect(monthGrid(2027, 2).first, 1);
    });

    Streak streak(int current, DateTime last) => Streak(
      currentStreak: current,
      longestStreak: 21,
      lastActiveDate: last,
      lastTransactionDate: last,
    );

    test('the streak holds through yesterday and drops after a missed day', () {
      expect(currentStreakAt(streak(12, DateTime(2026, 12, 15, 8)), now), 12);
      expect(currentStreakAt(streak(12, DateTime(2026, 12, 14, 23)), now), 12);
      expect(currentStreakAt(streak(12, DateTime(2026, 12, 13, 23)), now), 0);
    });

    test('milestones', () {
      expect(nextStreakMilestone(0), 7);
      expect(nextStreakMilestone(7), 30);
      expect(nextStreakMilestone(99), 100);
      expect(nextStreakMilestone(365), 730);
    });
  });

  group('home config v3', () {
    test('budgets leave Inicio: dropped from stored and default configs', () {
      final stored = HomeConfig.fromJson({
        'v': 2,
        'sections': [
          {'section': 'balanceCard', 'visible': true},
          {'section': 'budgets', 'visible': true},
          {'section': 'transactions', 'visible': true},
        ],
      });
      final names = stored.sections.map((e) => e.section).toList();
      expect(names.contains(HomeSection.budgets), isFalse);
      expect(names.first, HomeSection.balanceCard);
      expect(stored.toJson()['v'], 3);
      expect(
        HomeConfig.defaultConfig.sections.any(
          (e) => e.section == HomeSection.budgets,
        ),
        isFalse,
      );
    });
  });
}
