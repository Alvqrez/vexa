import 'package:isar/isar.dart';
part 'isar_subscription.g.dart';

@collection
class IsarSubscription {
  Id id = Isar.autoIncrement;

  @Index(unique: true)
  late String subscriptionId;
  late String name;
  late double amount;

  /// Source of truth since money migration v1 (integer cents).
  int? amountCents;
  late DateTime nextBillingDate;
  late String categoryStr; // TransactionCategory.name
  late int iconCodePoint;
  late int colorValue;
  late String frequencyStr; // SubscriptionFrequency.name
  late bool isActive;
  String? note;
  String? accountId;
}
