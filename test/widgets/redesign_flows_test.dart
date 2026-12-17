import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vexa_finance/features/wallet/presentation/pages/wallet_page.dart';
import 'package:vexa_finance/core/data/local_prefs_service.dart';
import 'package:vexa_finance/core/providers/appearance_provider.dart';
import 'package:vexa_finance/features/accounts/presentation/pages/account_detail_page.dart';
import 'package:vexa_finance/features/accounts/presentation/widgets/account_card.dart';
import 'package:vexa_finance/features/accounts/presentation/widgets/wallet_stack.dart';
import 'package:vexa_finance/features/gamification/presentation/pages/streak_page.dart';
import 'package:vexa_finance/features/home/domain/models/transaction.dart';
import 'package:vexa_finance/features/home/presentation/pages/all_transactions_page.dart';
import 'package:vexa_finance/features/home/presentation/pages/transaction_detail_page.dart';
import 'package:vexa_finance/features/home/presentation/pages/quick_add_sheet.dart';
import 'package:vexa_finance/features/home/presentation/widgets/notifications_sheet.dart';
import 'package:vexa_finance/features/profile/presentation/pages/profile_page.dart';
import 'package:vexa_finance/features/wallet/domain/models/wallet_category.dart';
import 'package:vexa_finance/features/wallet/presentation/pages/wallet_categories_page.dart';
import 'package:vexa_finance/features/wallet/presentation/providers/wallet_provider.dart';
import 'package:vexa_finance/features/home/presentation/providers/home_provider.dart';
import 'package:vexa_finance/features/home/presentation/widgets/home_hero.dart';
import 'package:vexa_finance/shared/navigation/app_tabs.dart';
import 'package:vexa_finance/shared/widgets/app_bottom_nav.dart';

import 'package:vexa_finance/features/calendar/presentation/pages/financial_calendar_page.dart';
import 'package:vexa_finance/features/home/domain/models/recurring_transaction.dart';
import 'package:vexa_finance/features/home/presentation/pages/recurring_transactions_page.dart';
import 'package:vexa_finance/features/loans/domain/models/loan.dart';
import 'package:vexa_finance/features/loans/presentation/pages/loans_page.dart';
import 'package:vexa_finance/features/loans/presentation/providers/loans_provider.dart';
import 'package:vexa_finance/features/subscriptions/domain/models/subscription.dart';
import 'package:vexa_finance/features/subscriptions/presentation/pages/subscriptions_page.dart';
import 'package:vexa_finance/features/subscriptions/presentation/providers/subscriptions_provider.dart';

import 'package:vexa_finance/features/challenges/domain/models/challenge.dart';
import 'package:vexa_finance/features/challenges/presentation/pages/challenges_page.dart';
import 'package:vexa_finance/features/challenges/presentation/providers/challenges_provider.dart';
import 'package:vexa_finance/features/coach/presentation/pages/time_machine_page.dart';
import 'package:vexa_finance/features/education/presentation/pages/education_page.dart';
import 'package:vexa_finance/features/investments/domain/models/investment_models.dart';
import 'package:vexa_finance/features/investments/presentation/pages/investment_account_page.dart';
import 'package:vexa_finance/features/investments/presentation/providers/investments_providers.dart';
import 'package:vexa_finance/features/goals/domain/models/financial_goal.dart';
import 'package:vexa_finance/features/goals/presentation/pages/goal_detail_page.dart';
import 'package:vexa_finance/features/goals/presentation/providers/goal_contributions_provider.dart';
import 'package:vexa_finance/features/goals/presentation/providers/goals_provider.dart';
import 'package:vexa_finance/core/money/cash_money.dart';
import 'package:vexa_finance/shared/design_system/vx_components.dart';

import '../helpers/app_harness.dart';

Finder navItem(String label) =>
    find.descendant(of: find.byType(AppBottomNav), matching: find.text(label));

