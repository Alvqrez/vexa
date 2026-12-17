import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:vexa_finance/core/data/isar_service.dart';
import 'package:vexa_finance/core/data/local_prefs_service.dart';
import 'package:vexa_finance/core/data/money_migration.dart';
import 'package:vexa_finance/core/providers/isar_provider.dart';
import 'package:vexa_finance/features/goals/presentation/providers/goals_provider.dart';
import 'package:vexa_finance/features/home/presentation/providers/home_provider.dart';
import 'package:vexa_finance/features/loans/presentation/providers/loans_provider.dart';

import '../helpers/test_isar.dart';

/// Rows exactly as a pre-migration app version wrote them: double only,
/// cents columns null.
Future<void> _seedLegacy(Isar isar) async {
  await isar.writeTxn(() async {
    await isar.isarAccounts.putAll([
      IsarAccount()
        ..accountId = 'a1'
        ..name = 'Banco'
        ..balance = 0.1 + 0.2 // 0.30000000000000004 — float noise
        ..colorValue = 0
        ..iconStr = 'bank',
      IsarAccount()
        ..accountId = 'a2'
        ..name = 'Tarjeta'
        ..balance = -1234.56
        ..colorValue = 0
        ..iconStr = 'creditCard',
    ]);
    await isar.isarTransactions.putAll([
      IsarTransaction()
        ..txId = 't1'
        ..merchant = 'Café'
        ..amount = 0.29
        ..typeStr = 'expense'
        ..categoryStr = 'wc1'
        ..date = DateTime(2026, 3, 1),
      IsarTransaction()
        ..txId = 't2'
        ..merchant = 'Interés'
        ..amount = 10.125 // genuine sub-cent value → half-even → 10.12
        ..typeStr = 'income'
        ..categoryStr = 'wc7'
        ..date = DateTime(2026, 3, 2),
      IsarTransaction()
        ..txId = 't3'
        ..merchant = 'Corrupto'
        ..amount = double.nan
        ..typeStr = 'expense'
        ..categoryStr = 'wc1'
        ..date = DateTime(2026, 3, 3),
    ]);
    await isar.isarFinancialGoals.put(IsarFinancialGoal()
      ..goalId = 'g1'
      ..title = 'Viaje'
      ..iconCodePoint = 0
      ..colorValue = 0
      ..current = 1800.0000000002
      ..target = 6000
      ..deadline = DateTime(2027)
      ..completed = false);
    await isar.isarLoans.put(IsarLoan()
      ..loanId = 'l1'
      ..name = 'Préstamo'
      ..amount = 100
      ..paidAmount = 33.33 + 33.33 + 33.33
      ..typeStr = 'lentByMe'
      ..date = DateTime(2026)
      ..iconCodePoint = 0
      ..colorValue = 0);
    await isar.isarBudgetItems.put(IsarBudgetItem()
      ..budgetId = 'b1'
      ..name = 'Comida'
      ..iconCodePoint = 0
      ..colorValue = 0
      ..limit = 250.5);
    await isar.isarSubscriptions.put(IsarSubscription()
      ..subscriptionId = 's1'
      ..name = 'Música'
      ..amount = 9.99
      ..nextBillingDate = DateTime(2026, 4)
      ..categoryStr = 'wc4'
      ..iconCodePoint = 0
      ..colorValue = 0
      ..frequencyStr = 'monthly'
      ..isActive = true);
  });
}

