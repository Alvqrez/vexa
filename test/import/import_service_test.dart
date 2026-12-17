import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:vexa_finance/core/data/local_prefs_service.dart';
import 'package:vexa_finance/core/providers/isar_provider.dart';
import 'package:vexa_finance/features/home/domain/models/transaction.dart';
import 'package:vexa_finance/features/home/presentation/providers/home_provider.dart';
import 'package:vexa_finance/features/import/data/import_service.dart';
import 'package:vexa_finance/features/import/domain/csv_parser.dart';
import 'package:vexa_finance/features/import/domain/import_engine.dart';
import 'package:vexa_finance/features/import/domain/import_formats.dart';
import 'package:vexa_finance/features/import/domain/import_models.dart';
import 'package:vexa_finance/features/investments/domain/money.dart';
import 'package:vexa_finance/features/investments/domain/models/investment_models.dart';
import 'package:vexa_finance/features/investments/presentation/providers/investments_providers.dart';

import '../helpers/test_isar.dart';
import 'csv_domain_test.dart' show bankSemicolon, brokerage, mpReleased;

Future<ImportPreview> _preview(ProviderContainer c, String csv,
    ImportTargetKind target, String accountId) async {
  final table = parseCsv(csv);
  final format = rankFormats(table.headers).first.$1;
  final ctx = await c.read(importServiceProvider).contextFor(target, accountId);
  return buildPreview(
      table: table,
      format: format,
      mapping: format.proposeMapping(table),
      target: target,
      context: ctx);
}

String _sha(String s) => sha256Of(Uint8List.fromList(utf8.encode(s)));

