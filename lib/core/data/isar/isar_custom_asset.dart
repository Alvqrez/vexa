import 'package:isar/isar.dart';
part 'isar_custom_asset.g.dart';

/// User-defined instrument (e.g. a BMV/SIC ticker held at GBM).
/// Added in money-v1 era as a NEW collection — existing data is untouched.
@collection
class IsarCustomAsset {
  Id id = Isar.autoIncrement;

  @Index(unique: true)
  late String assetId; // "custom:<uuid>"
  late String symbol; // upper-case ticker
  late String name;
  late String assetClassStr; // AssetClass.name
  late int quantityScale;
  String? venueStr; // AssetVenue.name
  late DateTime createdAt; // UTC
}
