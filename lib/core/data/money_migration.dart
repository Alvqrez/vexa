import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:isar/isar.dart';

import '../money/cash_money.dart';
import 'isar_service.dart';
import 'local_prefs_service.dart';

/// Money migration v1: backfills the integer-cents columns added to the cash
/// ledger schemas (see core/money/cash_money.dart).
///
/// SAFETY
/// * Additive: only the new `*Cents` columns are written. The original
///   `double` columns are left exactly as they were, so the pre-migration
///   value of every row remains in the database for audit or rollback.
/// * Idempotent: only rows whose cents column is still null are touched, so a
///   crash half-way is simply resumed on the next launch.
/// * Non-blocking: if it fails, every mapper still derives cents from the
///   double on read (`cents ?? toCentsLenient(double)`), so the app shows the
///   same numbers either way; the error is recorded and the run is retried.
/// * Each collection is migrated in its own transaction: all of its rows or
///   none.
///
/// The report (rows per collection, values that carried float noise and the
/// largest correction) is stored in prefs under [kMoneyMigrationReportKey].

const kMoneyMigrationReportKey = 'money_migration_v1_report';

/// Outcome of converting one stored double.
class CentsConversion {
  const CentsConversion(
    this.cents, {
    required this.adjustment,
    required this.nonFinite,
  });

  final int cents;

  /// |original − cents/100|: float noise removed (e.g. 0.30000000000000004)
  /// or sub-cent precision rounded half-even.
  final double adjustment;

  /// The stored value was NaN/∞ (corrupt). Recorded as 0 and reported.
  final bool nonFinite;
}

CentsConversion convertStoredAmount(double v) {
  if (v.isNaN || v.isInfinite) {
    return const CentsConversion(0, adjustment: 0, nonFinite: true);
  }
  final cents = toCentsLenient(v);
  return CentsConversion(
    cents,
    adjustment: (v - fromCents(cents)).abs(),
    nonFinite: false,
  );
}

class MoneyMigrationReport {
  MoneyMigrationReport();

  final Map<String, int> rowsByCollection = {};
  int valuesConverted = 0;
  int valuesAdjusted = 0;
  int nonFiniteValues = 0;
  double maxAdjustment = 0;

  /// Values whose correction was ≥ half a cent: genuine sub-cent precision
  /// (not just float noise). Listed by collection for transparency.
  final Map<String, int> subCentRounded = {};

  void record(String collection, CentsConversion c) {
    valuesConverted++;
    if (c.nonFinite) nonFiniteValues++;
    if (c.adjustment > 0) valuesAdjusted++;
    if (c.adjustment > maxAdjustment) maxAdjustment = c.adjustment;
    if (c.adjustment >= 0.005 - 1e-12) {
      subCentRounded[collection] = (subCentRounded[collection] ?? 0) + 1;
    }
  }

  Map<String, dynamic> toJson() => {
    'version': 1,
    'rows': rowsByCollection,
    'valuesConverted': valuesConverted,
    'valuesAdjusted': valuesAdjusted,
    'nonFiniteValues': nonFiniteValues,
    'maxAdjustment': maxAdjustment,
    'subCentRounded': subCentRounded,
  };
}

/// Runs the migration. Returns the report, or null if there was nothing to
/// migrate. Never throws: failures are logged and retried on next launch.
Future<MoneyMigrationReport?> runMoneyMigrationV1(Isar isar) async {
  try {
    final report = MoneyMigrationReport();
    var touched = 0;

    final accounts = await isar.isarAccounts
        .filter()
        .balanceCentsIsNull()
        .findAll();
    for (final r in accounts) {
      final c = convertStoredAmount(r.balance);
      report.record('accounts', c);
      r.balanceCents = c.cents;
    }
    if (accounts.isNotEmpty) {
      await isar.writeTxn(() => isar.isarAccounts.putAll(accounts));
      report.rowsByCollection['accounts'] = accounts.length;
      touched += accounts.length;
    }

    final txs = await isar.isarTransactions
        .filter()
        .amountCentsIsNull()
        .findAll();
    for (final r in txs) {
      final c = convertStoredAmount(r.amount);
      report.record('transactions', c);
      r.amountCents = c.cents;
    }
    if (txs.isNotEmpty) {
      await isar.writeTxn(() => isar.isarTransactions.putAll(txs));
      report.rowsByCollection['transactions'] = txs.length;
      touched += txs.length;
    }

    final budgets = await isar.isarBudgetItems
        .filter()
        .limitCentsIsNull()
        .findAll();
    for (final r in budgets) {
      final c = convertStoredAmount(r.limit);
      report.record('budgets', c);
      r.limitCents = c.cents;
    }
    if (budgets.isNotEmpty) {
      await isar.writeTxn(() => isar.isarBudgetItems.putAll(budgets));
      report.rowsByCollection['budgets'] = budgets.length;
      touched += budgets.length;
    }

    final goals = await isar.isarFinancialGoals
        .filter()
        .currentCentsIsNull()
        .or()
        .targetCentsIsNull()
        .findAll();
    for (final r in goals) {
      final cur = convertStoredAmount(r.current);
      final tgt = convertStoredAmount(r.target);
      report.record('goals', cur);
      report.record('goals', tgt);
      r.currentCents ??= cur.cents;
      r.targetCents ??= tgt.cents;
    }
    if (goals.isNotEmpty) {
      await isar.writeTxn(() => isar.isarFinancialGoals.putAll(goals));
      report.rowsByCollection['goals'] = goals.length;
      touched += goals.length;
    }

    final loans = await isar.isarLoans
        .filter()
        .amountCentsIsNull()
        .or()
        .paidAmountCentsIsNull()
        .findAll();
    for (final r in loans) {
      final a = convertStoredAmount(r.amount);
      final p = convertStoredAmount(r.paidAmount);
      report.record('loans', a);
      report.record('loans', p);
      r.amountCents ??= a.cents;
      r.paidAmountCents ??= p.cents;
    }
    if (loans.isNotEmpty) {
      await isar.writeTxn(() => isar.isarLoans.putAll(loans));
      report.rowsByCollection['loans'] = loans.length;
      touched += loans.length;
    }

    final subs = await isar.isarSubscriptions
        .filter()
        .amountCentsIsNull()
        .findAll();
    for (final r in subs) {
      final c = convertStoredAmount(r.amount);
      report.record('subscriptions', c);
      r.amountCents = c.cents;
    }
    if (subs.isNotEmpty) {
      await isar.writeTxn(() => isar.isarSubscriptions.putAll(subs));
      report.rowsByCollection['subscriptions'] = subs.length;
      touched += subs.length;
    }

    if (touched == 0) return null;
    // Counts only — never amounts or names — so the report is safe to keep.
    await LocalPrefsService.setString(
      kMoneyMigrationReportKey,
      jsonEncode(report.toJson()),
    );
    debugPrint(
      'Money migration v1: $touched rows, '
      '${report.valuesAdjusted} values normalised, '
      '${report.nonFiniteValues} non-finite.',
    );
    return report;
  } catch (e) {
    debugPrint('Money migration v1 failed (will retry next launch): $e');
    return null;
  }
}
