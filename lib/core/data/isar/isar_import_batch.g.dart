// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'isar_import_batch.dart';

// **************************************************************************
// IsarCollectionGenerator
// **************************************************************************

// coverage:ignore-file
// ignore_for_file: duplicate_ignore, non_constant_identifier_names, constant_identifier_names, invalid_use_of_protected_member, unnecessary_cast, prefer_const_constructors, lines_longer_than_80_chars, require_trailing_commas, inference_failure_on_function_invocation, unnecessary_parenthesis, unnecessary_raw_strings, unnecessary_null_checks, join_return_with_assignment, prefer_final_locals, avoid_js_rounded_ints, avoid_positional_boolean_parameters, always_specify_types

extension GetIsarImportBatchCollection on Isar {
  IsarCollection<IsarImportBatch> get isarImportBatchs => this.collection();
}

const IsarImportBatchSchema = CollectionSchema(
  name: r'IsarImportBatch',
  id: -3321896596777133685,
  properties: {
    r'batchId': PropertySchema(
      id: 0,
      name: r'batchId',
      type: IsarType.string,
    ),
    r'createdAt': PropertySchema(
      id: 1,
      name: r'createdAt',
      type: IsarType.dateTime,
    ),
    r'fileName': PropertySchema(
      id: 2,
      name: r'fileName',
      type: IsarType.string,
    ),
    r'fileSha256': PropertySchema(
      id: 3,
      name: r'fileSha256',
      type: IsarType.string,
    ),
    r'formatId': PropertySchema(
      id: 4,
      name: r'formatId',
      type: IsarType.string,
    ),
    r'recordsJson': PropertySchema(
      id: 5,
      name: r'recordsJson',
      type: IsarType.string,
    ),
    r'rowsImported': PropertySchema(
      id: 6,
      name: r'rowsImported',
      type: IsarType.long,
    ),
    r'rowsSkipped': PropertySchema(
      id: 7,
      name: r'rowsSkipped',
      type: IsarType.long,
    ),
    r'rowsTotal': PropertySchema(
      id: 8,
      name: r'rowsTotal',
      type: IsarType.long,
    ),
    r'targetAccountId': PropertySchema(
      id: 9,
      name: r'targetAccountId',
      type: IsarType.string,
    ),
    r'targetKind': PropertySchema(
      id: 10,
      name: r'targetKind',
      type: IsarType.string,
    ),
    r'undone': PropertySchema(
      id: 11,
      name: r'undone',
      type: IsarType.bool,
    )
  },
  estimateSize: _isarImportBatchEstimateSize,
  serialize: _isarImportBatchSerialize,
  deserialize: _isarImportBatchDeserialize,
  deserializeProp: _isarImportBatchDeserializeProp,
  idName: r'id',
  indexes: {
    r'batchId': IndexSchema(
      id: -5468368523860846432,
      name: r'batchId',
      unique: true,
      replace: false,
      properties: [
        IndexPropertySchema(
          name: r'batchId',
          type: IndexType.hash,
          caseSensitive: true,
        )
      ],
    )
  },
  links: {},
  embeddedSchemas: {},
  getId: _isarImportBatchGetId,
  getLinks: _isarImportBatchGetLinks,
  attach: _isarImportBatchAttach,
  version: '3.1.0+1',
);

int _isarImportBatchEstimateSize(
  IsarImportBatch object,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  var bytesCount = offsets.last;
  bytesCount += 3 + object.batchId.length * 3;
  bytesCount += 3 + object.fileName.length * 3;
  bytesCount += 3 + object.fileSha256.length * 3;
  bytesCount += 3 + object.formatId.length * 3;
  bytesCount += 3 + object.recordsJson.length * 3;
  bytesCount += 3 + object.targetAccountId.length * 3;
  bytesCount += 3 + object.targetKind.length * 3;
  return bytesCount;
}

