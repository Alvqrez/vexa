import 'package:isar/isar.dart';
part 'isar_import_batch.g.dart';

/// One confirmed CSV import. Keeps every original row (as parsed text) with
/// its outcome and the id of the record it produced, so each imported
/// movement is traceable to its source line and a batch can be undone.
/// New collection — existing data is untouched.
@collection
class IsarImportBatch {
  Id id = Isar.autoIncrement;

  @Index(unique: true)
  late String batchId;
  late DateTime createdAt; // UTC
  late String fileName;
  late String fileSha256; // detects re-importing the same file
  late String formatId;
  late String targetKind; // "cash" | "investment"
  late String targetAccountId;
  late int rowsTotal;
  late int rowsImported;
  late int rowsSkipped;

  /// JSON array: [{row, raw:{col:value}, kind, outcome, ref, fingerprint,
  /// recordId}] — never sent anywhere; local only.
  late String recordsJson;
  bool undone = false;
}