void main() {
  late Isar isar;
  setUp(() async {
    LocalPrefsService.resetForTesting();
    isar = await openTestIsar();
  });
  tearDown(() => closeTestIsar(isar));

  test('backfills cents for every collection and keeps the original doubles',
      () async {
    await _seedLegacy(isar);
    final report = await runMoneyMigrationV1(isar);
    expect(report, isNotNull);

    final a1 = await isar.isarAccounts.getByAccountId('a1');
    expect(a1!.balanceCents, 30);
    expect(a1.balance, 0.1 + 0.2, reason: 'original double untouched');
    expect((await isar.isarAccounts.getByAccountId('a2'))!.balanceCents,
        -123456);

    expect((await isar.isarTransactions.getByTxId('t1'))!.amountCents, 29);
    expect((await isar.isarTransactions.getByTxId('t2'))!.amountCents, 1012);
    expect((await isar.isarTransactions.getByTxId('t3'))!.amountCents, 0);

    final g = await isar.isarFinancialGoals.getByGoalId('g1');
    expect(g!.currentCents, 180000);
    expect(g.targetCents, 600000);
    final l = await isar.isarLoans.getByLoanId('l1');
    expect(l!.amountCents, 10000);
    expect(l.paidAmountCents, 9999);
    expect((await isar.isarBudgetItems.getByBudgetId('b1'))!.limitCents, 25050);
    expect((await isar.isarSubscriptions.getBySubscriptionId('s1'))!.amountCents,
        999);

    expect(report!.rowsByCollection, {
      'accounts': 2,
      'transactions': 3,
      'budgets': 1,
      'goals': 1,
      'loans': 1,
      'subscriptions': 1,
    });
    expect(report.nonFiniteValues, 1);
    expect(report.subCentRounded['transactions'], 1); // 10.125
    expect(report.maxAdjustment, closeTo(0.005, 1e-9));

    final stored = jsonDecode(
        (await LocalPrefsService.getString(kMoneyMigrationReportKey))!) as Map;
    expect(stored['valuesConverted'], report.valuesConverted);
    expect(jsonEncode(stored), isNot(contains('Banco')),
        reason: 'the report holds counts only, never names or amounts');
  });

  test('is idempotent: a second run touches nothing', () async {
    await _seedLegacy(isar);
    await runMoneyMigrationV1(isar);
    expect(await runMoneyMigrationV1(isar), isNull);
  });

  test('resumes a partial migration without overwriting migrated values',
      () async {
    await _seedLegacy(isar);
    // Simulate a crash after one row was migrated with a different value.
    final a1 = (await isar.isarAccounts.getByAccountId('a1'))!..balanceCents = 31;
    await isar.writeTxn(() => isar.isarAccounts.put(a1));
    await runMoneyMigrationV1(isar);
    expect((await isar.isarAccounts.getByAccountId('a1'))!.balanceCents, 31);
    expect((await isar.isarAccounts.getByAccountId('a2'))!.balanceCents,
        -123456);
  });

  test('providers read cents as the source of truth (and legacy rows too)',
      () async {
    await _seedLegacy(isar);
    // Leave the migration NOT run: mappers must derive cents lazily.
    final c = ProviderContainer(
        overrides: [isarProvider.overrideWithValue(isar)]);
    addTearDown(c.dispose);
    c.read(accountsProvider);
    c.read(goalsProvider);
    c.read(loansProvider);
    await waitFor(() =>
        c.read(accountsProvider).length == 2 &&
        c.read(goalsProvider).isNotEmpty &&
        c.read(loansProvider).isNotEmpty);

    final accounts = c.read(accountsProvider);
    expect(accounts.firstWhere((a) => a.id == 'a1').balance, 0.3);
    expect(c.read(totalBalanceProvider), -1234.26);
    expect(c.read(goalsProvider).single.current, 1800);
    final loan = c.read(loansProvider).single;
    expect(loan.paidAmount, 99.99);
    expect(loan.remainingAmount, 0.01);
    expect(loan.isSettled, isTrue, reason: 'one-cent business tolerance');
  });

  test('writes after migration store canonical cents and doubles', () async {
    final c = ProviderContainer(
        overrides: [isarProvider.overrideWithValue(isar)]);
    addTearDown(c.dispose);
    c.read(accountsProvider);
    await waitFor(() => c.read(accountsProvider).isNotEmpty);
    final n = c.read(accountsProvider.notifier);
    for (var i = 0; i < 1000; i++) {
      await n.adjustBalance('wallet_default', 0.1);
    }
    final row = await isar.isarAccounts.getByAccountId('wallet_default');
    expect(row!.balanceCents, 10000);
    expect(row.balance, 100.0);
    expect(c.read(accountsProvider).firstWhere((a) => a.id == 'wallet_default')
        .balance, 100.0);
    // 1,000 real Isar writes: give it room when the whole suite runs in
    // parallel (the default 30 s was exceeded under load).
  }, timeout: const Timeout(Duration(minutes: 3)));
}
