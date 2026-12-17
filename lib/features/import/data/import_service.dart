import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:isar/isar.dart';

import '../../../core/data/isar_service.dart';
import '../../../core/money/cash_money.dart';
import '../../../core/providers/isar_provider.dart';
import '../../../core/utils/id_gen.dart';
import '../../home/domain/models/transaction.dart';
import '../../home/presentation/providers/home_provider.dart';
import '../../investments/domain/money.dart';
import '../../investments/domain/models/investment_models.dart';
import '../../investments/presentation/providers/investments_providers.dart';
import '../domain/import_engine.dart';
import '../domain/import_models.dart';
import '../domain/value_parsers.dart';

String sha256Of(Uint8List bytes) => sha256.convert(bytes).toString();

enum RecordOutcome { imported, skipped, rejected }

/// One source row as kept in a batch (traceability).
class BatchRecord {
  const BatchRecord({
    required this.line,
    required this.raw,
    required this.kind,
    required this.outcome,
    this.reference,
    this.recordId,
    this.message,
  });

  final int line;
  final Map<String, String> raw;
  final ImportKind kind;
  final RecordOutcome outcome;
  final String? reference;

  /// Transaction id / investment entry id created from the row.
  final String? recordId;
  final String? message;

  Map<String, dynamic> toJson() => {
    'line': line,
    'raw': raw,
    'kind': kind.name,
    'outcome': outcome.name,
    if (reference != null) 'ref': reference,
    if (recordId != null) 'recordId': recordId,
    if (message != null) 'message': message,
  };

  static BatchRecord? fromJson(Object? j) {
    if (j is! Map) return null;
    T byName<T extends Enum>(List<T> values, Object? n, T fallback) =>
        values.firstWhere((v) => v.name == n, orElse: () => fallback);
    final raw = j['raw'];
    return BatchRecord(
      line: j['line'] is int ? j['line'] as int : 0,
      raw: raw is Map
          ? raw.map((k, v) => MapEntry('$k', '$v'))
          : const <String, String>{},
      kind: byName(ImportKind.values, j['kind'], ImportKind.adjustment),
      outcome: byName(
        RecordOutcome.values,
        j['outcome'],
        RecordOutcome.skipped,
      ),
      reference: j['ref'] as String?,
      recordId: j['recordId'] as String?,
      message: j['message'] as String?,
    );
  }
}

class ImportBatch {
  const ImportBatch({
    required this.id,
    required this.createdAt,
    required this.fileName,
    required this.fileSha256,
    required this.formatId,
    required this.target,
    required this.targetAccountId,
    required this.records,
    this.undone = false,
  });

  final String id;
  final DateTime createdAt;
  final String fileName;
  final String fileSha256;
  final String formatId;
  final ImportTargetKind target;
  final String targetAccountId;
  final List<BatchRecord> records;
  final bool undone;

  int get importedCount =>
      records.where((r) => r.outcome == RecordOutcome.imported).length;
  int get rejectedCount =>
      records.where((r) => r.outcome == RecordOutcome.rejected).length;
  int get skippedCount =>
      records.where((r) => r.outcome == RecordOutcome.skipped).length;

  ImportBatch markUndone() => ImportBatch(
    id: id,
    createdAt: createdAt,
    fileName: fileName,
    fileSha256: fileSha256,
    formatId: formatId,
    target: target,
    targetAccountId: targetAccountId,
    records: records,
    undone: true,
  );
}

abstract interface class ImportBatchRepository {
  Future<List<ImportBatch>> loadAll();
  Future<void> put(ImportBatch batch);
}

class MemoryImportBatchRepository implements ImportBatchRepository {
  final batches = <String, ImportBatch>{};
  @override
  Future<List<ImportBatch>> loadAll() async =>
      batches.values.toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  @override
  Future<void> put(ImportBatch b) async => batches[b.id] = b;
}

class IsarImportBatchRepository implements ImportBatchRepository {
  IsarImportBatchRepository(this._isar);
  final Isar _isar;

