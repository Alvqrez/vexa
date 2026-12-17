import 'package:isar/isar.dart';
part 'isar_budget_item.g.dart';

@collection
class IsarBudgetItem {
  Id id = Isar.autoIncrement;

  @Index(unique: true)
  late String budgetId;
  late String name;
  late int iconCodePoint;
  late int colorValue;
  late double limit;

  /// Source of truth since money migration v1 (integer cents).
  int? limitCents;
  String? categoryStr; // TransactionCategory.name — null for custom
}
