// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'isar_investment_entry.dart';

// **************************************************************************
// IsarCollectionGenerator
// **************************************************************************

// coverage:ignore-file
// ignore_for_file: duplicate_ignore, non_constant_identifier_names, constant_identifier_names, invalid_use_of_protected_member, unnecessary_cast, prefer_const_constructors, lines_longer_than_80_chars, require_trailing_commas, inference_failure_on_function_invocation, unnecessary_parenthesis, unnecessary_raw_strings, unnecessary_null_checks, join_return_with_assignment, prefer_final_locals, avoid_js_rounded_ints, avoid_positional_boolean_parameters, always_specify_types

extension GetIsarInvestmentEntryCollection on Isar {
  IsarCollection<IsarInvestmentEntry> get isarInvestmentEntrys =>
      this.collection();
}

const IsarInvestmentEntrySchema = CollectionSchema(
  name: r'IsarInvestmentEntry',
  id: 8262200610853997818,
  properties: {
    r'accountId': PropertySchema(
      id: 0,
      name: r'accountId',
      type: IsarType.string,
    ),
    r'amountMinor': PropertySchema(
      id: 1,
      name: r'amountMinor',
      type: IsarType.long,
    ),
    r'assetId': PropertySchema(
      id: 2,
      name: r'assetId',
      type: IsarType.string,
    ),
    r'createdAt': PropertySchema(
      id: 3,
      name: r'createdAt',
      type: IsarType.dateTime,
    ),
    r'currency': PropertySchema(
      id: 4,
      name: r'currency',
      type: IsarType.string,
    ),
    r'entryId': PropertySchema(
      id: 5,
      name: r'entryId',
      type: IsarType.string,
    ),
    r'externalRef': PropertySchema(
      id: 6,
      name: r'externalRef',
      type: IsarType.string,
    ),
    r'feeMinor': PropertySchema(
      id: 7,
      name: r'feeMinor',
      type: IsarType.long,
    ),
    r'linkedCashAccountId': PropertySchema(
      id: 8,
      name: r'linkedCashAccountId',
      type: IsarType.string,
    ),
    r'note': PropertySchema(
      id: 9,
      name: r'note',
      type: IsarType.string,
    ),
    r'quantityScale': PropertySchema(
      id: 10,
      name: r'quantityScale',
      type: IsarType.long,
    ),
    r'quantityUnits': PropertySchema(
      id: 11,
      name: r'quantityUnits',
      type: IsarType.long,
    ),
    r'sourceStr': PropertySchema(
      id: 12,
      name: r'sourceStr',
      type: IsarType.string,
    ),
    r'timestamp': PropertySchema(
      id: 13,
      name: r'timestamp',
      type: IsarType.dateTime,
    ),
    r'typeStr': PropertySchema(
      id: 14,
      name: r'typeStr',
      type: IsarType.string,
    )
  },
  estimateSize: _isarInvestmentEntryEstimateSize,
  serialize: _isarInvestmentEntrySerialize,
  deserialize: _isarInvestmentEntryDeserialize,
  deserializeProp: _isarInvestmentEntryDeserializeProp,
  idName: r'id',
  indexes: {
    r'entryId': IndexSchema(
      id: 3733379884318738402,
      name: r'entryId',
      unique: true,
      replace: false,
      properties: [
        IndexPropertySchema(
          name: r'entryId',
          type: IndexType.hash,
          caseSensitive: true,
        )
      ],
    ),
    r'accountId': IndexSchema(
      id: -1591555361937770434,
      name: r'accountId',
      unique: false,
      replace: false,
      properties: [
        IndexPropertySchema(
          name: r'accountId',
          type: IndexType.hash,
          caseSensitive: true,
        )
      ],
    ),
    r'externalRef': IndexSchema(
      id: -8143143784576908354,
      name: r'externalRef',
      unique: false,
      replace: false,
      properties: [
        IndexPropertySchema(
          name: r'externalRef',
          type: IndexType.hash,
          caseSensitive: true,
        )
      ],
    )
  },
  links: {},
  embeddedSchemas: {},
  getId: _isarInvestmentEntryGetId,
  getLinks: _isarInvestmentEntryGetLinks,
  attach: _isarInvestmentEntryAttach,
  version: '3.1.0+1',
);

