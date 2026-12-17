import 'package:isar/isar.dart';
part 'isar_account.g.dart';

@collection
class IsarAccount {
  Id id = Isar.autoIncrement;

  @Index(unique: true)
  late String accountId;
  late String name;
  late double balance;

  /// Source of truth since money migration v1 (integer cents). Null only on
  /// rows written by older app versions; see core/data/money_migration.dart.
  int? balanceCents;
  late int colorValue; // Color.toARGB32()
  late String iconStr; // AccountIcon.name
}