  @override
  Future<List<ImportBatch>> loadAll() async {
    final rows = await _isar.isarImportBatchs.where().findAll();
    return rows.map(_fromRow).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  @override
  Future<void> put(ImportBatch b) =>
      _isar.writeTxn(() => _isar.isarImportBatchs.putByBatchId(_toRow(b)));

  IsarImportBatch _toRow(ImportBatch b) => IsarImportBatch()
    ..batchId = b.id
    ..createdAt = b.createdAt.toUtc()
    ..fileName = b.fileName
    ..fileSha256 = b.fileSha256
    ..formatId = b.formatId
    ..targetKind = b.target.name
    ..targetAccountId = b.targetAccountId
    ..rowsTotal = b.records.length
    ..rowsImported = b.importedCount
    ..rowsSkipped = b.records.length - b.importedCount
    ..recordsJson = jsonEncode([for (final r in b.records) r.toJson()])
    ..undone = b.undone;

  ImportBatch _fromRow(IsarImportBatch r) {
    List<BatchRecord> records;
    try {
      final list = jsonDecode(r.recordsJson);
      records = list is List
          ? list.map(BatchRecord.fromJson).whereType<BatchRecord>().toList()
          : const [];
    } on FormatException {
      records = const [];
    }
    return ImportBatch(
      id: r.batchId,
      createdAt: r.createdAt.toUtc(),
      fileName: r.fileName,
      fileSha256: r.fileSha256,
      formatId: r.formatId,
      target: r.targetKind == ImportTargetKind.investment.name
          ? ImportTargetKind.investment
          : ImportTargetKind.cash,
      targetAccountId: r.targetAccountId,
      records: records,
      undone: r.undone,
    );
  }
}

class ImportResult {
  const ImportResult({required this.batch, this.warning});
  final ImportBatch batch;
  final String? warning;
}

/// Commits reviewed previews to the ledger. All processing is local: the
/// file never leaves the device and is not stored — only the parsed rows of
/// the batch, for traceability and undo.
class ImportService {
  ImportService(this._ref, this._repo);
  final Ref _ref;
  final ImportBatchRepository _repo;

  Future<List<ImportBatch>> batches() => _repo.loadAll();

  /// Most recent non-undone batch of the same file, if any.
  Future<ImportBatch?> previousImportOf(String sha) async {
    for (final b in await _repo.loadAll()) {
      if (!b.undone && b.fileSha256 == sha) return b;
    }
    return null;
  }

  Future<ImportContext> contextFor(
    ImportTargetKind target,
    String accountId,
  ) async {
    final refs = <String>{};
    for (final b in await _repo.loadAll()) {
      if (b.undone || b.targetAccountId != accountId || b.target != target) {
        continue;
      }
      for (final r in b.records) {
        if (r.outcome == RecordOutcome.imported && r.reference != null) {
          refs.add(r.reference!);
        }
      }
    }
    final prints = <String>{};
    if (target == ImportTargetKind.cash) {
      for (final t in _ref.read(transactionsProvider)) {
        if (t.accountId != accountId) continue;
        final c = toCentsLenient(t.amount);
        prints.add(movementFingerprint(t.date, t.isIncome ? c : -c));
      }
    } else {
      final s = _ref.read(investmentsProvider).valueOrNull;
      for (final e in s?.entriesFor(accountId) ?? const <InvestmentEntry>[]) {
        if (e.externalRef != null) refs.add(e.externalRef!);
        final signed = switch (e.type) {
          InvestmentEntryType.deposit ||
          InvestmentEntryType.sell ||
          InvestmentEntryType.income => e.amount.minor,
          _ => -e.amount.minor,
        };
        prints.add(movementFingerprint(e.timestamp.toLocal(), signed));
      }
    }
    return ImportContext(knownReferences: refs, existingFingerprints: prints);
  }

  List<BatchRecord> _skipped(ImportPreview p, Set<int> imported) => [
    for (final r in p.records)
      if (!imported.contains(r.index))
        BatchRecord(
          line: r.line,
          raw: r.raw,
          kind: r.kind,
          outcome: r.hasErrors ? RecordOutcome.rejected : RecordOutcome.skipped,
          reference: r.reference,
          message: r.issues.isEmpty
              ? (r.duplicate != DuplicateStatus.none
                    ? 'Duplicado'
                    : 'Excluido por el usuario')
              : r.issues.map((i) => i.message).join(' · '),
        ),
  ];