int _isarInvestmentEntryEstimateSize(
  IsarInvestmentEntry object,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  var bytesCount = offsets.last;
  bytesCount += 3 + object.accountId.length * 3;
  {
    final value = object.assetId;
    if (value != null) {
      bytesCount += 3 + value.length * 3;
    }
  }
  bytesCount += 3 + object.currency.length * 3;
  bytesCount += 3 + object.entryId.length * 3;
  {
    final value = object.externalRef;
    if (value != null) {
      bytesCount += 3 + value.length * 3;
    }
  }
  {
    final value = object.linkedCashAccountId;
    if (value != null) {
      bytesCount += 3 + value.length * 3;
    }
  }
  {
    final value = object.note;
    if (value != null) {
      bytesCount += 3 + value.length * 3;
    }
  }
  bytesCount += 3 + object.sourceStr.length * 3;
  bytesCount += 3 + object.typeStr.length * 3;
  return bytesCount;
}

void _isarInvestmentEntrySerialize(
  IsarInvestmentEntry object,
  IsarWriter writer,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  writer.writeString(offsets[0], object.accountId);
  writer.writeLong(offsets[1], object.amountMinor);
  writer.writeString(offsets[2], object.assetId);
  writer.writeDateTime(offsets[3], object.createdAt);
  writer.writeString(offsets[4], object.currency);
  writer.writeString(offsets[5], object.entryId);
  writer.writeString(offsets[6], object.externalRef);
  writer.writeLong(offsets[7], object.feeMinor);
  writer.writeString(offsets[8], object.linkedCashAccountId);
  writer.writeString(offsets[9], object.note);
  writer.writeLong(offsets[10], object.quantityScale);
  writer.writeLong(offsets[11], object.quantityUnits);
  writer.writeString(offsets[12], object.sourceStr);
  writer.writeDateTime(offsets[13], object.timestamp);
  writer.writeString(offsets[14], object.typeStr);
}

IsarInvestmentEntry _isarInvestmentEntryDeserialize(
  Id id,
  IsarReader reader,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  final object = IsarInvestmentEntry();
  object.accountId = reader.readString(offsets[0]);
  object.amountMinor = reader.readLong(offsets[1]);
  object.assetId = reader.readStringOrNull(offsets[2]);
  object.createdAt = reader.readDateTime(offsets[3]);
  object.currency = reader.readString(offsets[4]);
  object.entryId = reader.readString(offsets[5]);
  object.externalRef = reader.readStringOrNull(offsets[6]);
  object.feeMinor = reader.readLongOrNull(offsets[7]);
  object.id = id;
  object.linkedCashAccountId = reader.readStringOrNull(offsets[8]);
  object.note = reader.readStringOrNull(offsets[9]);
  object.quantityScale = reader.readLongOrNull(offsets[10]);
  object.quantityUnits = reader.readLongOrNull(offsets[11]);
  object.sourceStr = reader.readString(offsets[12]);
  object.timestamp = reader.readDateTime(offsets[13]);
  object.typeStr = reader.readString(offsets[14]);
  return object;
}

P _isarInvestmentEntryDeserializeProp<P>(
  IsarReader reader,
  int propertyId,
  int offset,
  Map<Type, List<int>> allOffsets,
) {
  switch (propertyId) {
    case 0:
      return (reader.readString(offset)) as P;
    case 1:
      return (reader.readLong(offset)) as P;
    case 2:
      return (reader.readStringOrNull(offset)) as P;
    case 3:
      return (reader.readDateTime(offset)) as P;
    case 4:
      return (reader.readString(offset)) as P;
    case 5:
      return (reader.readString(offset)) as P;
    case 6:
      return (reader.readStringOrNull(offset)) as P;
    case 7:
      return (reader.readLongOrNull(offset)) as P;
    case 8:
      return (reader.readStringOrNull(offset)) as P;
    case 9:
      return (reader.readStringOrNull(offset)) as P;
    case 10:
      return (reader.readLongOrNull(offset)) as P;
    case 11:
      return (reader.readLongOrNull(offset)) as P;
    case 12:
      return (reader.readString(offset)) as P;
    case 13:
      return (reader.readDateTime(offset)) as P;
    case 14:
      return (reader.readString(offset)) as P;
    default:
      throw IsarError('Unknown property with id $propertyId');
  }
}

Id _isarInvestmentEntryGetId(IsarInvestmentEntry object) {
  return object.id;
}