void main() {
  late Isar isar;
  late ProviderContainer c;

  setUp(() async {
    LocalPrefsService.resetForTesting();
    isar = await openTestIsar();
    c = ProviderContainer(overrides: [isarProvider.overrideWithValue(isar)]);
    c.read(accountsProvider);
    c.read(transactionsProvider);
    c.listen(investmentsProvider, (_, _) {});
    await waitFor(() =>
        c.read(accountsProvider).length == 2 &&
        c.read(investmentsProvider).hasValue);
  });
  tearDown(() async {
    c.dispose();
    await closeTestIsar(isar);
  });

  double balance(String id) =>
      c.read(accountsProvider).firstWhere((a) => a.id == id).balance;

  group('cash import', () {
    test('Mercado Pago: balance moves by the exact net, batch keeps rows',
        () async {
      final svc = c.read(importServiceProvider);
      final p = await _preview(c, mpReleased, ImportTargetKind.cash, 'wallet_default');
      final res = await svc.commitCash(
        preview: p,
        accountId: 'wallet_default',
        incomeCategoryId: 'wc8',
        expenseCategoryId: 'wc6',
        fileName: 'mp.csv',
        fileSha256: _sha(mpReleased),
      );
      // 348.50 + 0.29 + 12.00 − 100.10 = 260.69 (transfers/summary excluded)
      expect(balance('wallet_default'), 260.69);
      final txs = c.read(transactionsProvider);
      expect(txs.length, 4);
      expect(txs.where((t) => t.type == TransactionType.income).length, 3);
      final refund = txs.firstWhere((t) => t.type == TransactionType.expense);
      expect(refund.amount, 100.10);
      expect(refund.category, 'wc6');
      expect(refund.tags, contains('importado'));
      expect(refund.note, contains('línea 5'));

      final b = res.batch;
      expect(b.records.length, 8, reason: 'every source row is kept');
      expect(b.importedCount, 4);
      final payout = b.records.firstWhere((r) => r.kind == ImportKind.transferOut);
      expect(payout.outcome, RecordOutcome.skipped);
      expect(payout.raw['DESCRIPTION'], 'payout');
      expect(payout.message, contains('Transferencia'));

      // Persisted and reloadable.
      final reloaded = await IsarImportBatchRepository(isar).loadAll();
      expect(reloaded.single.records.length, 8);
      expect(reloaded.single.importedCount, 4);
      expect(reloaded.single.records[1].recordId, isNotNull);
    });

    test('re-importing the same file finds nothing new', () async {
      final svc = c.read(importServiceProvider);
      final p1 = await _preview(c, mpReleased, ImportTargetKind.cash, 'wallet_default');
      await svc.commitCash(
          preview: p1,
          accountId: 'wallet_default',
          incomeCategoryId: 'wc8',
          expenseCategoryId: 'wc6',
          fileName: 'mp.csv',
          fileSha256: _sha(mpReleased));
      expect(await svc.previousImportOf(_sha(mpReleased)), isNotNull);
      final p2 = await _preview(c, mpReleased, ImportTargetKind.cash, 'wallet_default');
      expect(p2.includedCount, 0);
      expect(p2.records.where((r) => r.duplicate == DuplicateStatus.previousImport).length, 4);
    });

    test('rows without reference are flagged against existing movements',
        () async {
      final svc = c.read(importServiceProvider);
      final p1 = await _preview(c, bankSemicolon, ImportTargetKind.cash, 'wallet_default');
      await svc.commitCash(
          preview: p1,
          accountId: 'wallet_default',
          incomeCategoryId: 'wc7',
          expenseCategoryId: 'wc1',
          fileName: 'banco.csv',
          fileSha256: _sha(bankSemicolon));
      expect(balance('wallet_default'), 15000.00 - 1234.56 - 45.50);
      final p2 = await _preview(c, bankSemicolon, ImportTargetKind.cash, 'wallet_default');
      expect(p2.includedCount, 0);
      expect(p2.records.where((r) => r.duplicate == DuplicateStatus.possibleExisting).length, 3);
    });

    test('undo removes exactly what was imported and restores the balance',
        () async {
      final svc = c.read(importServiceProvider);
      await c.read(accountsProvider.notifier).adjustBalance('wallet_default', 100.01);
      final p = await _preview(c, bankSemicolon, ImportTargetKind.cash, 'wallet_default');
      final res = await svc.commitCash(
          preview: p,
          accountId: 'wallet_default',
          incomeCategoryId: 'wc7',
          expenseCategoryId: 'wc1',
          fileName: 'banco.csv',
          fileSha256: _sha(bankSemicolon));
      expect(balance('wallet_default'), 100.01 + 15000 - 1234.56 - 45.50);
      expect(await svc.undo(res.batch), isNull);
      expect(balance('wallet_default'), 100.01);
      expect(c.read(transactionsProvider), isEmpty);
      final b = (await svc.batches()).single;
      expect(b.undone, isTrue);
      // After undo the same file can be imported again.
      final again = await _preview(c, bankSemicolon, ImportTargetKind.cash, 'wallet_default');
      expect(again.includedCount, 3);
    });

    test('1,000 imported cents keep the balance exact', () async {
      final b = StringBuffer('Fecha,Concepto,Monto\n');
      for (var i = 0; i < 1000; i++) {
        b.write('01/03/2026,x$i,0.01\n');
      }
      final csv = b.toString();
      final p = await _preview(c, csv, ImportTargetKind.cash, 'wallet_default');
      await c.read(importServiceProvider).commitCash(
          preview: p,
          accountId: 'wallet_default',
          incomeCategoryId: 'wc7',
          expenseCategoryId: 'wc1',
          fileName: 'cents.csv',
          fileSha256: _sha(csv));
      expect(balance('wallet_default'), 10.00);
      // Fingerprints of identical movements do not block each other within
      // the same file (no reference → no in-file duplicate).
      expect(c.read(transactionsProvider).length, 1000);
    });
  });

  group('investment import', () {
    final gbm = InvestmentAccount(
      id: 'gbm',
      name: 'GBM',
      institution: InvestmentInstitution.gbm,
      currency: 'MXN',
      valuationMethod: ValuationMethod.marketPriced,
      tracksCash: true,
      createdAt: DateTime.utc(2026, 1, 1),
    );

    test('creates missing assets, validates history, values positions',
        () async {
      await c.read(investmentsProvider.notifier).addAccount(gbm);
      final svc = c.read(importServiceProvider);
      final p = await _preview(c, brokerage, ImportTargetKind.investment, 'gbm');
      expect(svc.missingSymbols(p), {'AMXB', 'VOO *'});
      final res = await svc.commitInvestment(
          preview: p, account: gbm, fileName: 'gbm.csv', fileSha256: _sha(brokerage));
      expect(res.batch.importedCount, 6);
      expect(res.batch.rejectedCount, 0);

      final s = c.read(investmentsProvider).value!;
      final voo = s.customAssets.firstWhere((a) => a.symbol == 'VOO *');
      expect(voo.quantityScale, 1, reason: 'inferred from "0.5"');
      final entries = s.entriesFor('gbm');
      expect(entries.length, 6);
      expect(entries.every((e) => e.source == EntrySource.csvImport), isTrue);
      expect(entries.map((e) => e.externalRef).toSet().length, 6);

      final view = c.read(portfolioProvider).value!;
      final v = view.valuations['gbm']!;
      // cash = 50,000 − 1,815 − 4,510 + 594 + 25.40 − 1,000 = 43,294.40
      expect(v.cash, Money.parse('43294.40', 'MXN'));
      // AMXB: basis 1,815 × 70/100 = 1,270.50; realized = 594 − 544.50 = 49.50
      expect(v.realizedPnl, Money.parse('49.50', 'MXN'));
      expect(v.netContributions, Money.parse('49000', 'MXN'));
      // No manual prices yet → positions unvalued, return unknown (R10).
      expect(v.totalReturn, isNull);
    });

    test('oversell in the file is rejected, not clamped', () async {
      await c.read(investmentsProvider.notifier).addAccount(gbm);
      const csv = 'Fecha,Tipo,Emisora,Títulos,Importe\n'
          '2026-01-02,Depósito,,,1000\n'
          '2026-01-03,Compra,AMXB,10,180\n'
          '2026-01-04,Venta,AMXB,11,220\n';
      final svc = c.read(importServiceProvider);
      final p = await _preview(c, csv, ImportTargetKind.investment, 'gbm');
      final res = await svc.commitInvestment(
          preview: p, account: gbm, fileName: 'x.csv', fileSha256: _sha(csv));
      expect(res.batch.importedCount, 2);
      final rejected = res.batch.records.firstWhere((r) => r.outcome == RecordOutcome.rejected);
      expect(rejected.line, 4);
      expect(rejected.message, contains('supera'));
    });

    test('re-import is blocked by external references; undo works', () async {
      await c.read(investmentsProvider.notifier).addAccount(gbm);
      final svc = c.read(importServiceProvider);
      final p = await _preview(c, brokerage, ImportTargetKind.investment, 'gbm');
      final res = await svc.commitInvestment(
          preview: p, account: gbm, fileName: 'gbm.csv', fileSha256: _sha(brokerage));
      final again = await _preview(c, brokerage, ImportTargetKind.investment, 'gbm');
      expect(again.includedCount, 0);
      expect(await svc.undo(res.batch), isNull);
      expect(c.read(investmentsProvider).value!.entriesFor('gbm'), isEmpty);
    });
  });

  test('quantity normalisation', () {
    expect(normalizeQuantityText('1,5'), '1.5');
    expect(normalizeQuantityText('1,000'), '1000');
    expect(normalizeQuantityText('1.000,25'), '1000.25');
    expect(normalizeQuantityText('0.0005'), '0.0005');
    expect(normalizeQuantityText('-1'), isNull);
    expect(normalizeQuantityText('abc'), isNull);
  });
}
