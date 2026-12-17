import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vexa_finance/core/providers/appearance_provider.dart';
import 'package:vexa_finance/features/accounts/presentation/widgets/account_card.dart';
import 'package:vexa_finance/features/accounts/presentation/widgets/wallet_stack.dart';
import 'package:vexa_finance/features/home/domain/home_overview.dart';
import 'package:vexa_finance/features/home/domain/models/home_config.dart';
import 'package:vexa_finance/shared/design_system/vx_glass.dart';
import 'package:vexa_finance/shared/design_system/vx_motion.dart';
import 'package:vexa_finance/shared/navigation/app_tabs.dart';

void main() {
  group('netWorthTotal', () {
    test('cash + investments − debts, exact to the cent', () {
      expect(netWorthTotal(cash: 1000.10, investments: 200.20, debts: 0.30),
          1200.0);
      expect(netWorthTotal(cash: 0.1, investments: 0.2), 0.3);
    });

    test('no investments and negative debts input are handled', () {
      expect(netWorthTotal(cash: 50, debts: -10), 50);
      expect(netWorthTotal(cash: 50, debts: 80), -30);
    });
  });

  group('computeMonthPace', () {
    test('uses the budget total when there is one', () {
      final p = computeMonthPace(
          income: 10000,
          expenses: 3000,
          budgetLimit: 6000,
          now: DateTime(2026, 12, 15));
      expect(p.basis, PaceBasis.budget);
      expect(p.limit, 6000);
      expect(p.fraction, 0.5);
      expect(p.remaining, 3000);
      expect(p.daysLeft, 16);
      expect(p.dayFraction, closeTo(15 / 31, 1e-9));
      expect(p.ahead, isTrue); // 50% spent at 48% of the month
    });

    test('falls back to income, then to nothing', () {
      final byIncome = computeMonthPace(
          income: 2000, expenses: 2500, budgetLimit: 0, now: DateTime(2026, 2, 28));
      expect(byIncome.basis, PaceBasis.income);
      expect(byIncome.remaining, -500);
      expect(byIncome.daysLeft, 0);

      final none = computeMonthPace(
          income: 0, expenses: 120, budgetLimit: 0, now: DateTime(2026, 3, 1));
      expect(none.basis, PaceBasis.none);
      expect(none.fraction, isNull);
      expect(none.remaining, isNull);
    });
  });

  group('upcomingWithin', () {
    final now = DateTime(2026, 12, 15, 18);
    UpcomingItem item(String t, DateTime d) => UpcomingItem(
        kind: UpcomingKind.subscription,
        title: t,
        date: d,
        amount: 10,
        isIncome: false);

    test('keeps today through +7 days, sorted, drops past and later', () {
      final out = upcomingWithin([
        item('later', DateTime(2026, 12, 23)),
        item('b-today', DateTime(2026, 12, 15, 9)),
        item('a-today', DateTime(2026, 12, 15, 20)),
        item('past', DateTime(2026, 12, 14, 23)),
        item('edge', DateTime(2026, 12, 22, 23, 59)),
      ], now: now);
      expect(out.map((e) => e.title), ['b-today', 'a-today', 'edge']);
    });

    test('relative labels', () {
      expect(relativeDayLabel(DateTime(2026, 12, 15), now), 'Hoy');
      expect(relativeDayLabel(DateTime(2026, 12, 16), now), 'Mañana');
      expect(relativeDayLabel(DateTime(2026, 12, 14), now), 'Ayer');
      expect(relativeDayLabel(DateTime(2026, 12, 18), now), 'Vie 18');
    });
  });

  group('visual quality', () {
    test('persisted index decodes safely', () {
      expect(visualQualityFromIndex(0), VisualQuality.high);
      expect(visualQualityFromIndex(1), VisualQuality.medium);
      expect(visualQualityFromIndex(2), VisualQuality.low);
      expect(visualQualityFromIndex(-1), VisualQuality.high);
      expect(visualQualityFromIndex(9), VisualQuality.high);
    });

    test('blur per level: Alto everywhere, Medio only chrome, Bajo none', () {
      for (final r in VxGlassRole.values) {
        expect(glassBlurs(VisualQuality.high, r), isTrue);
        expect(glassBlurs(VisualQuality.low, r), isFalse);
      }
      expect(glassBlurs(VisualQuality.medium, VxGlassRole.chrome), isTrue);
      expect(glassBlurs(VisualQuality.medium, VxGlassRole.card), isFalse);
      expect(glassBlurs(VisualQuality.medium, VxGlassRole.control), isFalse);
    });

    test('labels are Alto / Medio / Bajo', () {
      expect(VisualQuality.values.map((v) => v.label),
          ['Alto', 'Medio', 'Bajo']);
    });
  });

  group('motion helpers', () {
    test('splitCents separates the cents for dimmed rendering', () {
      expect(splitCents(r'$1,234.56', 2), (r'$1,234', '.56'));
      expect(splitCents(r'-$0.05', 2), (r'-$0', '.05'));
      expect(splitCents(r'$1,234', 0), (r'$1,234', ''));
      expect(splitCents('₿0.00215', 8), ('₿0', '.00215'));
    });

    test('wallet fan grows with the pull and saturates', () {
      expect(walletFanFraction(0), 0);
      expect(walletFanFraction(-20), 0);
      final a = walletFanFraction(60);
      final b = walletFanFraction(200);
      expect(a, greaterThan(0));
      expect(b, greaterThan(a));
      expect(walletFanFraction(5000), lessThanOrEqualTo(1));
    });

    test('rolodex keeps a constant height and opens one card at a time', () {
      const n = 5, step = 62.0, full = 240.0, cardH = 228.0;
      final h = walletRolodexHeight(
          count: n, cardH: cardH, step: step, full: full);
      for (final p in [0.0, 0.3, 1.0, 1.5, 2.7, 3.0]) {
        final tops =
            walletRolodexTops(count: n, focus: p, step: step, full: full);
        expect(tops.first, 0);
        expect(tops.last + cardH, closeTo(h, 1e-9), reason: 'focus $p');
        for (var i = 1; i < n; i++) {
          expect(tops[i] - tops[i - 1], greaterThanOrEqualTo(step));
        }
      }
      // At an integer focus that card has room to show whole.
      final t = walletRolodexTops(count: n, focus: 2, step: step, full: full);
      expect(t[3] - t[2], full);
      expect(t[2] - t[1], step);
    });

    test('rolodex focus follows the page scroll, one card per peek', () {
      expect(walletRolodexFocus(scrolled: 0, step: 62, count: 5), 0);
      expect(walletRolodexFocus(scrolled: -40, step: 62, count: 5), 0);
      expect(walletRolodexFocus(scrolled: 93, step: 62, count: 5), 1.5);
      expect(walletRolodexFocus(scrolled: 9999, step: 62, count: 5), 3);
      expect(walletRolodexFocus(scrolled: 500, step: 62, count: 1), 0);
    });

    test('every card, the last included, moves until it reaches the window',
        () {
      // 4 cards, at rest: cards 1..3 are still to come.
      expect(walletUpcoming(i: 0, count: 4, focus: 0), 0);
      expect(walletUpcoming(i: 1, count: 4, focus: 0), 1);
      expect(walletUpcoming(i: 3, count: 4, focus: 0), 1);
      // Half way to the end the last card is half straightened.
      expect(walletUpcoming(i: 3, count: 4, focus: 1.5), 0.5);
      // At the end of the scroll the last card is settled too.
      expect(walletUpcoming(i: 3, count: 4, focus: 2), 0);
      expect(walletUpcoming(i: 0, count: 1, focus: 0), 0);
    });

    test('swiped card follows the finger, then resists past the threshold',
        () {
      expect(walletSwipeOffset(0), 0);
      expect(walletSwipeOffset(-60), -60);
      expect(walletSwipeOffset(kWalletSwipeArm), kWalletSwipeArm);
      expect(walletSwipeOffset(kWalletSwipeArm + 100),
          closeTo(kWalletSwipeArm + 30, 1e-9));
      expect(walletSwipeOffset(-1000), -(kWalletSwipeArm + 50));
    });

    test('drag reorder: drop slot and ranks match remove/insert', () {
      expect(walletDropIndex(top: -30, step: 62, count: 4), 0);
      expect(walletDropIndex(top: 130, step: 62, count: 4), 2);
      expect(walletDropIndex(top: 900, step: 62, count: 4), 3);
      // Card 0 held over slot 2: cards 1 and 2 move up one slot.
      final ranks = [
        for (var j = 0; j < 4; j++) walletRankWhileDragging(j, from: 0, to: 2)
      ];
      expect(ranks, [2, 0, 1, 3]);
      // Card 3 held over slot 1: cards 1 and 2 move down.
      expect([
        for (var j = 0; j < 4; j++) walletRankWhileDragging(j, from: 3, to: 1)
      ], [0, 2, 3, 1]);
    });
  });

  group('account card skin', () {
    test('dark stop is darker than the light stop', () {
      for (final c in const [
        Color(0xFF1565C0),
        Color(0xFF00D68F),
        Color(0xFFFF6B35),
        Color(0xFF5A5A63),
      ]) {
        final (l, d) = accountSkin(c);
        expect(HSLColor.fromColor(d).lightness,
            lessThan(HSLColor.fromColor(l).lightness));
      }
    });

    test('hero tag is stable per account', () {
      expect(accountHeroTag('a1'), accountHeroTag('a1'));
      expect(accountHeroTag('a1'), isNot(accountHeroTag('a2')));
    });
  });

  group('navigation', () {
    test('tab order: Inicio · Cuentas · Invertir · Plan · Coach', () {
      expect([
        AppTab.home,
        AppTab.wallet,
        AppTab.investments,
        AppTab.plan,
        AppTab.coach
      ], [0, 1, 2, 3, 4]);
      expect(PlanSection.values,
          [PlanSection.budget, PlanSection.goals, PlanSection.commitments]);
    });

    test('tab centres increase left to right inside the capsule', () {
      final xs = [for (var i = 0; i < AppTab.count; i++) navTabCenterX(412, i)];
      for (var i = 1; i < xs.length; i++) {
        expect(xs[i], greaterThan(xs[i - 1]));
      }
      expect(xs.first, greaterThan(16));
      expect(xs.last, lessThan(412 - 16 - 68));
    });
  });

  group('home config migration', () {
    test('missing sections are inserted after their default predecessor',
        () {
      final saved = {
        'sections': [
          {'section': 'balanceCard', 'visible': true},
          {'section': 'summaryCards', 'visible': true},
          {'section': 'transactions', 'visible': false},
        ],
      };
      final cfg = HomeConfig.fromJson(saved);
      final names = cfg.sections.map((e) => e.section).toList();
      // Default order: month card → "Para ti" → próximos 7 días.
      expect(names.indexOf(HomeSection.insights),
          names.indexOf(HomeSection.summaryCards) + 1);
      expect(names.indexOf(HomeSection.upcoming),
          names.indexOf(HomeSection.insights) + 1);
      // The user's own choices survive.
      expect(
          cfg.sections
              .firstWhere((e) => e.section == HomeSection.transactions)
              .visible,
          isFalse);
      // Every section appears exactly once.
      expect(names.toSet().length, names.length);
      expect(names.toSet(),
          HomeConfig.defaultConfig.sections.map((e) => e.section).toSet());
    });
  });
}