void _isarImportBatchSerialize(
  IsarImportBatch object,
  IsarWriter writer,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  writer.writeString(offsets[0], object.batchId);
  writer.writeDateTime(offsets[1], object.createdAt);
  writer.writeString(offsets[2], object.fileName);
  writer.writeString(offsets[3], object.fileSha256);
  writer.writeString(offsets[4], object.formatId);
  writer.writeString(offsets[5], object.recordsJson);
  writer.writeLong(offsets[6], object.rowsImported);
  writer.writeLong(offsets[7], object.rowsSkipped);
  writer.writeLong(offsets[8], object.rowsTotal);
  writer.writeString(offsets[9], object.targetAccountId);
  writer.writeString(offsets[10], object.targetKind);
  writer.writeBool(offsets[11], object.undone);
}

IsarImportBatch _isarImportBatchDeserialize(
  Id id,
  IsarReader reader,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  final object = IsarImportBatch();
  object.batchId = reader.readString(offsets[0]);
  object.createdAt = reader.readDateTime(offsets[1]);
  object.fileName = reader.readString(offsets[2]);
  object.fileSha256 = reader.readString(offsets[3]);
  object.formatId = reader.readString(offsets[4]);
  object.id = id;
  object.recordsJson = reader.readString(offsets[5]);
  object.rowsImported = reader.readLong(offsets[6]);
  object.rowsSkipped = reader.readLong(offsets[7]);
  object.rowsTotal = reader.readLong(offsets[8]);
  object.targetAccountId = reader.readString(offsets[9]);
  object.targetKind = reader.readString(offsets[10]);
  object.undone = reader.readBool(offsets[11]);
  return object;
}

P _isarImportBatchDeserializeProp<P>(
  IsarReader reader,
  int propertyId,
  int offset,
  Map<Type, List<int>> allOffsets,
) {
  switch (propertyId) {
    case 0:
      return (reader.readString(offset)) as P;
    case 1:
      return (reader.readDateTime(offset)) as P;
    case 2:
      return (reader.readString(offset)) as P;
    case 3:
      return (reader.readString(offset)) as P;
    case 4:
      return (reader.readString(offset)) as P;
    case 5:
      return (reader.readString(offset)) as P;
    case 6:
      return (reader.readLong(offset)) as P;
    case 7:
      return (reader.readLong(offset)) as P;
    case 8:
      return (reader.readLong(offset)) as P;
    case 9:
      return (reader.readString(offset)) as P;
    case 10:
      return (reader.readString(offset)) as P;
    case 11:
      return (reader.readBool(offset)) as P;
    default:
      throw IsarError('Unknown property with id $propertyId');
  }
}

Id _isarImportBatchGetId(IsarImportBatch object) {
  return object.id;
}

List<IsarLinkBase<dynamic>> _isarImportBatchGetLinks(IsarImportBatch object) {
  return [];
}

void _isarImportBatchAttach(
    IsarCollection<dynamic> col, Id id, IsarImportBatch object) {
  object.id = id;
}

extension IsarImportBatchByIndex on IsarCollection<IsarImportBatch> {
  Future<IsarImportBatch?> getByBatchId(String batchId) {
    return getByIndex(r'batchId', [batchId]);
  }

  IsarImportBatch? getByBatchIdSync(String batchId) {
    return getByIndexSync(r'batchId', [batchId]);
  }

  Future<bool> deleteByBatchId(String batchId) {
    return deleteByIndex(r'batchId', [batchId]);
  }

  bool deleteByBatchIdSync(String batchId) {
    return deleteByIndexSync(r'batchId', [batchId]);
  }

  Future<List<IsarImportBatch?>> getAllByBatchId(List<String> batchIdValues) {
    final values = batchIdValues.map((e) => [e]).toList();
    return getAllByIndex(r'batchId', values);
  }

  List<IsarImportBatch?> getAllByBatchIdSync(List<String> batchIdValues) {
    final values = batchIdValues.map((e) => [e]).toList();
    return getAllByIndexSync(r'batchId', values);
  }

  Future<int> deleteAllByBatchId(List<String> batchIdValues) {
    final values = batchIdValues.map((e) => [e]).toList();
    return deleteAllByIndex(r'batchId', values);
  }

  int deleteAllByBatchIdSync(List<String> batchIdValues) {
    final values = batchIdValues.map((e) => [e]).toList();
    return deleteAllByIndexSync(r'batchId', values);
  }

  Future<Id> putByBatchId(IsarImportBatch object) {
    return putByIndex(r'batchId', object);
  }

  Id putByBatchIdSync(IsarImportBatch object, {bool saveLinks = true}) {
    return putByIndexSync(r'batchId', object, saveLinks: saveLinks);
  }

