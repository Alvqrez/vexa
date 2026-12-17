import 'csv_parser.dart';
import 'import_formats.dart';
import 'import_models.dart';

/// "Same day, same amount, same direction" key used to flag possible
/// duplicates when a row has no reference.
String movementFingerprint(DateTime date, int signedMinor) {
  final d =
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
  return '$d|$signedMinor';
}

/// Existing data the preview is checked against.
class ImportContext {
  const ImportContext({
    this.knownReferences = const {},
    this.existingFingerprints = const {},
  });

  /// References already imported (previous batches / investment entries).
  final Set<String> knownReferences;

  /// [movementFingerprint]s of movements already in the target account.
  final Set<String> existingFingerprints;
}

class ImportPreview {
  const ImportPreview({
    required this.records,
    required this.target,
    required this.format,
  });

  final List<ImportRecord> records;
  final ImportTargetKind target;
  final ImportFormat format;

  Iterable<ImportRecord> get included => records.where((r) => r.include);

  int get includedCount => included.length;
  int get errorCount => records.where((r) => r.hasErrors).length;
  int get duplicateCount =>
      records.where((r) => r.duplicate != DuplicateStatus.none).length;
  int get summaryCount =>
      records.where((r) => r.kind == ImportKind.summary).length;
  int get notImportableCount => records
      .where(
        (r) =>
            !r.hasErrors &&
            r.kind != ImportKind.summary &&
            importableAs(r.kind, target, r.amountMinor ?? 0).effect == null,
      )
      .length;

  /// Σ of included inflows / outflows (minor units).
  int get inflowMinor => included
      .map((r) => r.amountMinor ?? 0)
      .where((v) => v > 0)
      .fold(0, (a, b) => a + b);
  int get outflowMinor => included
      .map((r) => r.amountMinor ?? 0)
      .where((v) => v < 0)
      .fold(0, (a, b) => a + b);

  /// Net change the import makes to a cash account's balance.
  int get netMinor => inflowMinor + outflowMinor;

  /// Count of rows per kind (all rows).
  Map<ImportKind, int> get kindCounts {
    final out = <ImportKind, int>{};
    for (final r in records) {
      out[r.kind] = (out[r.kind] ?? 0) + 1;
    }
    return out;
  }

  ImportPreview withRecords(List<ImportRecord> records) =>
      ImportPreview(records: records, target: target, format: format);
}

/// Builds the preview: interprets every row, validates it for [target],
/// flags duplicates and decides the default inclusion. Pure.
ImportPreview buildPreview({
  required CsvTable table,
  required ImportFormat format,
  required ColumnMapping mapping,
  required ImportTargetKind target,
  int scale = 2,
  ImportContext context = const ImportContext(),
}) {
  final records = <ImportRecord>[];
  for (var i = 0; i < table.rows.length; i++) {
    final raw = table.rowAsMap(i);
    final r = format.interpret(raw, mapping, scale);
    records.add(
      ImportRecord(
        index: i,
        line: table.lineOf[i],
        raw: raw,
        date: r.date,
        amountMinor: r.amountMinor,
        kind: r.kind,
        kindGuessed: r.kindGuessed,
        description: r.description,
        reference: r.reference,
        symbol: r.symbol,
        quantityText: r.quantityText,
        feeMinor: r.feeMinor,
        issues: r.issues,
      ),
    );
  }
  return revalidate(
    ImportPreview(records: records, target: target, format: format),
    context: context,
    resetInclusion: true,
  );
}

/// Recomputes target validity, duplicates and (optionally) inclusion after
/// the user changes kinds or the target.
ImportPreview revalidate(
  ImportPreview p, {
  ImportContext context = const ImportContext(),
  bool resetInclusion = false,
}) {
  final seenRefs = <String>{};
  final out = <ImportRecord>[];
  for (final r in p.records) {
    final baseIssues = r.issues
        .where((i) => !i.message.startsWith(_targetPrefix))
        .toList();
    var dup = DuplicateStatus.none;
    if (r.kind != ImportKind.summary) {
      if (r.reference != null) {
        if (context.knownReferences.contains(r.reference)) {
          dup = DuplicateStatus.previousImport;
        } else if (!seenRefs.add(r.reference!)) {
          dup = DuplicateStatus.inFile;
        }
      }
      if (dup == DuplicateStatus.none &&
          r.date != null &&
          r.amountMinor != null &&
          context.existingFingerprints.contains(
            movementFingerprint(r.date!, r.amountMinor!),
          )) {
        dup = DuplicateStatus.possibleExisting;
      }
    }
    final eff = importableAs(r.kind, p.target, r.amountMinor ?? 0);
    final issues = [
      ...baseIssues,
      if (eff.effect == null && r.kind != ImportKind.summary)
        ImportIssue(IssueSeverity.warning, '$_targetPrefix${eff.reason}'),
      if (r.amountMinor == 0 && !r.hasErrors && r.kind != ImportKind.summary)
        const ImportIssue(
          IssueSeverity.warning,
          '${_targetPrefix}Monto en cero',
        ),
    ];
    final defaultInclude =
        eff.effect != null &&
        !baseIssues.any((i) => i.isError) &&
        dup == DuplicateStatus.none &&
        (r.amountMinor ?? 0) != 0;
    final canInclude =
        eff.effect != null &&
        !baseIssues.any((i) => i.isError) &&
        dup != DuplicateStatus.inFile &&
        dup != DuplicateStatus.previousImport &&
        (r.amountMinor ?? 0) != 0;
    out.add(
      r.copyWith(
        issues: issues,
        duplicate: dup,
        include: resetInclusion ? defaultInclude : (r.include && canInclude),
      ),
    );
  }
  return p.withRecords(out);
}

/// Whether the user may include [r] (used by the review UI's toggle).
bool canInclude(ImportRecord r, ImportTargetKind target) =>
    !r.hasErrors &&
    r.duplicate != DuplicateStatus.inFile &&
    r.duplicate != DuplicateStatus.previousImport &&
    (r.amountMinor ?? 0) != 0 &&
    importableAs(r.kind, target, r.amountMinor ?? 0).effect != null;

/// Changes the kind of one record (direction-aware) and revalidates.
ImportPreview changeKind(
  ImportPreview p,
  int index,
  ImportKind kind, {
  ImportContext context = const ImportContext(),
}) {
  final records = [
    for (final r in p.records)
      if (r.index == index)
        r.copyWith(
          kind: kind,
          kindGuessed: false,
          amountMinor: applyDirection(kind, r.amountMinor),
          include: true,
        )
      else
        r,
  ];
  return revalidate(p.withRecords(records), context: context);
}

/// Changes every record of kind [from] to [to].
ImportPreview changeAllKinds(
  ImportPreview p,
  ImportKind from,
  ImportKind to, {
  ImportContext context = const ImportContext(),
}) {
  final records = [
    for (final r in p.records)
      if (r.kind == from)
        r.copyWith(
          kind: to,
          kindGuessed: false,
          amountMinor: applyDirection(to, r.amountMinor),
          include: true,
        )
      else
        r,
  ];
  return revalidate(p.withRecords(records), context: context);
}

ImportPreview setIncluded(ImportPreview p, int index, bool include) =>
    p.withRecords([
      for (final r in p.records)
        if (r.index == index)
          r.copyWith(include: include && canInclude(r, p.target))
        else
          r,
    ]);

const _targetPrefix = '· ';