  /// Imports the included rows of [preview] into a Cartera account as
  /// income/expense transactions, atomically.
  Future<ImportResult> commitCash({
    required ImportPreview preview,
    required String accountId,
    required String incomeCategoryId,
    required String expenseCategoryId,
    required String fileName,
    required String fileSha256,
  }) async {
    final included = preview.included.toList()
      ..sort((a, b) => a.date!.compareTo(b.date!));
    final txs = <Transaction>[];
    final records = <BatchRecord>[];
    for (final r in included) {
      final minor = r.amountMinor!;
      final income = minor > 0;
      final t = Transaction(
        id: generateId(),
        merchant: r.description,
        amount: fromCents(minor.abs()),
        type: income ? TransactionType.income : TransactionType.expense,
        category: income ? incomeCategoryId : expenseCategoryId,
        date: r.date!,
        accountId: accountId,
        note: cleanText('Importado de $fileName · línea ${r.line}'),
        tags: const ['importado'],
      );
      txs.add(t);
      records.add(
        BatchRecord(
          line: r.line,
          raw: r.raw,
          kind: r.kind,
          outcome: RecordOutcome.imported,
          reference: r.reference,
          recordId: t.id,
        ),
      );
    }
    await _ref.read(transactionsProvider.notifier).addMany(txs);
    final batch = ImportBatch(
      id: generateId(),
      createdAt: DateTime.now().toUtc(),
      fileName: fileName,
      fileSha256: fileSha256,
      formatId: preview.format.id,
      target: ImportTargetKind.cash,
      targetAccountId: accountId,
      records: [
        ...records,
        ..._skipped(preview, included.map((r) => r.index).toSet()),
      ]..sort((a, b) => a.line.compareTo(b.line)),
    );
    await _repo.put(batch);
    return ImportResult(batch: batch);
  }

  /// Symbols in [preview] that are traded but not in the asset catalogue.
  Set<String> missingSymbols(ImportPreview preview) {
    final s = _ref.read(investmentsProvider).valueOrNull;
    final known = {
      for (final a in [...Assets.builtIn, ...?s?.customAssets])
        a.symbol.toUpperCase(),
    };
    return {
      for (final r in preview.included)
        if ((r.kind == ImportKind.purchase || r.kind == ImportKind.sale) &&
            r.symbol != null &&
            !known.contains(r.symbol!.toUpperCase()))
          r.symbol!.toUpperCase(),
    };
  }

  /// Imports into an investment account, entry by entry, in date order. Each
  /// entry is validated against the account history (oversells etc. are
  /// rejected and reported, never clamped). Missing tickers are created as
  /// custom assets when [createMissingAssets] is true.
  Future<ImportResult> commitInvestment({
    required ImportPreview preview,
    required InvestmentAccount account,
    required String fileName,
    required String fileSha256,
    bool createMissingAssets = true,
  }) async {
    final notifier = _ref.read(investmentsProvider.notifier);
    String? warning;

    final missing = missingSymbols(preview);
    if (missing.isNotEmpty && createMissingAssets) {
      for (final symbol in missing) {
        final quantities = preview.included
            .where((r) => r.symbol?.toUpperCase() == symbol)
            .map((r) => r.quantityText ?? '');
        final scale = maxDecimals(quantities);
        final err = await notifier.putCustomAsset(
          Asset(
            id: '$kCustomAssetPrefix${generateId()}',
            symbol: symbol,
            name: symbol,
            assetClass: AssetClass.stock,
            quantityScale: scale,
            venue: AssetVenue.other,
          ),
        );
        if (err != null) warning = 'No se pudo crear $symbol: $err';
      }
    }
    Asset? assetFor(String? symbol) {
      if (symbol == null) return null;
      final s = _ref.read(investmentsProvider).valueOrNull;
      for (final a in [...Assets.builtIn, ...?s?.customAssets]) {
        if (a.symbol.toUpperCase() == symbol.toUpperCase()) return a;
      }
      return null;
    }

    final cur = account.currency;
    final included = preview.included.toList()
      ..sort((a, b) => a.date!.compareTo(b.date!));
    final records = <BatchRecord>[];
    for (final r in included) {
      BatchRecord done({String? id, String? error}) => BatchRecord(
        line: r.line,
        raw: r.raw,
        kind: r.kind,
        outcome: error == null
            ? RecordOutcome.imported
            : RecordOutcome.rejected,
        reference: r.reference,
        recordId: id,
        message: error,
      );
      final effect = importableAs(
        r.kind,
        ImportTargetKind.investment,
        r.amountMinor!,
      ).effect;
      final type = switch (effect) {
        LedgerEffect.invDeposit => InvestmentEntryType.deposit,
        LedgerEffect.invWithdrawal => InvestmentEntryType.withdrawal,
        LedgerEffect.invBuy => InvestmentEntryType.buy,
        LedgerEffect.invSell => InvestmentEntryType.sell,
        LedgerEffect.invIncome => InvestmentEntryType.income,
        LedgerEffect.invFee => InvestmentEntryType.fee,
        _ => null,
      };
      if (type == null) {
        records.add(done(error: 'Tipo no válido para inversiones'));
        continue;
      }
      Asset? asset;
      Quantity? quantity;
      if (type == InvestmentEntryType.buy || type == InvestmentEntryType.sell) {
        asset = assetFor(r.symbol);
        if (asset == null) {
          records.add(done(error: 'El activo ${r.symbol} no existe'));
          continue;
        }
        final qText = normalizeQuantityText(r.quantityText ?? '');
        try {
          if (qText == null) throw const FormatException();
          quantity = Quantity.parse(qText, asset.quantityScale);
        } on FormatException {
          records.add(
            done(
              error:
                  'Títulos inválidos para ${asset.symbol} '
                  '(máx. ${asset.quantityScale} decimales): "${r.quantityText}"',
            ),
          );
          continue;
        }
      }
      final entry = InvestmentEntry(
        id: generateId(),
        accountId: account.id,
        type: type,
        timestamp: r.date!.toUtc(),
        amount: Money(r.amountMinor!.abs(), cur),
        assetId: asset?.id,
        quantity: quantity,
        fee: r.feeMinor == null || r.feeMinor == 0 || quantity == null
            ? null
            : Money(r.feeMinor!, cur),
        source: EntrySource.csvImport,
        note: cleanText('Importado de $fileName · línea ${r.line}'),
        externalRef: r.reference ?? 'csv:$fileSha256:${r.line}',
      );
      final err = await notifier.addEntry(entry);
      records.add(done(id: err == null ? entry.id : null, error: err));
    }

    final batch = ImportBatch(
      id: generateId(),
      createdAt: DateTime.now().toUtc(),
      fileName: fileName,
      fileSha256: fileSha256,
      formatId: preview.format.id,
      target: ImportTargetKind.investment,
      targetAccountId: account.id,
      records: [
        ...records,
        ..._skipped(preview, included.map((r) => r.index).toSet()),
      ]..sort((a, b) => a.line.compareTo(b.line)),
    );
    await _repo.put(batch);
    return ImportResult(batch: batch, warning: warning);
  }