void main() {
  tearDownAll(AppHarness.closeAll);

  testWidgets('Cuentas: wallet stack opens the account detail and filters',
      (tester) async {
    final h = await AppHarness.start(tester);
    await tester.tap(navItem('Cuentas'));
    await h.settle(tester, rounds: 4);

    expect(find.byType(WalletStack), findsOneWidget);
    final accounts = h.container.read(accountsProvider);
    expect(find.byType(AccountCard), findsNWidgets(accounts.length));
    expect(find.text('Transferencias'), findsOneWidget);
    // Tools moved to Perfil › Mis datos; Importar lives on Inicio.
    expect(find.text('Herramientas'), findsNothing);
    expect(
        find.byWidgetPredicate(
            (w) => w is VxCircleButton && w.label == 'Administrar cuentas'),
        findsOneWidget);
    expect(AppHarness.overflowingFlexes(tester), isEmpty);

    // Tap the front card (the last one is fully visible): it flips to its
    // back with this month's figures; "Ver cuenta" opens the detail.
    await tester.tap(find.byType(AccountCard).last);
    await h.settle(tester);
    expect(find.byType(AccountCardBack), findsOneWidget);
    expect(find.text('Ingresos'), findsOneWidget);
    expect(find.text('Gastos'), findsOneWidget);
    expect(AppHarness.overflowingFlexes(tester), isEmpty);
    await tester.tap(find.text('Ver cuenta'));
    await h.pumpUntil(
        tester, () => find.byType(AccountDetailPage).evaluate().isNotEmpty);
    await h.settle(tester, rounds: 3);
    expect(find.byType(AccountDetailPage), findsOneWidget);
    expect(find.text('Movimientos'), findsOneWidget);
    for (final label in ['Todo', 'Gastos', 'Ingresos', 'Transferencias']) {
      expect(
          find.descendant(
              of: find.byType(AccountDetailPage), matching: find.text(label)),
          findsOneWidget,
          reason: label);
    }
    final chip = find.descendant(
        of: find.byType(AccountDetailPage),
        matching: find.text('Transferencias'));
    await tester.ensureVisible(chip);
    await h.settle(tester);
    await tester.tap(chip);
    await h.settle(tester);
    expect(find.textContaining('Sin transferencias'), findsOneWidget);
    expect(AppHarness.overflowingFlexes(tester), isEmpty);
    await h.dispose(tester);
  });

  testWidgets('Cuentas: long-press and drag a card to reorder (no sheet)',
      (tester) async {
    final h = await AppHarness.start(tester);
    await tester.tap(navItem('Cuentas'));
    await h.settle(tester, rounds: 4);
    final before = [for (final a in h.container.read(accountsProvider)) a.id];
    expect(before.length, greaterThanOrEqualTo(2));

    // Hold the first card, then drag it down past the second slot.
    final first = find.byType(AccountCard).first;
    final gesture = await tester.startGesture(tester.getTopLeft(first) +
        const Offset(60, 20));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Ordenar cuentas'), findsNothing);
    for (var i = 0; i < 6; i++) {
      await gesture.moveBy(const Offset(0, 20));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await h.settle(tester, rounds: 3);

    final after = [for (final a in h.container.read(accountsProvider)) a.id];
    expect(after.first, before[1]);
    expect(after[1], before.first);
    expect(after.toSet(), before.toSet());
    await h.dispose(tester);
  });

  testWidgets('Cuentas: swipe a card left to transfer, right to add',
      (tester) async {
    final h = await AppHarness.start(tester);
    await tester.tap(navItem('Cuentas'));
    await h.settle(tester, rounds: 4);
    final last = h.container.read(accountsProvider).last;
    final card = find.byType(AccountCard).last;

    // A short swipe does nothing and the card springs back.
    await tester.drag(card, const Offset(-40, 0));
    await h.settle(tester);
    expect(find.text('Confirmar transferencia'), findsNothing);

    // Left past the threshold: transfer from this account.
    await tester.drag(card, const Offset(-150, 0));
    await h.settle(tester);
    expect(find.text('Confirmar transferencia'), findsOneWidget);
    final sheet = tester.widget(find.byWidgetPredicate(
        (w) => w.runtimeType.toString() == '_TransferSheet'));
    expect((sheet as dynamic).fromAccountId, last.id);
    Navigator.of(tester.element(find.text('Confirmar transferencia'))).pop();
    await h.settle(tester);

    // Right: add a movement to this account.
    await tester.drag(find.byType(AccountCard).last, const Offset(150, 0));
    await h.pumpUntil(
        tester, () => find.byType(QuickAddPage).evaluate().isNotEmpty);
    expect(tester.widget<QuickAddPage>(find.byType(QuickAddPage))
        .initialAccountId, last.id);
    await h.dispose(tester);
  });

  testWidgets('Tabs: hidden tabs are offstage with their animations paused',
      (tester) async {
    final h = await AppHarness.start(tester);
    bool ticking(Finder _) => TickerMode.valuesOf(
            tester.element(find.byType(WalletPage, skipOffstage: false)))
        .enabled;
    expect(ticking(find.byType(WalletPage)), isFalse);
    expect(find.byType(WalletPage), findsNothing); // offstage

    await tester.tap(navItem('Cuentas'));
    await h.settle(tester, rounds: 3);
    expect(ticking(find.byType(WalletPage)), isTrue);
    expect(find.byType(WalletPage), findsOneWidget);
    // Inicio went offstage once the fade ended.
    expect(find.text('Patrimonio neto'), findsNothing);
    await h.dispose(tester);
  });

  testWidgets('Plan › Compromisos is reachable and renders', (tester) async {
    final h = await AppHarness.start(tester);
    await tester.tap(navItem('Plan'));
    await h.settle(tester);
    await tester.tap(find.text('Compromisos'));
    await h.settle(tester, rounds: 3);
    expect(h.container.read(planSectionProvider), PlanSection.commitments);
    expect(find.text('Comprometido al mes'), findsOneWidget);
    expect(find.text('Suscripciones'), findsWidgets);
    expect(find.text('Préstamos'), findsWidgets);
    expect(AppHarness.overflowingFlexes(tester), isEmpty);
    await h.dispose(tester);
  });

  testWidgets('Quick add (full screen): amount + category saves exactly',
      (tester) async {
    final h = await AppHarness.start(tester);
    expect(find.text('Patrimonio neto'), findsOneWidget);
    expect(find.text('Para ti'), findsOneWidget);
    expect(find.text('Mis cuentas'), findsNothing); // hidden by default
    final add = find.descendant(
        of: find.byType(HomeQuickActions), matching: find.text('Agregar'));
    await tester.ensureVisible(add);
    await h.settle(tester);
    await tester.tap(add);
    await h.pumpUntil(
        tester, () => find.byType(QuickAddPage).evaluate().isNotEmpty);
    await h.settle(tester);
    expect(AppHarness.overflowingFlexes(tester), isEmpty);

    // The whole key takes the tap, not only its glyph: press "1" near its
    // corner, far from the digit.
    await tester.tapAt(
        tester.getTopLeft(find.byKey(const ValueKey('keypad-1'))) +
            const Offset(6, 6));
    await tester.pump();
    for (final k in ['2', '.', '5']) {
      await tester.tap(find.byKey(ValueKey('keypad-$k')));
      await tester.pump();
    }
    // Pick the first expense category chip that is on screen.
    final cats = h.container
        .read(walletCategoriesProvider)
        .where((c) => c.type == WalletCategoryType.expense);
    final cat = cats.firstWhere(
        (c) => find.text(c.name).hitTestable().evaluate().isNotEmpty);
    await tester.tap(find.text(cat.name).hitTestable().first);
    await tester.pump();

    // Fresh accounts have no money: the expense is blocked with a reason
    // and nothing is saved.
    final count0 = h.container.read(transactionsProvider).length;
    await tester.tap(find.text('Guardar'));
    await h.settle(tester);
    expect(find.text('Saldo insuficiente'), findsOneWidget);
    await tester.tap(find.text('Entendido'));
    await h.settle(tester);
    expect(h.container.read(transactionsProvider).length, count0);
    expect(find.byType(QuickAddPage), findsOneWidget);

    // With enough balance the same expense goes through.
    for (final a in h.container.read(accountsProvider)) {
      await tester.runAsync(() => h.container
          .read(accountsProvider.notifier)
          .correctBalance(a.id, 100));
    }
    await h.settle(tester);
    final before = h.container.read(transactionsProvider).length;
    await tester.tap(find.text('Guardar'));
    await h.pumpUntil(
        tester, () => find.byType(QuickAddPage).evaluate().isEmpty);
    final txns = h.container.read(transactionsProvider);
    expect(txns.length, before + 1);
    final saved = txns.firstWhere((t) =>
        t.category == cat.id && t.amount == 12.5);
    expect(saved.type, TransactionType.expense);
    await h.dispose(tester);
  });

  testWidgets('Bell opens the notifications sheet', (tester) async {
    final h = await AppHarness.start(tester);
    await tester.tap(find.byIcon(Icons.notifications_none_rounded).first);
    await h.pumpUntil(tester,
        () => find.byType(NotificationsSheet).evaluate().isNotEmpty);
    await h.settle(tester);
    expect(find.text('Notificaciones'), findsOneWidget);
    expect(AppHarness.overflowingFlexes(tester), isEmpty);
    await h.dispose(tester);
  });

  testWidgets('Coach, Plan grids and Perfil render without overflow',
      (tester) async {
    final h = await AppHarness.start(tester);
    await tester.tap(navItem('Coach'));
    await h.settle(tester, rounds: 4);
    expect(find.text('Lo importante hoy'), findsOneWidget);
    expect(find.text('Herramientas'), findsOneWidget);
    expect(AppHarness.overflowingFlexes(tester), isEmpty);

    await tester.tap(navItem('Plan'));
    await h.settle(tester, rounds: 4);
    expect(find.text('Por categoría'), findsOneWidget);
    expect(find.text('Nuevo'), findsOneWidget); // add-budget tile
    expect(AppHarness.overflowingFlexes(tester), isEmpty);
    await tester.tap(find.text('Metas'));
    await h.settle(tester, rounds: 4);
    expect(find.text('Ahorrado en metas'), findsOneWidget);
    expect(AppHarness.overflowingFlexes(tester), isEmpty);

    await tester.tap(navItem('Inicio'));
    await h.settle(tester, rounds: 3);
    Navigator.of(tester.element(find.byType(HomeQuickActions))).push(
        MaterialPageRoute(builder: (_) => const ProfilePage()));
    await h.pumpUntil(
        tester, () => find.text('Editar perfil').evaluate().isNotEmpty);
    await h.settle(tester);
    expect(find.text('Mi cuenta'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Mis datos'), 200,
        scrollable: find.byType(Scrollable).last);
    expect(find.text('Todos los movimientos'), findsOneWidget);
    expect(find.text('Categorías'), findsOneWidget);
    expect(AppHarness.overflowingFlexes(tester), isEmpty);
    await h.dispose(tester);
  });

  testWidgets('Más grid, Movimientos, Detalle and Racha render', (tester) async {
    final h = await AppHarness.start(tester);
    await tester.runAsync(() => h.container
        .read(transactionsProvider.notifier)
        .add(Transaction(
            id: 'r1',
            merchant: 'Café Central',
            amount: 1234.5,
            type: TransactionType.expense,
            category: 'wc1',
            date: DateTime.now(),
            accountId: 'wallet_default')));
    await h.settle(tester, rounds: 4);
    expect(find.text('Presupuestos'), findsNothing); // lives in Plan now

    final more = find.descendant(
        of: find.byType(HomeQuickActions), matching: find.text('Más'));
    await tester.ensureVisible(more);
    await h.settle(tester);
    await tester.tap(more);
    await h.pumpUntil(
        tester, () => find.text('Más acciones').evaluate().isNotEmpty);
    await h.settle(tester);
    expect(find.text('Personalizar Inicio'), findsOneWidget);
    expect(AppHarness.overflowingFlexes(tester), isEmpty);

    await tester.tap(find.text('Movimientos').hitTestable().last);
    await h.pumpUntil(tester,
        () => find.byType(AllTransactionsPage).evaluate().isNotEmpty);
    await h.settle(tester);
    expect(find.text('Hoy'), findsWidgets);
    expect(find.text('-\$1,234.50'), findsWidgets);
    expect(AppHarness.overflowingFlexes(tester), isEmpty);

    await tester.tap(find.text('Café Central').hitTestable().first);
    await h.pumpUntil(tester,
        () => find.byType(TransactionDetailPage).evaluate().isNotEmpty);
    await h.settle(tester);
    expect(find.text('Categoría'), findsOneWidget);
    expect(find.text('Editar'), findsOneWidget);
    expect(AppHarness.overflowingFlexes(tester), isEmpty);

    Navigator.of(tester.element(find.byType(TransactionDetailPage))).push(
        MaterialPageRoute(builder: (_) => const StreakPage()));
    await h.pumpUntil(tester,
        () => find.textContaining('con movimientos').evaluate().isNotEmpty);
    await h.settle(tester);
    expect(find.text('1 día con movimientos'), findsOneWidget);
    expect(AppHarness.overflowingFlexes(tester), isEmpty);
    await h.dispose(tester);
  });

  testWidgets('Categorías: grid, detail sheet and order mode', (tester) async {
    final h = await AppHarness.start(tester);
    Navigator.of(tester.element(find.byType(HomeQuickActions))).push(
        MaterialPageRoute(builder: (_) => const WalletCategoriesPage()));
    await h.pumpUntil(tester, () => find.text('Comida').evaluate().isNotEmpty);
    await h.settle(tester);
    expect(find.text('Nueva'), findsOneWidget); // the "+" cell
    expect(AppHarness.overflowingFlexes(tester), isEmpty);

    await tester.tap(find.text('Comida').hitTestable().first);
    await h.pumpUntil(
        tester, () => find.text('Subcategorías').evaluate().isNotEmpty);
    await h.settle(tester);
    expect(find.text('Editar'), findsOneWidget);
    expect(find.text('Eliminar'), findsOneWidget);
    expect(find.text('Nueva subcategoría'), findsOneWidget);
    expect(AppHarness.overflowingFlexes(tester), isEmpty);
    Navigator.of(tester.element(find.text('Subcategorías'))).pop();
    await h.settle(tester);

    await tester.tap(find.bySemanticsLabel('Ordenar'));
    await h.pumpUntil(tester,
        () => find.text('Arrastra para cambiar el orden').evaluate().isNotEmpty);
    await h.settle(tester);
    expect(find.byIcon(Icons.drag_indicator_rounded), findsWidgets);
    expect(AppHarness.overflowingFlexes(tester), isEmpty);

    await tester.tap(find.text('Ingresos').hitTestable().first);
    await h.settle(tester);
    await tester.tap(find.bySemanticsLabel('Listo'));
    await h.settle(tester);
    expect(find.text('Nueva'), findsOneWidget);
    expect(AppHarness.overflowingFlexes(tester), isEmpty);
    await h.dispose(tester);
  });

  testWidgets('Suscripciones, Préstamos, Recurrentes and Calendario render',
      (tester) async {
    final h = await AppHarness.start(tester);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    await tester.runAsync(() async {
      await LocalPrefsService.setBool('loans_onboarding_seen', true);
      await h.container.read(subscriptionsProvider.notifier).add(Subscription(
            id: 's1',
            name: 'StreamFlix',
            amount: 199,
            nextBillingDate: today.add(const Duration(days: 3)),
            category: 'wc4',
            icon: Icons.tv_rounded,
            color: Colors.red,
            frequency: SubscriptionFrequency.monthly,
          ));
      await h.container.read(loansProvider.notifier).add(Loan(
            id: 'l1',
            name: 'Ana',
            amount: 500,
            paidAmount: 0,
            type: LoanType.lentByMe,
            date: today,
            icon: Icons.person_rounded,
            color: Colors.blue,
            dueDate: today.add(const Duration(days: 3)),
          ));
      await h.container.read(recurringListProvider.notifier).add(
            RecurringTransaction(
              id: 'r1',
              merchant: 'Renta depa',
              amount: 8000,
              type: 'expense',
              category: 'wc1',
              accountId: null,
              frequency: RecurrenceFrequency.monthly,
              nextDate: today.add(const Duration(days: 3)),
            ),
          );
    });
    await h.settle(tester, rounds: 4);
    final nav = Navigator.of(tester.element(find.byType(HomeQuickActions)));

    Future<void> open(Widget page, String waitFor) async {
      nav.push(MaterialPageRoute(builder: (_) => page));
      await h.pumpUntil(
          tester, () => find.text(waitFor).hitTestable().evaluate().isNotEmpty);
      await h.settle(tester);
      expect(AppHarness.overflowingFlexes(tester), isEmpty);
    }

    await open(const SubscriptionsPage(), 'StreamFlix');
    expect(find.text('Próximos 7 días'), findsWidgets);
    expect(find.text('\$2,388.00 al año'), findsOneWidget);
    await tester.tap(find.text('StreamFlix').hitTestable().last);
    await h.pumpUntil(tester,
        () => find.text('Registrar pago ahora').evaluate().isNotEmpty);
    await h.settle(tester);
    expect(find.text('Pausar suscripción'), findsOneWidget);
    expect(AppHarness.overflowingFlexes(tester), isEmpty);
    nav.pop();
    await h.settle(tester);
    nav.pop();
    await h.settle(tester);

    await open(const LoansPage(), 'Ana');
    expect(find.text('Me deben'), findsWidgets);
    expect(find.text('Vence en 3 días'), findsOneWidget);
    await tester.tap(find.text('Ana').hitTestable().last);
    await h.pumpUntil(tester,
        () => find.text('Editar préstamo').evaluate().isNotEmpty);
    await h.settle(tester);
    expect(AppHarness.overflowingFlexes(tester), isEmpty);
    nav.pop();
    await h.settle(tester);
    nav.pop();
    await h.settle(tester);

    await open(const RecurringTransactionsPage(), 'Renta depa');
    expect(find.text('Estimado'), findsOneWidget);
    nav.pop();
    await h.settle(tester);

    await open(const FinancialCalendarPage(), 'Calendario');
    expect(find.text('Programado'), findsWidgets); // legend
    final target = today.add(const Duration(days: 3));
    if (target.month != today.month) {
      await tester.tap(find.bySemanticsLabel('Mes siguiente'));
      await h.settle(tester);
    }
    await tester.tap(find.bySemanticsLabel('Día ${target.day}').first);
    await h.settle(tester);
    expect(find.text('Renta depa'), findsOneWidget);
    expect(find.text('Suscripción · Mensual'), findsOneWidget);
    expect(find.text('Vence · te deben'), findsOneWidget);
    expect(AppHarness.overflowingFlexes(tester), isEmpty);
    await h.dispose(tester);
  });

  testWidgets('Cuenta agrupada, Meta con aportes, Retos y Educación render',
      (tester) async {
    final h = await AppHarness.start(tester);
    final now = DateTime.now();
    await tester.runAsync(() async {
      await h.container.read(transactionsProvider.notifier).add(Transaction(
            id: 'ad1',
            merchant: 'Mercado Sur',
            amount: 250.5,
            type: TransactionType.expense,
            category: 'wc1',
            date: now,
            accountId: 'wallet_default',
          ));
      await h.container.read(goalsProvider.notifier).add(FinancialGoal(
            id: 'g1',
            title: 'Viaje',
            icon: Icons.flight_rounded,
            color: Colors.teal,
            current: 0,
            target: 1200,
            deadline: DateTime(now.year + 1, now.month, now.day),
          ));
      await h.container.read(goalsProvider.notifier).addProgress('g1', 300);
      await h.container.read(challengesProvider.notifier).add(Challenge(
            id: 'c1',
            name: 'Sin delivery',
            description: '',
            icon: Icons.no_food_rounded,
            color: Colors.orange,
            frequency: ChallengeFrequency.daily,
            durationDays: 30,
            startDate: now,
          ));
    });
    await h.settle(tester, rounds: 4);
    expect(h.container.read(goalContributionsProvider)['g1']?.single.amount,
        300);
    final nav = Navigator.of(tester.element(find.byType(HomeQuickActions)));

    Future<void> open(Widget page, String waitFor) async {
      nav.push(MaterialPageRoute(builder: (_) => page));
      await h.pumpUntil(
          tester, () => find.text(waitFor).evaluate().isNotEmpty);
      await h.settle(tester);
      expect(AppHarness.overflowingFlexes(tester), isEmpty);
    }

    await open(const AccountDetailPage(accountId: 'wallet_default'),
        'En qué se va');
    await tester.scrollUntilVisible(find.text('Mercado Sur'), 300,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Hoy'), findsWidgets); // day header
    nav.pop();
    await h.settle(tester);

    await open(const GoalDetailPage(goalId: 'g1'), 'Aportes');
    expect(find.text('Ahorra al mes'.toUpperCase()), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Aporte'), 300,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('+\$300.00'), findsOneWidget);
    nav.pop();
    await h.settle(tester);

    await open(const ChallengesPage(), 'En curso');
    expect(find.text('Sin delivery'), findsOneWidget);
    expect(find.text('de racha'), findsOneWidget);
    nav.pop();
    await h.settle(tester);

    await open(const EducationPage(), 'Leer completo');
    expect(find.byType(VxCarousel), findsWidgets);
    await h.dispose(tester);
  });

  testWidgets('Time Machine: year timeline selects the horizon',
      (tester) async {
    final h = await AppHarness.start(tester);
    final nav = Navigator.of(tester.element(find.byType(HomeQuickActions)));
    nav.push(MaterialPageRoute(builder: (_) => const TimeMachinePage()));
    await h.pumpUntil(
        tester, () => find.text('Línea de tiempo').evaluate().isNotEmpty);
    await h.settle(tester);
    expect(AppHarness.overflowingFlexes(tester), isEmpty);
    expect(find.text('EN 10 AÑOS PODRÍAN SER'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('En 20 años'), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('En 20 años'));
    await h.settle(tester);
    expect(find.text('EN 20 AÑOS PODRÍAN SER'), findsOneWidget);
    await h.dispose(tester);
  });

  testWidgets('Detalle de inversión: value hero, grouped lists and options',
      (tester) async {
    final h = await AppHarness.start(tester);
    await tester.runAsync(() => h.container
        .read(investmentsProvider.notifier)
        .addAccount(InvestmentAccount(
          id: 'mp1',
          name: 'MP Rendimientos',
          institution: InvestmentInstitution.mercadoPago,
          currency: 'MXN',
          valuationMethod: ValuationMethod.balanceSnapshot,
          createdAt: DateTime.utc(2026, 1, 1),
        )));
    await h.settle(tester);
    final nav = Navigator.of(tester.element(find.byType(HomeQuickActions)));
    nav.push(MaterialPageRoute(
        builder: (_) => const InvestmentAccountPage(accountId: 'mp1')));
    await h.pumpUntil(
        tester, () => find.text('VALOR ACTUAL').evaluate().isNotEmpty);
    await h.settle(tester);
    expect(AppHarness.overflowingFlexes(tester), isEmpty);
    expect(find.text('MP Rendimientos'), findsOneWidget);
    expect(find.text('Registrar'), findsOneWidget);
    expect(find.text('Movimientos'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Opciones'));
    await h.settle(tester);
    expect(find.text('Importar CSV'), findsOneWidget);
    expect(find.text('Archivar'), findsOneWidget);
    expect(find.text('Eliminar'), findsOneWidget);
    await h.dispose(tester);
  });

  testWidgets('Calidad visual: Bajo removes blur, Alto restores it',
      (tester) async {
    final h = await AppHarness.start(tester);
    expect(find.byType(BackdropFilter), findsWidgets);

    await tester.runAsync(() => h.container
        .read(visualQualityProvider.notifier)
        .set(VisualQuality.low));
    await h.settle(tester);
    expect(find.byType(BackdropFilter), findsNothing);
    final stored = await tester.runAsync(
        () => LocalPrefsService.getInt('settings_visual_quality'));
    expect(stored, VisualQuality.low.index);

    await tester.runAsync(() => h.container
        .read(visualQualityProvider.notifier)
        .set(VisualQuality.medium));
    await h.settle(tester);
    // Medium keeps blur only on chrome (the tab capsule and "+" circle).
    expect(find.byType(BackdropFilter), findsWidgets);

    await tester.runAsync(() => h.container
        .read(visualQualityProvider.notifier)
        .set(VisualQuality.high));
    await h.settle(tester);
    expect(find.byType(BackdropFilter), findsWidgets);
    await h.dispose(tester);
  });

  testWidgets(
      'Formularios de cuenta: corrección negativa exacta y color propio '
      'conservado al editar', (tester) async {
    final h = await AppHarness.start(tester);
    await tester.tap(navItem('Cuentas'));
    await h.settle(tester, rounds: 4);
    await tester.tap(find.byType(AccountCard).last);
    await h.settle(tester);
    await tester.tap(find.text('Ver cuenta'));
    await h.pumpUntil(
        tester, () => find.byType(AccountDetailPage).evaluate().isNotEmpty);
    await h.settle(tester, rounds: 3);
    final id = tester.widget<AccountDetailPage>(find.byType(AccountDetailPage))
        .accountId;
    final notifier = h.container.read(accountsProvider.notifier);
    final first =
        h.container.read(accountsProvider).firstWhere((a) => a.id == id);
    // A colour that is not one of the swatches must survive an edit.
    const custom = Color(0xFF123456);
    await tester.runAsync(
        () => notifier.updateAccount(first.copyWith(color: custom)));
    await h.settle(tester);

    // Ajustar → negative real balance.
    await tester.tap(find.descendant(
        of: find.byType(AccountDetailPage), matching: find.text('Ajustar')));
    await h.pumpUntil(
        tester, () => find.text('Corrección de saldo').evaluate().isNotEmpty);
    await h.settle(tester);
    expect(find.text('Saldo actual'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '-120.10');
    await tester.tap(find.text('Aplicar corrección'));
    await h.pumpUntil(tester,
        () => find.text('Aplicar corrección').evaluate().isEmpty);
    final corrected =
        h.container.read(accountsProvider).firstWhere((a) => a.id == first.id);
    expect(corrected.balance, -120.10);
    final adj = h.container
        .read(transactionsProvider)
        .firstWhere((t) => t.merchant == 'Corrección de saldo');
    expect(adj.amount, subtractCash(first.balance, -120.10).abs());

    // Editar → save without touching the colour.
    await tester.tap(find.descendant(
        of: find.byType(AccountDetailPage), matching: find.text('Editar')));
    await h.pumpUntil(
        tester, () => find.text('Guardar cambios').evaluate().isNotEmpty);
    await h.settle(tester);
    expect(find.text('Cuenta de ahorro'), findsOneWidget);
    await tester.tap(find.text('Guardar cambios'));
    await h.pumpUntil(
        tester, () => find.text('Guardar cambios').evaluate().isEmpty);
    final edited =
        h.container.read(accountsProvider).firstWhere((a) => a.id == first.id);
    expect(edited.color.toARGB32(), custom.toARGB32());
    expect(AppHarness.overflowingFlexes(tester), isEmpty);
    await h.dispose(tester);
  });

  testWidgets(
      'Editar meta: la nota se guarda y no se pierden centavos ni el color',
      (tester) async {
    final h = await AppHarness.start(tester);
    final goals = h.container.read(goalsProvider.notifier);
    await tester.runAsync(() => goals.reset());
    await tester.runAsync(() => goals.add(FinancialGoal(
          id: 'gn',
          title: 'Viaje',
          icon: Icons.flight_outlined,
          color: const Color(0xFF123456),
          current: 250.55,
          target: 1500.5,
          deadline: DateTime.now().add(const Duration(days: 120)),
          note: 'Primera nota',
        )));
    await tester.tap(navItem('Plan'));
    await h.settle(tester, rounds: 3);
    await tester.tap(find.text('Metas').first);
    await h.settle(tester, rounds: 3);

    await tester.tap(find.bySemanticsLabel('Editar meta').first);
    await h.pumpUntil(
        tester, () => find.text('Guardar cambios').evaluate().isNotEmpty);
    await h.settle(tester);
    // Exact amounts and the note are prefilled.
    expect(find.text('1500.50'), findsOneWidget);
    expect(find.text('250.55'), findsOneWidget);
    final note = find.descendant(
        of: find.byKey(const Key('goal-note')),
        matching: find.byType(EditableText));
    expect(tester.widget<EditableText>(note).controller.text, 'Primera nota');
    await tester.enterText(find.byKey(const Key('goal-note')), '  Para julio ');
    await tester.ensureVisible(find.text('Guardar cambios'));
    await h.settle(tester);
    await tester.tap(find.text('Guardar cambios'));
    await h.pumpUntil(
        tester, () => find.text('Guardar cambios').evaluate().isEmpty);

    final g = h.container.read(goalsProvider).single;
    expect(g.note, 'Para julio');
    expect(g.target, 1500.5);
    expect(g.current, 250.55);
    expect(g.color.toARGB32(), 0xFF123456);
    await h.dispose(tester);
  });

  testWidgets(
      'Movimiento de Bitcoin: tipos a todo lo ancho, "?" y "Más opciones"',
      (tester) async {
    final h = await AppHarness.start(tester);
    await tester.runAsync(() => h.container
        .read(investmentsProvider.notifier)
        .addAccount(InvestmentAccount(
          id: 'btc1',
          name: 'Mi Bitcoin',
          institution: InvestmentInstitution.bitcoin,
          currency: 'MXN',
          valuationMethod: ValuationMethod.marketPriced,
          createdAt: DateTime.utc(2026, 1, 1),
        )));
    await h.settle(tester);
    final nav = Navigator.of(tester.element(find.byType(HomeQuickActions)));
    nav.push(MaterialPageRoute(
        builder: (_) => const InvestmentAccountPage(accountId: 'btc1')));
    await h.pumpUntil(
        tester, () => find.text('VALOR ACTUAL').evaluate().isNotEmpty);
    await h.settle(tester);
    final pill = find.text('Movimiento').evaluate().isNotEmpty
        ? find.text('Movimiento')
        : find.text('Registrar');
    await tester.tap(pill.last);
    await h.pumpUntil(
        tester, () => find.text('Nuevo movimiento').evaluate().isNotEmpty);
    await h.settle(tester);

    // The four Bitcoin types fill the width two by two.
    final screenW = tester.getSize(find.byType(MaterialApp).first).width;
    for (final label in ['Compra', 'Venta', 'Rendimiento', 'Comisión']) {
      final tile = find
          .ancestor(of: find.text(label), matching: find.byType(AnimatedContainer))
          .first;
      expect(tester.getSize(tile).width, greaterThan(screenW / 2 - 40),
          reason: label);
    }
    final left = tester.getRect(find
        .ancestor(of: find.text('Compra'), matching: find.byType(AnimatedContainer))
        .first);
    final right = tester.getRect(find
        .ancestor(of: find.text('Venta'), matching: find.byType(AnimatedContainer))
        .first);
    expect(right.right - left.left, greaterThan(screenW - 60));
    expect(AppHarness.overflowingFlexes(tester), isEmpty);

    // Optional fields start folded.
    expect(find.text('Comisión, cuenta, nota').evaluate().isNotEmpty ||
        find.text('Comisión, nota').evaluate().isNotEmpty, isTrue);
    expect(find.text('Nota'), findsNothing);
    await tester.ensureVisible(find.text('Más opciones'));
    await tester.tap(find.text('Más opciones'));
    await h.settle(tester);
    expect(find.text('Nota'), findsOneWidget);

    // "?" opens the explanation.
    final semantics = tester.ensureSemantics();
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('Ayuda: Tipos de movimiento'));
    await h.pumpUntil(
        tester, () => find.text('Entendido').evaluate().isNotEmpty);
    expect(find.textContaining('costo promedio'), findsOneWidget);
    semantics.dispose();
    await h.dispose(tester);
  });
}