List<IsarLinkBase<dynamic>> _isarInvestmentEntryGetLinks(
    IsarInvestmentEntry object) {
  return [];
}

void _isarInvestmentEntryAttach(
    IsarCollection<dynamic> col, Id id, IsarInvestmentEntry object) {
  object.id = id;
}

extension IsarInvestmentEntryByIndex on IsarCollection<IsarInvestmentEntry> {
  Future<IsarInvestmentEntry?> getByEntryId(String entryId) {
    return getByIndex(r'entryId', [entryId]);
  }

  IsarInvestmentEntry? getByEntryIdSync(String entryId) {
    return getByIndexSync(r'entryId', [entryId]);
  }

  Future<bool> deleteByEntryId(String entryId) {
    return deleteByIndex(r'entryId', [entryId]);
  }

  bool deleteByEntryIdSync(String entryId) {
    return deleteByIndexSync(r'entryId', [entryId]);
  }

  Future<List<IsarInvestmentEntry?>> getAllByEntryId(
      List<String> entryIdValues) {
    final values = entryIdValues.map((e) => [e]).toList();
    return getAllByIndex(r'entryId', values);
  }

  List<IsarInvestmentEntry?> getAllByEntryIdSync(List<String> entryIdValues) {
    final values = entryIdValues.map((e) => [e]).toList();
    return getAllByIndexSync(r'entryId', values);
  }

  Future<int> deleteAllByEntryId(List<String> entryIdValues) {
    final values = entryIdValues.map((e) => [e]).toList();
    return deleteAllByIndex(r'entryId', values);
  }

  int deleteAllByEntryIdSync(List<String> entryIdValues) {
    final values = entryIdValues.map((e) => [e]).toList();
    return deleteAllByIndexSync(r'entryId', values);
  }

  Future<Id> putByEntryId(IsarInvestmentEntry object) {
    return putByIndex(r'entryId', object);
  }

  Id putByEntryIdSync(IsarInvestmentEntry object, {bool saveLinks = true}) {
    return putByIndexSync(r'entryId', object, saveLinks: saveLinks);
  }

  Future<List<Id>> putAllByEntryId(List<IsarInvestmentEntry> objects) {
    return putAllByIndex(r'entryId', objects);
  }

  List<Id> putAllByEntryIdSync(List<IsarInvestmentEntry> objects,
      {bool saveLinks = true}) {
    return putAllByIndexSync(r'entryId', objects, saveLinks: saveLinks);
  }
}

extension IsarInvestmentEntryQueryWhereSort
    on QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QWhere> {
  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterWhere> anyId() {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(const IdWhereClause.any());
    });
  }
}

