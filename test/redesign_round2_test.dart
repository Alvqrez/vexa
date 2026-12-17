import 'package:flutter_test/flutter_test.dart';
import 'package:vexa_finance/features/home/domain/home_insights.dart';
import 'package:vexa_finance/features/home/domain/home_overview.dart';
import 'package:vexa_finance/features/home/domain/models/home_config.dart';
import 'package:vexa_finance/features/home/domain/notices.dart';
import 'package:vexa_finance/features/home/domain/quick_add_logic.dart';
import 'package:vexa_finance/features/profile/domain/profile_stats.dart';

void main() {
  final now = DateTime(2026, 12, 15, 10);

  group('buildHomeInsights', () {
    List<HomeInsight> run({
      double income = 0,
      double expenses = 0,
      double saved = 0,
      double daily = 0,
      bool onTrack = false,
      double predicted = 0,
      String? top,
      double topAmount = 0,
      List<InsightMovement> moves = const [],
    }) => buildHomeInsights(
      income: income,
      expenses: expenses,
      savedToAccount: saved,
      dailyAvgExpense: daily,
      onTrack: onTrack,
      predictedBalance: predicted,
      topCategoryName: top,
      topCategoryAmount: topAmount,
      movements: moves,
      now: now,
    );

    test('empty data produces nothing', () {
      expect(run(), isEmpty);
    });

    test('savings rate ≥ 20 % is "good", below is "started"', () {
      expect(run(income: 1000, saved: 250).first.kind,
          HomeInsightKind.savingsGood);
      expect(run(income: 1000, saved: 250).first.percent, 25);
      final started = run(income: 1000, saved: 150.256).first;
      expect(started.kind, HomeInsightKind.savingsStarted);
      expect(started.amount, 150.26); // rounded to the cent
    });

    test('overspending only without savings', () {
      expect(run(income: 100, expenses: 150).first.kind,
          HomeInsightKind.overspending);
      expect(
          run(income: 100, expenses: 150, saved: 10)
              .map((i) => i.kind)
              .contains(HomeInsightKind.overspending),
          isFalse);
    });

    test('week comparison: last 7 days of this month vs the 7 before', () {
      InsightMovement m(int daysAgo, double amount) => InsightMovement(
          date: now.subtract(Duration(days: daysAgo)),
          amount: amount,
          isIncome: false);
      final down = run(moves: [m(1, 50), m(8, 100)]);
      expect(down.single.kind, HomeInsightKind.weekDown);
      expect(down.single.percent, 50);
      final up = run(moves: [m(1, 120), m(8, 100)]);
      expect(up.single.kind, HomeInsightKind.weekUp);
      // Within −5 % … +10 %: nothing to say.
      expect(run(moves: [m(1, 105), m(8, 100)]), isEmpty);
    });

    test('top category needs a positive amount; result is capped', () {
      expect(run(top: 'Despensa'), isEmpty);
      final all = run(
        income: 1000,
        saved: 300,
        top: 'Despensa',
        topAmount: 400,
        daily: 30,
        onTrack: true,
        predicted: 500,
      );
      expect(all.length, 5);
      expect(all.first.kind, HomeInsightKind.savingsGood);
    });
  });

  group('orderByUse', () {
    test('most used first; ties and unused keep the original order', () {
      final out = orderByUse(['a', 'b', 'c', 'd'], ['c', 'b', 'c', 'd', 'b']);
      expect(out, ['b', 'c', 'd', 'a']);
      expect(orderByUse(['a', 'b'], const []), ['a', 'b']);
    });
  });

  group('buildNotices', () {
    test('no data, no notices', () {
      expect(
        buildNotices(
          now: now,
          hasMovementsThisMonth: false,
          onTrack: true,
          predictedSavings: 100,
          budgets: const [],
          upcoming: const [],
        ),
        isEmpty,
      );
    });

    test('budgets: 80 % warns, exactly the limit is reached, above is over',
        () {
      final n = buildNotices(
        now: now,
        hasMovementsThisMonth: false,
        onTrack: false,
        predictedSavings: 0,
        budgets: const [
          BudgetSnapshot(id: 'w', name: 'Comida', spent: 80, limit: 100),
          BudgetSnapshot(id: 'r', name: 'Súper', spent: 100, limit: 100),
          BudgetSnapshot(id: 'o', name: 'Ocio', spent: 100.01, limit: 100),
          BudgetSnapshot(id: 'ok', name: 'Casa', spent: 79.99, limit: 100),
          BudgetSnapshot(id: 'z', name: 'Sin límite', spent: 50, limit: 0),
        ],
        upcoming: const [],
      );
      expect(n.map((e) => e.kind).toList(), [
        NoticeKind.budgetOver,
        NoticeKind.budgetReached,
        NoticeKind.budgetWarning,
      ]);
      expect(n.first.id, 'budget-o-budgetOver-202612');
      expect(n.every((e) => e.group == NoticeGroup.today), isTrue);
    });

    test('prediction and payments: today vs this week, ids per day', () {
      final n = buildNotices(
        now: now,
        hasMovementsThisMonth: true,
        onTrack: true,
        predictedSavings: 1234.567,
        budgets: const [],
        upcoming: [
          UpcomingItem(
            kind: UpcomingKind.subscription,
            title: 'Netflix',
            date: DateTime(2026, 12, 18),
            amount: 219,
            isIncome: false,
          ),
          UpcomingItem(
            kind: UpcomingKind.recurring,
            title: 'Nómina',
            date: DateTime(2026, 12, 15),
            amount: 15000,
            isIncome: true,
          ),
        ],
      );
      expect(n[0].kind, NoticeKind.onTrack);
      expect(n[0].amount, 1234.57);
      expect(n[0].id, 'pred-on-20261215');
      expect(n[1].kind, NoticeKind.upcomingIncome);
      expect(n[1].group, NoticeGroup.today);
      expect(n[2].title, 'Netflix');
      expect(n[2].group, NoticeGroup.week);
      expect(n[2].id, 'up-subscription-Netflix-20261218');
    });
  });

  group('monthSavingsRatePercent', () {
    test('null without income; floored at 0, capped at 100', () {
      expect(monthSavingsRatePercent(income: 0, expenses: 10), isNull);
      expect(monthSavingsRatePercent(income: 1000, expenses: 820), 18);
      expect(monthSavingsRatePercent(income: 100, expenses: 150), 0);
      expect(monthSavingsRatePercent(income: 100, expenses: -20), 100);
    });
  });

  group('home config v2', () {
    test('a v1 config hides "Mis cuentas" and drops the tip; v2 keeps both '
        'choices', () {
      final v1 = HomeConfig.fromJson({
        'sections': [
          {'section': 'balanceCard', 'visible': true},
          {'section': 'accounts', 'visible': true},
          {'section': 'tip', 'visible': true},
          {'section': 'insights', 'visible': true},
        ],
      });
      final names = v1.sections.map((e) => e.section).toList();
      expect(names.contains(HomeSection.tip), isFalse);
      expect(
          v1.sections.firstWhere((e) => e.section == HomeSection.accounts)
              .visible,
          isFalse);
      expect(v1.toJson()['v'], HomeConfig.version);

      // The user turned the accounts back on: a v2 config keeps that.
      final json = v1
          .copyWithEntry(const HomeSectionEntry(
              section: HomeSection.accounts, visible: true))
          .toJson();
      final v2 = HomeConfig.fromJson(json);
      expect(
          v2.sections.firstWhere((e) => e.section == HomeSection.accounts)
              .visible,
          isTrue);
    });

    test('defaults: "Para ti" after the month card, accounts hidden', () {
      final d = HomeConfig.defaultConfig.sections;
      final names = d.map((e) => e.section).toList();
      expect(names.indexOf(HomeSection.insights),
          names.indexOf(HomeSection.summaryCards) + 1);
      expect(d.firstWhere((e) => e.section == HomeSection.accounts).visible,
          isFalse);
      expect(names.contains(HomeSection.tip), isFalse);
      expect(HomeSection.insights.label, 'Para ti');
    });
  });
}