  Future<List<Id>> putAllByBatchId(List<IsarImportBatch> objects) {
    return putAllByIndex(r'batchId', objects);
  }

  List<Id> putAllByBatchIdSync(List<IsarImportBatch> objects,
      {bool saveLinks = true}) {
    return putAllByIndexSync(r'batchId', objects, saveLinks: saveLinks);
  }
}

extension IsarImportBatchQueryWhereSort
    on QueryBuilder<IsarImportBatch, IsarImportBatch, QWhere> {
  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterWhere> anyId() {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(const IdWhereClause.any());
    });
  }
}

extension IsarImportBatchQueryWhere
    on QueryBuilder<IsarImportBatch, IsarImportBatch, QWhereClause> {
  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterWhereClause> idEqualTo(
      Id id) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IdWhereClause.between(
        lower: id,
        upper: id,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterWhereClause>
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

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterWhereClause>
      idGreaterThan(Id id, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IdWhereClause.greaterThan(lower: id, includeLower: include),
      );
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterWhereClause> idLessThan(
      Id id,
      {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IdWhereClause.lessThan(upper: id, includeUpper: include),
      );
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterWhereClause> idBetween(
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

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterWhereClause>
      batchIdEqualTo(String batchId) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IndexWhereClause.equalTo(
        indexName: r'batchId',
        value: [batchId],
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterWhereClause>
      batchIdNotEqualTo(String batchId) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(IndexWhereClause.between(
              indexName: r'batchId',
              lower: [],
              upper: [batchId],
              includeUpper: false,
            ))
            .addWhereClause(IndexWhereClause.between(
              indexName: r'batchId',
              lower: [batchId],
              includeLower: false,
              upper: [],
            ));
      } else {
        return query
            .addWhereClause(IndexWhereClause.between(
              indexName: r'batchId',
              lower: [batchId],
              includeLower: false,
              upper: [],
            ))
            .addWhereClause(IndexWhereClause.between(
              indexName: r'batchId',
              lower: [],
              upper: [batchId],
              includeUpper: false,
            ));
      }
    });
  }
}

extension IsarImportBatchQueryFilter
    on QueryBuilder<IsarImportBatch, IsarImportBatch, QFilterCondition> {
  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      batchIdEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'batchId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      batchIdGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'batchId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      batchIdLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'batchId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      batchIdBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'batchId',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      batchIdStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'batchId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      batchIdEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'batchId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      batchIdContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'batchId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      batchIdMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'batchId',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      batchIdIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'batchId',
        value: '',
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      batchIdIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'batchId',
        value: '',
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      createdAtEqualTo(DateTime value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'createdAt',
        value: value,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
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

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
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

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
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

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      fileNameEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'fileName',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      fileNameGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'fileName',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      fileNameLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'fileName',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      fileNameBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'fileName',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      fileNameStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'fileName',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      fileNameEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'fileName',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      fileNameContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'fileName',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      fileNameMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'fileName',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      fileNameIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'fileName',
        value: '',
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      fileNameIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'fileName',
        value: '',
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      fileSha256EqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'fileSha256',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      fileSha256GreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'fileSha256',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      fileSha256LessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'fileSha256',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      fileSha256Between(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'fileSha256',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      fileSha256StartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'fileSha256',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      fileSha256EndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'fileSha256',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      fileSha256Contains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'fileSha256',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      fileSha256Matches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'fileSha256',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      fileSha256IsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'fileSha256',
        value: '',
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      fileSha256IsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'fileSha256',
        value: '',
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      formatIdEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'formatId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      formatIdGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'formatId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      formatIdLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'formatId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      formatIdBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'formatId',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      formatIdStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'formatId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      formatIdEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'formatId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      formatIdContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'formatId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      formatIdMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'formatId',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      formatIdIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'formatId',
        value: '',
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      formatIdIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'formatId',
        value: '',
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      idEqualTo(Id value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'id',
        value: value,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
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

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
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

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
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

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      recordsJsonEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'recordsJson',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      recordsJsonGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'recordsJson',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      recordsJsonLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'recordsJson',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      recordsJsonBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'recordsJson',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      recordsJsonStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'recordsJson',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      recordsJsonEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'recordsJson',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      recordsJsonContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'recordsJson',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      recordsJsonMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'recordsJson',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      recordsJsonIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'recordsJson',
        value: '',
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      recordsJsonIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'recordsJson',
        value: '',
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      rowsImportedEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'rowsImported',
        value: value,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      rowsImportedGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'rowsImported',
        value: value,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      rowsImportedLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'rowsImported',
        value: value,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      rowsImportedBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'rowsImported',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      rowsSkippedEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'rowsSkipped',
        value: value,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      rowsSkippedGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'rowsSkipped',
        value: value,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      rowsSkippedLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'rowsSkipped',
        value: value,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      rowsSkippedBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'rowsSkipped',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      rowsTotalEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'rowsTotal',
        value: value,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      rowsTotalGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'rowsTotal',
        value: value,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      rowsTotalLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'rowsTotal',
        value: value,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      rowsTotalBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'rowsTotal',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      targetAccountIdEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'targetAccountId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      targetAccountIdGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'targetAccountId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      targetAccountIdLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'targetAccountId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      targetAccountIdBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'targetAccountId',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      targetAccountIdStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'targetAccountId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      targetAccountIdEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'targetAccountId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      targetAccountIdContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'targetAccountId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      targetAccountIdMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'targetAccountId',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      targetAccountIdIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'targetAccountId',
        value: '',
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      targetAccountIdIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'targetAccountId',
        value: '',
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      targetKindEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'targetKind',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      targetKindGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'targetKind',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      targetKindLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'targetKind',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      targetKindBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'targetKind',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      targetKindStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'targetKind',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      targetKindEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'targetKind',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      targetKindContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'targetKind',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      targetKindMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'targetKind',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      targetKindIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'targetKind',
        value: '',
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      targetKindIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'targetKind',
        value: '',
      ));
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterFilterCondition>
      undoneEqualTo(bool value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'undone',
        value: value,
      ));
    });
  }
}