extension IsarInvestmentEntryQueryWhere
    on QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QWhereClause> {
  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterWhereClause>
      idEqualTo(Id id) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IdWhereClause.between(
        lower: id,
        upper: id,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterWhereClause>
      idNotEqualTo(Id id) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(
              IdWhereClause.lessThan(upper: id, includeUpper: false),
            )
            .addWhereClause(
              IdWhereClause.greaterThan(lower: id, includeLower: false),
            );
      } else {
        return query
            .addWhereClause(
              IdWhereClause.greaterThan(lower: id, includeLower: false),
            )
            .addWhereClause(
              IdWhereClause.lessThan(upper: id, includeUpper: false),
            );
      }
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterWhereClause>
      idGreaterThan(Id id, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IdWhereClause.greaterThan(lower: id, includeLower: include),
      );
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterWhereClause>
      idLessThan(Id id, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IdWhereClause.lessThan(upper: id, includeUpper: include),
      );
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterWhereClause>
      idBetween(
    Id lowerId,
    Id upperId, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IdWhereClause.between(
        lower: lowerId,
        includeLower: includeLower,
        upper: upperId,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterWhereClause>
      entryIdEqualTo(String entryId) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IndexWhereClause.equalTo(
        indexName: r'entryId',
        value: [entryId],
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterWhereClause>
      entryIdNotEqualTo(String entryId) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(IndexWhereClause.between(
              indexName: r'entryId',
              lower: [],
              upper: [entryId],
              includeUpper: false,
            ))
            .addWhereClause(IndexWhereClause.between(
              indexName: r'entryId',
              lower: [entryId],
              includeLower: false,
              upper: [],
            ));
      } else {
        return query
            .addWhereClause(IndexWhereClause.between(
              indexName: r'entryId',
              lower: [entryId],
              includeLower: false,
              upper: [],
            ))
            .addWhereClause(IndexWhereClause.between(
              indexName: r'entryId',
              lower: [],
              upper: [entryId],
              includeUpper: false,
            ));
      }
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterWhereClause>
      accountIdEqualTo(String accountId) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IndexWhereClause.equalTo(
        indexName: r'accountId',
        value: [accountId],
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterWhereClause>
      accountIdNotEqualTo(String accountId) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(IndexWhereClause.between(
              indexName: r'accountId',
              lower: [],
              upper: [accountId],
              includeUpper: false,
            ))
            .addWhereClause(IndexWhereClause.between(
              indexName: r'accountId',
              lower: [accountId],
              includeLower: false,
              upper: [],
            ));
      } else {
        return query
            .addWhereClause(IndexWhereClause.between(
              indexName: r'accountId',
              lower: [accountId],
              includeLower: false,
              upper: [],
            ))
            .addWhereClause(IndexWhereClause.between(
              indexName: r'accountId',
              lower: [],
              upper: [accountId],
              includeUpper: false,
            ));
      }
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterWhereClause>
      externalRefIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IndexWhereClause.equalTo(
        indexName: r'externalRef',
        value: [null],
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterWhereClause>
      externalRefIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IndexWhereClause.between(
        indexName: r'externalRef',
        lower: [null],
        includeLower: false,
        upper: [],
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterWhereClause>
      externalRefEqualTo(String? externalRef) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IndexWhereClause.equalTo(
        indexName: r'externalRef',
        value: [externalRef],
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterWhereClause>
      externalRefNotEqualTo(String? externalRef) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(IndexWhereClause.between(
              indexName: r'externalRef',
              lower: [],
              upper: [externalRef],
              includeUpper: false,
            ))
            .addWhereClause(IndexWhereClause.between(
              indexName: r'externalRef',
              lower: [externalRef],
              includeLower: false,
              upper: [],
            ));
      } else {
        return query
            .addWhereClause(IndexWhereClause.between(
              indexName: r'externalRef',
              lower: [externalRef],
              includeLower: false,
              upper: [],
            ))
            .addWhereClause(IndexWhereClause.between(
              indexName: r'externalRef',
              lower: [],
              upper: [externalRef],
              includeUpper: false,
            ));
      }
    });
  }
}

extension IsarInvestmentEntryQueryFilter on QueryBuilder<IsarInvestmentEntry,
    IsarInvestmentEntry, QFilterCondition> {
  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      accountIdEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'accountId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      accountIdGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'accountId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      accountIdLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'accountId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      accountIdBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'accountId',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      accountIdStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'accountId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      accountIdEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'accountId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      accountIdContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'accountId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      accountIdMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'accountId',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      accountIdIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'accountId',
        value: '',
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      accountIdIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'accountId',
        value: '',
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      amountMinorEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'amountMinor',
        value: value,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      amountMinorGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'amountMinor',
        value: value,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      amountMinorLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'amountMinor',
        value: value,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      amountMinorBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'amountMinor',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      assetIdIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNull(
        property: r'assetId',
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      assetIdIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNotNull(
        property: r'assetId',
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      assetIdEqualTo(
    String? value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'assetId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      assetIdGreaterThan(
    String? value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'assetId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      assetIdLessThan(
    String? value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'assetId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      assetIdBetween(
    String? lower,
    String? upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'assetId',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      assetIdStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'assetId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      assetIdEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'assetId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      assetIdContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'assetId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      assetIdMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'assetId',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      assetIdIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'assetId',
        value: '',
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      assetIdIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'assetId',
        value: '',
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      createdAtEqualTo(DateTime value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'createdAt',
        value: value,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      createdAtGreaterThan(
    DateTime value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'createdAt',
        value: value,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      createdAtLessThan(
    DateTime value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'createdAt',
        value: value,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      createdAtBetween(
    DateTime lower,
    DateTime upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'createdAt',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      currencyEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'currency',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      currencyGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'currency',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      currencyLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'currency',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      currencyBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'currency',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      currencyStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'currency',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      currencyEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'currency',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      currencyContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'currency',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      currencyMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'currency',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      currencyIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'currency',
        value: '',
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      currencyIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'currency',
        value: '',
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      entryIdEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'entryId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      entryIdGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'entryId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      entryIdLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'entryId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      entryIdBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'entryId',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      entryIdStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'entryId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      entryIdEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'entryId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      entryIdContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'entryId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      entryIdMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'entryId',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      entryIdIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'entryId',
        value: '',
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      entryIdIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'entryId',
        value: '',
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      externalRefIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNull(
        property: r'externalRef',
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      externalRefIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNotNull(
        property: r'externalRef',
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      externalRefEqualTo(
    String? value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'externalRef',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      externalRefGreaterThan(
    String? value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'externalRef',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      externalRefLessThan(
    String? value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'externalRef',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      externalRefBetween(
    String? lower,
    String? upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'externalRef',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      externalRefStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'externalRef',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      externalRefEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'externalRef',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      externalRefContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'externalRef',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      externalRefMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'externalRef',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      externalRefIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'externalRef',
        value: '',
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      externalRefIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'externalRef',
        value: '',
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      feeMinorIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNull(
        property: r'feeMinor',
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      feeMinorIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNotNull(
        property: r'feeMinor',
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      feeMinorEqualTo(int? value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'feeMinor',
        value: value,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      feeMinorGreaterThan(
    int? value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'feeMinor',
        value: value,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      feeMinorLessThan(
    int? value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'feeMinor',
        value: value,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      feeMinorBetween(
    int? lower,
    int? upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'feeMinor',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      idEqualTo(Id value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'id',
        value: value,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      idGreaterThan(
    Id value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'id',
        value: value,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      idLessThan(
    Id value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'id',
        value: value,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      idBetween(
    Id lower,
    Id upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'id',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      linkedCashAccountIdIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNull(
        property: r'linkedCashAccountId',
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      linkedCashAccountIdIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNotNull(
        property: r'linkedCashAccountId',
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      linkedCashAccountIdEqualTo(
    String? value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'linkedCashAccountId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      linkedCashAccountIdGreaterThan(
    String? value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'linkedCashAccountId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      linkedCashAccountIdLessThan(
    String? value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'linkedCashAccountId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      linkedCashAccountIdBetween(
    String? lower,
    String? upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'linkedCashAccountId',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      linkedCashAccountIdStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'linkedCashAccountId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      linkedCashAccountIdEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'linkedCashAccountId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      linkedCashAccountIdContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'linkedCashAccountId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      linkedCashAccountIdMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'linkedCashAccountId',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      linkedCashAccountIdIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'linkedCashAccountId',
        value: '',
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      linkedCashAccountIdIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'linkedCashAccountId',
        value: '',
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      noteIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNull(
        property: r'note',
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      noteIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNotNull(
        property: r'note',
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      noteEqualTo(
    String? value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'note',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      noteGreaterThan(
    String? value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'note',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      noteLessThan(
    String? value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'note',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      noteBetween(
    String? lower,
    String? upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'note',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      noteStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'note',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      noteEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'note',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      noteContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'note',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      noteMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'note',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      noteIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'note',
        value: '',
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      noteIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'note',
        value: '',
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      quantityScaleIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNull(
        property: r'quantityScale',
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      quantityScaleIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNotNull(
        property: r'quantityScale',
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      quantityScaleEqualTo(int? value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'quantityScale',
        value: value,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      quantityScaleGreaterThan(
    int? value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'quantityScale',
        value: value,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      quantityScaleLessThan(
    int? value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'quantityScale',
        value: value,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      quantityScaleBetween(
    int? lower,
    int? upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'quantityScale',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      quantityUnitsIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNull(
        property: r'quantityUnits',
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      quantityUnitsIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNotNull(
        property: r'quantityUnits',
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      quantityUnitsEqualTo(int? value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'quantityUnits',
        value: value,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      quantityUnitsGreaterThan(
    int? value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'quantityUnits',
        value: value,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      quantityUnitsLessThan(
    int? value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'quantityUnits',
        value: value,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      quantityUnitsBetween(
    int? lower,
    int? upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'quantityUnits',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      sourceStrEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'sourceStr',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      sourceStrGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'sourceStr',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      sourceStrLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'sourceStr',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      sourceStrBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'sourceStr',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      sourceStrStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'sourceStr',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      sourceStrEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'sourceStr',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      sourceStrContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'sourceStr',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      sourceStrMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'sourceStr',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      sourceStrIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'sourceStr',
        value: '',
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      sourceStrIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'sourceStr',
        value: '',
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      timestampEqualTo(DateTime value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'timestamp',
        value: value,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      timestampGreaterThan(
    DateTime value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'timestamp',
        value: value,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      timestampLessThan(
    DateTime value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'timestamp',
        value: value,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      timestampBetween(
    DateTime lower,
    DateTime upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'timestamp',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      typeStrEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'typeStr',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      typeStrGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'typeStr',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      typeStrLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'typeStr',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      typeStrBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'typeStr',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      typeStrStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'typeStr',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      typeStrEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'typeStr',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      typeStrContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'typeStr',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      typeStrMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'typeStr',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      typeStrIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'typeStr',
        value: '',
      ));
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterFilterCondition>
      typeStrIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'typeStr',
        value: '',
      ));
    });
  }
}

extension IsarInvestmentEntryQueryObject on QueryBuilder<IsarInvestmentEntry,
    IsarInvestmentEntry, QFilterCondition> {}

extension IsarInvestmentEntryQueryLinks on QueryBuilder<IsarInvestmentEntry,
    IsarInvestmentEntry, QFilterCondition> {}

extension IsarInvestmentEntryQuerySortBy
    on QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QSortBy> {
  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      sortByAccountId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'accountId', Sort.asc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      sortByAccountIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'accountId', Sort.desc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      sortByAmountMinor() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'amountMinor', Sort.asc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      sortByAmountMinorDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'amountMinor', Sort.desc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      sortByAssetId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'assetId', Sort.asc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      sortByAssetIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'assetId', Sort.desc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      sortByCreatedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'createdAt', Sort.asc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      sortByCreatedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'createdAt', Sort.desc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      sortByCurrency() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'currency', Sort.asc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      sortByCurrencyDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'currency', Sort.desc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      sortByEntryId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'entryId', Sort.asc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      sortByEntryIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'entryId', Sort.desc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      sortByExternalRef() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'externalRef', Sort.asc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      sortByExternalRefDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'externalRef', Sort.desc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      sortByFeeMinor() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'feeMinor', Sort.asc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      sortByFeeMinorDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'feeMinor', Sort.desc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      sortByLinkedCashAccountId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'linkedCashAccountId', Sort.asc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      sortByLinkedCashAccountIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'linkedCashAccountId', Sort.desc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      sortByNote() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'note', Sort.asc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      sortByNoteDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'note', Sort.desc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      sortByQuantityScale() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'quantityScale', Sort.asc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      sortByQuantityScaleDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'quantityScale', Sort.desc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      sortByQuantityUnits() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'quantityUnits', Sort.asc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      sortByQuantityUnitsDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'quantityUnits', Sort.desc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      sortBySourceStr() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'sourceStr', Sort.asc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      sortBySourceStrDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'sourceStr', Sort.desc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      sortByTimestamp() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'timestamp', Sort.asc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      sortByTimestampDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'timestamp', Sort.desc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      sortByTypeStr() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'typeStr', Sort.asc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      sortByTypeStrDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'typeStr', Sort.desc);
    });
  }
}

extension IsarInvestmentEntryQuerySortThenBy
    on QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QSortThenBy> {
  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      thenByAccountId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'accountId', Sort.asc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      thenByAccountIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'accountId', Sort.desc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      thenByAmountMinor() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'amountMinor', Sort.asc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      thenByAmountMinorDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'amountMinor', Sort.desc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      thenByAssetId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'assetId', Sort.asc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      thenByAssetIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'assetId', Sort.desc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      thenByCreatedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'createdAt', Sort.asc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      thenByCreatedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'createdAt', Sort.desc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      thenByCurrency() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'currency', Sort.asc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      thenByCurrencyDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'currency', Sort.desc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      thenByEntryId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'entryId', Sort.asc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      thenByEntryIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'entryId', Sort.desc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      thenByExternalRef() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'externalRef', Sort.asc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      thenByExternalRefDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'externalRef', Sort.desc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      thenByFeeMinor() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'feeMinor', Sort.asc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      thenByFeeMinorDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'feeMinor', Sort.desc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      thenById() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'id', Sort.asc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      thenByIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'id', Sort.desc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      thenByLinkedCashAccountId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'linkedCashAccountId', Sort.asc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      thenByLinkedCashAccountIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'linkedCashAccountId', Sort.desc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      thenByNote() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'note', Sort.asc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      thenByNoteDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'note', Sort.desc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      thenByQuantityScale() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'quantityScale', Sort.asc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      thenByQuantityScaleDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'quantityScale', Sort.desc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      thenByQuantityUnits() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'quantityUnits', Sort.asc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      thenByQuantityUnitsDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'quantityUnits', Sort.desc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      thenBySourceStr() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'sourceStr', Sort.asc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      thenBySourceStrDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'sourceStr', Sort.desc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      thenByTimestamp() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'timestamp', Sort.asc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      thenByTimestampDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'timestamp', Sort.desc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      thenByTypeStr() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'typeStr', Sort.asc);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QAfterSortBy>
      thenByTypeStrDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'typeStr', Sort.desc);
    });
  }
}

extension IsarInvestmentEntryQueryWhereDistinct
    on QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QDistinct> {
  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QDistinct>
      distinctByAccountId({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'accountId', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QDistinct>
      distinctByAmountMinor() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'amountMinor');
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QDistinct>
      distinctByAssetId({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'assetId', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QDistinct>
      distinctByCreatedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'createdAt');
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QDistinct>
      distinctByCurrency({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'currency', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QDistinct>
      distinctByEntryId({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'entryId', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QDistinct>
      distinctByExternalRef({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'externalRef', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QDistinct>
      distinctByFeeMinor() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'feeMinor');
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QDistinct>
      distinctByLinkedCashAccountId({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'linkedCashAccountId',
          caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QDistinct>
      distinctByNote({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'note', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QDistinct>
      distinctByQuantityScale() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'quantityScale');
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QDistinct>
      distinctByQuantityUnits() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'quantityUnits');
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QDistinct>
      distinctBySourceStr({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'sourceStr', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QDistinct>
      distinctByTimestamp() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'timestamp');
    });
  }

  QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QDistinct>
      distinctByTypeStr({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'typeStr', caseSensitive: caseSensitive);
    });
  }
}

extension IsarInvestmentEntryQueryProperty
    on QueryBuilder<IsarInvestmentEntry, IsarInvestmentEntry, QQueryProperty> {
  QueryBuilder<IsarInvestmentEntry, int, QQueryOperations> idProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'id');
    });
  }

  QueryBuilder<IsarInvestmentEntry, String, QQueryOperations>
      accountIdProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'accountId');
    });
  }

  QueryBuilder<IsarInvestmentEntry, int, QQueryOperations>
      amountMinorProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'amountMinor');
    });
  }

  QueryBuilder<IsarInvestmentEntry, String?, QQueryOperations>
      assetIdProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'assetId');
    });
  }

  QueryBuilder<IsarInvestmentEntry, DateTime, QQueryOperations>
      createdAtProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'createdAt');
    });
  }

  QueryBuilder<IsarInvestmentEntry, String, QQueryOperations>
      currencyProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'currency');
    });
  }

  QueryBuilder<IsarInvestmentEntry, String, QQueryOperations>
      entryIdProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'entryId');
    });
  }

  QueryBuilder<IsarInvestmentEntry, String?, QQueryOperations>
      externalRefProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'externalRef');
    });
  }

  QueryBuilder<IsarInvestmentEntry, int?, QQueryOperations> feeMinorProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'feeMinor');
    });
  }

  QueryBuilder<IsarInvestmentEntry, String?, QQueryOperations>
      linkedCashAccountIdProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'linkedCashAccountId');
    });
  }

  QueryBuilder<IsarInvestmentEntry, String?, QQueryOperations> noteProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'note');
    });
  }

  QueryBuilder<IsarInvestmentEntry, int?, QQueryOperations>
      quantityScaleProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'quantityScale');
    });
  }

  QueryBuilder<IsarInvestmentEntry, int?, QQueryOperations>
      quantityUnitsProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'quantityUnits');
    });
  }

  QueryBuilder<IsarInvestmentEntry, String, QQueryOperations>
      sourceStrProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'sourceStr');
    });
  }

  QueryBuilder<IsarInvestmentEntry, DateTime, QQueryOperations>
      timestampProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'timestamp');
    });
  }

  QueryBuilder<IsarInvestmentEntry, String, QQueryOperations>
      typeStrProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'typeStr');
    });
  }
}
