import 'package:isar/isar.dart';
part 'isar_price_point.g.dart';

/// Historical market price: price of ONE whole unit of [assetId] in
/// [currency], as integer minor units. [key] = "assetId|currency|epochMs"
/// makes writes idempotent (re-fetching the same candle overwrites it).
@collection
class IsarPricePoint {
  Id id = Isar.autoIncrement;

  @Index(unique: true, replace: true)
  late String key;

  @Index(composite: [CompositeIndex('currency')])
  late String assetId;
  late String currency;
  late DateTime asOf; // UTC
  late int priceMinor;
  late String source; // e.g. "coingecko"
}