extension IsarImportBatchQueryObject
    on QueryBuilder<IsarImportBatch, IsarImportBatch, QFilterCondition> {}

extension IsarImportBatchQueryLinks
    on QueryBuilder<IsarImportBatch, IsarImportBatch, QFilterCondition> {}

extension IsarImportBatchQuerySortBy
    on QueryBuilder<IsarImportBatch, IsarImportBatch, QSortBy> {
  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy> sortByBatchId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'batchId', Sort.asc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      sortByBatchIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'batchId', Sort.desc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      sortByCreatedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'createdAt', Sort.asc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      sortByCreatedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'createdAt', Sort.desc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      sortByFileName() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'fileName', Sort.asc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      sortByFileNameDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'fileName', Sort.desc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      sortByFileSha256() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'fileSha256', Sort.asc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      sortByFileSha256Desc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'fileSha256', Sort.desc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      sortByFormatId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'formatId', Sort.asc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      sortByFormatIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'formatId', Sort.desc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      sortByRecordsJson() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'recordsJson', Sort.asc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      sortByRecordsJsonDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'recordsJson', Sort.desc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      sortByRowsImported() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'rowsImported', Sort.asc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      sortByRowsImportedDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'rowsImported', Sort.desc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      sortByRowsSkipped() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'rowsSkipped', Sort.asc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      sortByRowsSkippedDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'rowsSkipped', Sort.desc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      sortByRowsTotal() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'rowsTotal', Sort.asc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      sortByRowsTotalDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'rowsTotal', Sort.desc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      sortByTargetAccountId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'targetAccountId', Sort.asc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      sortByTargetAccountIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'targetAccountId', Sort.desc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      sortByTargetKind() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'targetKind', Sort.asc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      sortByTargetKindDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'targetKind', Sort.desc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy> sortByUndone() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'undone', Sort.asc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      sortByUndoneDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'undone', Sort.desc);
    });
  }
}

