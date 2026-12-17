import 'package:isar/isar.dart';
part 'isar_investment_entry.g.dart';

/// Persistence row for `InvestmentEntry`. Money is stored as integer minor
/// units + currency code (never double) — see features/investments/domain/money.dart.
@collection
class IsarInvestmentEntry {
  Id id = Isar.autoIncrement;

  @Index(unique: true)
  late String entryId;

  @Index()
  late String accountId;

  late String typeStr; // InvestmentEntryType.name
  late DateTime timestamp; // UTC
  late int amountMinor;
  late String currency;
  String? assetId;
  int? quantityUnits;
  int? quantityScale;
  int? feeMinor;
  String? linkedCashAccountId;
  late String sourceStr; // EntrySource.name
  String? note;

  @Index()
  String? externalRef; // provider id, for idempotent imports
  late DateTime createdAt; // UTC, audit
}
