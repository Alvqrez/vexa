import 'package:isar/isar.dart';
part 'isar_investment_account.g.dart';

/// Persistence row for `InvestmentAccount` (features/investments).
/// Added in schema v2 — a NEW collection, so existing data is untouched.
@collection
class IsarInvestmentAccount {
  Id id = Isar.autoIncrement;

  @Index(unique: true)
  late String accountId;
  late String name;
  late String institutionStr; // InvestmentInstitution.name
  late String currency; // ISO-4217
  late String valuationStr; // ValuationMethod.name
  late bool tracksCash;
  late DateTime createdAt; // UTC
  late bool archived;
}