extension IsarImportBatchQuerySortThenBy
    on QueryBuilder<IsarImportBatch, IsarImportBatch, QSortThenBy> {
  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy> thenByBatchId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'batchId', Sort.asc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      thenByBatchIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'batchId', Sort.desc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      thenByCreatedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'createdAt', Sort.asc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      thenByCreatedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'createdAt', Sort.desc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      thenByFileName() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'fileName', Sort.asc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      thenByFileNameDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'fileName', Sort.desc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      thenByFileSha256() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'fileSha256', Sort.asc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      thenByFileSha256Desc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'fileSha256', Sort.desc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      thenByFormatId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'formatId', Sort.asc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      thenByFormatIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'formatId', Sort.desc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy> thenById() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'id', Sort.asc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy> thenByIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'id', Sort.desc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      thenByRecordsJson() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'recordsJson', Sort.asc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      thenByRecordsJsonDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'recordsJson', Sort.desc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      thenByRowsImported() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'rowsImported', Sort.asc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      thenByRowsImportedDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'rowsImported', Sort.desc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      thenByRowsSkipped() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'rowsSkipped', Sort.asc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      thenByRowsSkippedDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'rowsSkipped', Sort.desc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      thenByRowsTotal() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'rowsTotal', Sort.asc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      thenByRowsTotalDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'rowsTotal', Sort.desc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      thenByTargetAccountId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'targetAccountId', Sort.asc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      thenByTargetAccountIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'targetAccountId', Sort.desc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      thenByTargetKind() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'targetKind', Sort.asc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      thenByTargetKindDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'targetKind', Sort.desc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy> thenByUndone() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'undone', Sort.asc);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QAfterSortBy>
      thenByUndoneDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'undone', Sort.desc);
    });
  }
}

extension IsarImportBatchQueryWhereDistinct
    on QueryBuilder<IsarImportBatch, IsarImportBatch, QDistinct> {
  QueryBuilder<IsarImportBatch, IsarImportBatch, QDistinct> distinctByBatchId(
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'batchId', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QDistinct>
      distinctByCreatedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'createdAt');
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QDistinct> distinctByFileName(
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'fileName', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QDistinct>
      distinctByFileSha256({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'fileSha256', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QDistinct> distinctByFormatId(
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'formatId', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QDistinct>
      distinctByRecordsJson({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'recordsJson', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QDistinct>
      distinctByRowsImported() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'rowsImported');
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QDistinct>
      distinctByRowsSkipped() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'rowsSkipped');
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QDistinct>
      distinctByRowsTotal() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'rowsTotal');
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QDistinct>
      distinctByTargetAccountId({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'targetAccountId',
          caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QDistinct>
      distinctByTargetKind({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'targetKind', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<IsarImportBatch, IsarImportBatch, QDistinct> distinctByUndone() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'undone');
    });
  }
}

extension IsarImportBatchQueryProperty
    on QueryBuilder<IsarImportBatch, IsarImportBatch, QQueryProperty> {
  QueryBuilder<IsarImportBatch, int, QQueryOperations> idProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'id');
    });
  }

  QueryBuilder<IsarImportBatch, String, QQueryOperations> batchIdProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'batchId');
    });
  }

  QueryBuilder<IsarImportBatch, DateTime, QQueryOperations>
      createdAtProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'createdAt');
    });
  }

  QueryBuilder<IsarImportBatch, String, QQueryOperations> fileNameProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'fileName');
    });
  }

  QueryBuilder<IsarImportBatch, String, QQueryOperations> fileSha256Property() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'fileSha256');
    });
  }

  QueryBuilder<IsarImportBatch, String, QQueryOperations> formatIdProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'formatId');
    });
  }

  QueryBuilder<IsarImportBatch, String, QQueryOperations>
      recordsJsonProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'recordsJson');
    });
  }

  QueryBuilder<IsarImportBatch, int, QQueryOperations> rowsImportedProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'rowsImported');
    });
  }

  QueryBuilder<IsarImportBatch, int, QQueryOperations> rowsSkippedProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'rowsSkipped');
    });
  }

  QueryBuilder<IsarImportBatch, int, QQueryOperations> rowsTotalProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'rowsTotal');
    });
  }

  QueryBuilder<IsarImportBatch, String, QQueryOperations>
      targetAccountIdProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'targetAccountId');
    });
  }

  QueryBuilder<IsarImportBatch, String, QQueryOperations> targetKindProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'targetKind');
    });
  }

  QueryBuilder<IsarImportBatch, bool, QQueryOperations> undoneProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'undone');
    });
  }
}
