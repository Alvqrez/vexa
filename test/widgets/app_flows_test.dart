import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vexa_finance/core/providers/settings_provider.dart';
import 'package:vexa_finance/core/theme/app_colors.dart';
import 'package:vexa_finance/features/home/domain/models/transaction.dart';
import 'package:vexa_finance/features/home/presentation/providers/home_provider.dart';
import 'package:vexa_finance/features/investments/presentation/providers/investments_providers.dart';
import 'package:vexa_finance/shared/navigation/app_tabs.dart';
import 'package:vexa_finance/shared/widgets/app_bottom_nav.dart';

import '../helpers/app_harness.dart';

Finder navItem(String label) =>
    find.descendant(of: find.byType(AppBottomNav), matching: find.text(label));

void main() {
  tearDownAll(AppHarness.closeAll);

  testWidgets('five tabs navigate and Plan switches between budget and goals',
      (tester) async {
    final h = await AppHarness.start(tester);
    for (final label in ['Inicio', 'Cuentas', 'Invertir', 'Plan', 'Coach']) {
      expect(navItem(label), findsOneWidget, reason: label);
    }

    await tester.tap(navItem('Cuentas'));
    await h.settle(tester);
    expect(h.container.read(selectedNavIndexProvider), AppTab.wallet);

    await tester.tap(navItem('Invertir'));
    await h.settle(tester);
    expect(h.container.read(selectedNavIndexProvider), AppTab.investments);
    expect(find.text('Aún no registras inversiones'), findsOneWidget);

    await tester.tap(navItem('Plan'));
    await h.settle(tester);
    expect(h.container.read(selectedNavIndexProvider), AppTab.plan);
    expect(h.container.read(planSectionProvider), PlanSection.budget);

    await tester.tap(find.text('Metas').first);
    await h.settle(tester);
    expect(h.container.read(planSectionProvider), PlanSection.goals);

    await tester.tap(navItem('Coach'));
    await h.settle(tester);
    expect(h.container.read(selectedNavIndexProvider), AppTab.coach);

    await tester.tap(navItem('Inicio'));
    await h.settle(tester);
    expect(h.container.read(selectedNavIndexProvider), AppTab.home);
    await h.dispose(tester);
  });

  testWidgets('adding an investment account validates the name and persists',
      (tester) async {
    final h = await AppHarness.start(tester);
    await tester.tap(navItem('Invertir'));
    await h.settle(tester);

    await tester.tap(find.text('Agregar cuenta'));
    await h.settle(tester);
    expect(find.text('Nueva cuenta de inversión'), findsOneWidget);

    // Invalid input: empty name.
    await tester.enterText(find.byType(TextField).first, '   ');
    await tester.tap(find.text('Crear cuenta'));
    await h.settle(tester);
    expect(find.text('Ponle un nombre a la cuenta'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'MP Rendimientos');
    await tester.tap(find.text('Crear cuenta'));
    await h.pumpUntil(tester,
        () => find.text('Nueva cuenta de inversión').evaluate().isEmpty);

    expect(find.text('Nueva cuenta de inversión'), findsNothing);
    final state = h.container.read(investmentsProvider).valueOrNull;
    expect(state?.accounts.map((a) => a.name), ['MP Rendimientos']);
    expect(find.text('MP Rendimientos'), findsWidgets);
    await h.dispose(tester);
  });

  testWidgets('home hero reflects a new transaction exactly', (tester) async {
    final h = await AppHarness.start(tester);
    expect(find.text('Patrimonio neto'), findsOneWidget);
    await tester.runAsync(() => h.container
        .read(transactionsProvider.notifier)
        .add(Transaction(
          id: 'w1',
          merchant: 'Sueldo',
          amount: 1234.56,
          type: TransactionType.income,
          category: 'wc7',
          date: DateTime.now(),
          accountId: 'wallet_default',
        )));
    await h.settle(tester, rounds: 6);
    expect(h.container.read(totalBalanceProvider), 1234.56);
    expect(find.textContaining('1,234.56'), findsWidgets);
    // The hero (odometer) settles on the exact figure.
    expect(
      find.byWidgetPredicate((w) =>
          w is Text &&
          w.textSpan?.toPlainText() == '\$1,234.56' &&
          w.semanticsLabel == '\$1,234.56'),
      findsOneWidget,
    );
    expect(AppHarness.overflowingFlexes(tester), isEmpty);
    await h.dispose(tester);
  });

  testWidgets('theme switch: light and dark both render the shell',
      (tester) async {
    final h = await AppHarness.start(tester, theme: ThemeMode.light);
    final ctx = tester.element(find.byType(AppBottomNav));
    expect(Theme.of(ctx).brightness, Brightness.light);
    expect(Theme.of(ctx).scaffoldBackgroundColor, isNot(AppColors.background));

    h.container.read(themeModeProvider.notifier).state = ThemeMode.dark;
    await h.settle(tester);
    final ctx2 = tester.element(find.byType(AppBottomNav));
    expect(Theme.of(ctx2).brightness, Brightness.dark);
    expect(tester.takeException(), isNull);
    await h.dispose(tester);
  });
}