  /// Removes what [batch] created. Cash: atomic. Investments: newest first;
  /// entries that later history depends on are kept and reported.
  /// Returns a user-facing problem, or null when fully undone.
  Future<String?> undo(ImportBatch batch) async {
    if (batch.undone) return null;
    final ids = {
      for (final r in batch.records)
        if (r.outcome == RecordOutcome.imported && r.recordId != null)
          r.recordId!,
    };
    if (batch.target == ImportTargetKind.cash) {
      await _ref.read(transactionsProvider.notifier).deleteMany(ids);
      await _repo.put(batch.markUndone());
      return null;
    }
    final notifier = _ref.read(investmentsProvider.notifier);
    final entries =
        (_ref.read(investmentsProvider).valueOrNull?.entries ?? const [])
            .where((e) => ids.contains(e.id))
            .toList()
          ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    final failures = <String>[];
    for (final e in entries) {
      final err = await notifier.deleteEntry(e);
      if (err != null) failures.add(err);
    }
    if (failures.isNotEmpty) {
      return 'No se pudieron deshacer ${failures.length} movimientos: '
          '${failures.first}';
    }
    await _repo.put(batch.markUndone());
    return null;
  }
}

/// Quantity text → plain decimal ("1,5" → "1.5", "1,000" → "1000").
String? normalizeQuantityText(String raw) {
  var s = raw.trim().replaceAll(' ', '');
  if (s.isEmpty) return null;
  final commas = ','.allMatches(s).length, dots = '.'.allMatches(s).length;
  if (commas > 0 && dots > 0) {
    s = s.lastIndexOf(',') > s.lastIndexOf('.')
        ? s.replaceAll('.', '').replaceAll(',', '.')
        : s.replaceAll(',', '');
  } else if (commas == 1) {
    final after = s.length - s.indexOf(',') - 1;
    s = after == 3 ? s.replaceAll(',', '') : s.replaceAll(',', '.');
  } else if (commas > 1) {
    s = s.replaceAll(',', '');
  }
  return RegExp(r'^\d+(\.\d+)?$').hasMatch(s) ? s : null;
}

final importBatchRepositoryProvider = Provider<ImportBatchRepository>(
  (ref) => IsarImportBatchRepository(ref.watch(isarProvider)),
);

final importServiceProvider = Provider<ImportService>(
  (ref) => ImportService(ref, ref.watch(importBatchRepositoryProvider)),
);

final importBatchesProvider = FutureProvider.autoDispose<List<ImportBatch>>(
  (ref) => ref.watch(importServiceProvider).batches(),
);
