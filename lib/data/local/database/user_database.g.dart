// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'user_database.dart';

// ignore_for_file: type=lint
class Bookshelf extends Table with TableInfo<Bookshelf, BookshelfData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  Bookshelf(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _sourceIdMeta = const VerificationMeta(
    'sourceId',
  );
  late final GeneratedColumn<String> sourceId = GeneratedColumn<String>(
    'source_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _novelIdMeta = const VerificationMeta(
    'novelId',
  );
  late final GeneratedColumn<String> novelId = GeneratedColumn<String>(
    'novel_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _summaryJsonMeta = const VerificationMeta(
    'summaryJson',
  );
  late final GeneratedColumn<String> summaryJson = GeneratedColumn<String>(
    'summary_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _addedAtMeta = const VerificationMeta(
    'addedAt',
  );
  late final GeneratedColumn<int> addedAt = GeneratedColumn<int>(
    'added_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  @override
  List<GeneratedColumn> get $columns => [
    sourceId,
    novelId,
    summaryJson,
    addedAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'bookshelf';
  @override
  VerificationContext validateIntegrity(
    Insertable<BookshelfData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('source_id')) {
      context.handle(
        _sourceIdMeta,
        sourceId.isAcceptableOrUnknown(data['source_id']!, _sourceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceIdMeta);
    }
    if (data.containsKey('novel_id')) {
      context.handle(
        _novelIdMeta,
        novelId.isAcceptableOrUnknown(data['novel_id']!, _novelIdMeta),
      );
    } else if (isInserting) {
      context.missing(_novelIdMeta);
    }
    if (data.containsKey('summary_json')) {
      context.handle(
        _summaryJsonMeta,
        summaryJson.isAcceptableOrUnknown(
          data['summary_json']!,
          _summaryJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_summaryJsonMeta);
    }
    if (data.containsKey('added_at')) {
      context.handle(
        _addedAtMeta,
        addedAt.isAcceptableOrUnknown(data['added_at']!, _addedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_addedAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {sourceId, novelId};
  @override
  BookshelfData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BookshelfData(
      sourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_id'],
      )!,
      novelId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}novel_id'],
      )!,
      summaryJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}summary_json'],
      )!,
      addedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}added_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  Bookshelf createAlias(String alias) {
    return Bookshelf(attachedDatabase, alias);
  }

  @override
  List<String> get customConstraints => const [
    'PRIMARY KEY(source_id, novel_id)',
  ];
  @override
  bool get dontWriteConstraints => true;
}

class BookshelfData extends DataClass implements Insertable<BookshelfData> {
  final String sourceId;
  final String novelId;
  final String summaryJson;
  final int addedAt;
  final int updatedAt;
  const BookshelfData({
    required this.sourceId,
    required this.novelId,
    required this.summaryJson,
    required this.addedAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['source_id'] = Variable<String>(sourceId);
    map['novel_id'] = Variable<String>(novelId);
    map['summary_json'] = Variable<String>(summaryJson);
    map['added_at'] = Variable<int>(addedAt);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  BookshelfCompanion toCompanion(bool nullToAbsent) {
    return BookshelfCompanion(
      sourceId: Value(sourceId),
      novelId: Value(novelId),
      summaryJson: Value(summaryJson),
      addedAt: Value(addedAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory BookshelfData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BookshelfData(
      sourceId: serializer.fromJson<String>(json['source_id']),
      novelId: serializer.fromJson<String>(json['novel_id']),
      summaryJson: serializer.fromJson<String>(json['summary_json']),
      addedAt: serializer.fromJson<int>(json['added_at']),
      updatedAt: serializer.fromJson<int>(json['updated_at']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'source_id': serializer.toJson<String>(sourceId),
      'novel_id': serializer.toJson<String>(novelId),
      'summary_json': serializer.toJson<String>(summaryJson),
      'added_at': serializer.toJson<int>(addedAt),
      'updated_at': serializer.toJson<int>(updatedAt),
    };
  }

  BookshelfData copyWith({
    String? sourceId,
    String? novelId,
    String? summaryJson,
    int? addedAt,
    int? updatedAt,
  }) => BookshelfData(
    sourceId: sourceId ?? this.sourceId,
    novelId: novelId ?? this.novelId,
    summaryJson: summaryJson ?? this.summaryJson,
    addedAt: addedAt ?? this.addedAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  BookshelfData copyWithCompanion(BookshelfCompanion data) {
    return BookshelfData(
      sourceId: data.sourceId.present ? data.sourceId.value : this.sourceId,
      novelId: data.novelId.present ? data.novelId.value : this.novelId,
      summaryJson: data.summaryJson.present
          ? data.summaryJson.value
          : this.summaryJson,
      addedAt: data.addedAt.present ? data.addedAt.value : this.addedAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BookshelfData(')
          ..write('sourceId: $sourceId, ')
          ..write('novelId: $novelId, ')
          ..write('summaryJson: $summaryJson, ')
          ..write('addedAt: $addedAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(sourceId, novelId, summaryJson, addedAt, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BookshelfData &&
          other.sourceId == this.sourceId &&
          other.novelId == this.novelId &&
          other.summaryJson == this.summaryJson &&
          other.addedAt == this.addedAt &&
          other.updatedAt == this.updatedAt);
}

class BookshelfCompanion extends UpdateCompanion<BookshelfData> {
  final Value<String> sourceId;
  final Value<String> novelId;
  final Value<String> summaryJson;
  final Value<int> addedAt;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const BookshelfCompanion({
    this.sourceId = const Value.absent(),
    this.novelId = const Value.absent(),
    this.summaryJson = const Value.absent(),
    this.addedAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BookshelfCompanion.insert({
    required String sourceId,
    required String novelId,
    required String summaryJson,
    required int addedAt,
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : sourceId = Value(sourceId),
       novelId = Value(novelId),
       summaryJson = Value(summaryJson),
       addedAt = Value(addedAt),
       updatedAt = Value(updatedAt);
  static Insertable<BookshelfData> custom({
    Expression<String>? sourceId,
    Expression<String>? novelId,
    Expression<String>? summaryJson,
    Expression<int>? addedAt,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (sourceId != null) 'source_id': sourceId,
      if (novelId != null) 'novel_id': novelId,
      if (summaryJson != null) 'summary_json': summaryJson,
      if (addedAt != null) 'added_at': addedAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BookshelfCompanion copyWith({
    Value<String>? sourceId,
    Value<String>? novelId,
    Value<String>? summaryJson,
    Value<int>? addedAt,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return BookshelfCompanion(
      sourceId: sourceId ?? this.sourceId,
      novelId: novelId ?? this.novelId,
      summaryJson: summaryJson ?? this.summaryJson,
      addedAt: addedAt ?? this.addedAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (sourceId.present) {
      map['source_id'] = Variable<String>(sourceId.value);
    }
    if (novelId.present) {
      map['novel_id'] = Variable<String>(novelId.value);
    }
    if (summaryJson.present) {
      map['summary_json'] = Variable<String>(summaryJson.value);
    }
    if (addedAt.present) {
      map['added_at'] = Variable<int>(addedAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BookshelfCompanion(')
          ..write('sourceId: $sourceId, ')
          ..write('novelId: $novelId, ')
          ..write('summaryJson: $summaryJson, ')
          ..write('addedAt: $addedAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class ProgressSessions extends Table
    with TableInfo<ProgressSessions, ProgressSession> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  ProgressSessions(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _sourceIdMeta = const VerificationMeta(
    'sourceId',
  );
  late final GeneratedColumn<String> sourceId = GeneratedColumn<String>(
    'source_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _novelIdMeta = const VerificationMeta(
    'novelId',
  );
  late final GeneratedColumn<String> novelId = GeneratedColumn<String>(
    'novel_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _generationMeta = const VerificationMeta(
    'generation',
  );
  late final GeneratedColumn<int> generation = GeneratedColumn<int>(
    'generation',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (generation >= 1)',
  );
  static const VerificationMeta _sequenceMeta = const VerificationMeta(
    'sequence',
  );
  late final GeneratedColumn<int> sequence = GeneratedColumn<int>(
    'sequence',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL DEFAULT (-1) CHECK (sequence >= -1)',
    defaultValue: const CustomExpression('-1'),
  );
  static const VerificationMeta _removalGenerationMeta = const VerificationMeta(
    'removalGeneration',
  );
  late final GeneratedColumn<int> removalGeneration = GeneratedColumn<int>(
    'removal_generation',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL DEFAULT 0 CHECK (removal_generation >= 0)',
    defaultValue: const CustomExpression('0'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    sourceId,
    novelId,
    generation,
    sequence,
    removalGeneration,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'progress_sessions';
  @override
  VerificationContext validateIntegrity(
    Insertable<ProgressSession> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('source_id')) {
      context.handle(
        _sourceIdMeta,
        sourceId.isAcceptableOrUnknown(data['source_id']!, _sourceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceIdMeta);
    }
    if (data.containsKey('novel_id')) {
      context.handle(
        _novelIdMeta,
        novelId.isAcceptableOrUnknown(data['novel_id']!, _novelIdMeta),
      );
    } else if (isInserting) {
      context.missing(_novelIdMeta);
    }
    if (data.containsKey('generation')) {
      context.handle(
        _generationMeta,
        generation.isAcceptableOrUnknown(data['generation']!, _generationMeta),
      );
    } else if (isInserting) {
      context.missing(_generationMeta);
    }
    if (data.containsKey('sequence')) {
      context.handle(
        _sequenceMeta,
        sequence.isAcceptableOrUnknown(data['sequence']!, _sequenceMeta),
      );
    }
    if (data.containsKey('removal_generation')) {
      context.handle(
        _removalGenerationMeta,
        removalGeneration.isAcceptableOrUnknown(
          data['removal_generation']!,
          _removalGenerationMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {sourceId, novelId};
  @override
  ProgressSession map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ProgressSession(
      sourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_id'],
      )!,
      novelId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}novel_id'],
      )!,
      generation: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}generation'],
      )!,
      sequence: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sequence'],
      )!,
      removalGeneration: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}removal_generation'],
      )!,
    );
  }

  @override
  ProgressSessions createAlias(String alias) {
    return ProgressSessions(attachedDatabase, alias);
  }

  @override
  List<String> get customConstraints => const [
    'PRIMARY KEY(source_id, novel_id)',
  ];
  @override
  bool get dontWriteConstraints => true;
}

class ProgressSession extends DataClass implements Insertable<ProgressSession> {
  final String sourceId;
  final String novelId;
  final int generation;
  final int sequence;
  final int removalGeneration;
  const ProgressSession({
    required this.sourceId,
    required this.novelId,
    required this.generation,
    required this.sequence,
    required this.removalGeneration,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['source_id'] = Variable<String>(sourceId);
    map['novel_id'] = Variable<String>(novelId);
    map['generation'] = Variable<int>(generation);
    map['sequence'] = Variable<int>(sequence);
    map['removal_generation'] = Variable<int>(removalGeneration);
    return map;
  }

  ProgressSessionsCompanion toCompanion(bool nullToAbsent) {
    return ProgressSessionsCompanion(
      sourceId: Value(sourceId),
      novelId: Value(novelId),
      generation: Value(generation),
      sequence: Value(sequence),
      removalGeneration: Value(removalGeneration),
    );
  }

  factory ProgressSession.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ProgressSession(
      sourceId: serializer.fromJson<String>(json['source_id']),
      novelId: serializer.fromJson<String>(json['novel_id']),
      generation: serializer.fromJson<int>(json['generation']),
      sequence: serializer.fromJson<int>(json['sequence']),
      removalGeneration: serializer.fromJson<int>(json['removal_generation']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'source_id': serializer.toJson<String>(sourceId),
      'novel_id': serializer.toJson<String>(novelId),
      'generation': serializer.toJson<int>(generation),
      'sequence': serializer.toJson<int>(sequence),
      'removal_generation': serializer.toJson<int>(removalGeneration),
    };
  }

  ProgressSession copyWith({
    String? sourceId,
    String? novelId,
    int? generation,
    int? sequence,
    int? removalGeneration,
  }) => ProgressSession(
    sourceId: sourceId ?? this.sourceId,
    novelId: novelId ?? this.novelId,
    generation: generation ?? this.generation,
    sequence: sequence ?? this.sequence,
    removalGeneration: removalGeneration ?? this.removalGeneration,
  );
  ProgressSession copyWithCompanion(ProgressSessionsCompanion data) {
    return ProgressSession(
      sourceId: data.sourceId.present ? data.sourceId.value : this.sourceId,
      novelId: data.novelId.present ? data.novelId.value : this.novelId,
      generation: data.generation.present
          ? data.generation.value
          : this.generation,
      sequence: data.sequence.present ? data.sequence.value : this.sequence,
      removalGeneration: data.removalGeneration.present
          ? data.removalGeneration.value
          : this.removalGeneration,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ProgressSession(')
          ..write('sourceId: $sourceId, ')
          ..write('novelId: $novelId, ')
          ..write('generation: $generation, ')
          ..write('sequence: $sequence, ')
          ..write('removalGeneration: $removalGeneration')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(sourceId, novelId, generation, sequence, removalGeneration);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ProgressSession &&
          other.sourceId == this.sourceId &&
          other.novelId == this.novelId &&
          other.generation == this.generation &&
          other.sequence == this.sequence &&
          other.removalGeneration == this.removalGeneration);
}

class ProgressSessionsCompanion extends UpdateCompanion<ProgressSession> {
  final Value<String> sourceId;
  final Value<String> novelId;
  final Value<int> generation;
  final Value<int> sequence;
  final Value<int> removalGeneration;
  final Value<int> rowid;
  const ProgressSessionsCompanion({
    this.sourceId = const Value.absent(),
    this.novelId = const Value.absent(),
    this.generation = const Value.absent(),
    this.sequence = const Value.absent(),
    this.removalGeneration = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ProgressSessionsCompanion.insert({
    required String sourceId,
    required String novelId,
    required int generation,
    this.sequence = const Value.absent(),
    this.removalGeneration = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : sourceId = Value(sourceId),
       novelId = Value(novelId),
       generation = Value(generation);
  static Insertable<ProgressSession> custom({
    Expression<String>? sourceId,
    Expression<String>? novelId,
    Expression<int>? generation,
    Expression<int>? sequence,
    Expression<int>? removalGeneration,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (sourceId != null) 'source_id': sourceId,
      if (novelId != null) 'novel_id': novelId,
      if (generation != null) 'generation': generation,
      if (sequence != null) 'sequence': sequence,
      if (removalGeneration != null) 'removal_generation': removalGeneration,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ProgressSessionsCompanion copyWith({
    Value<String>? sourceId,
    Value<String>? novelId,
    Value<int>? generation,
    Value<int>? sequence,
    Value<int>? removalGeneration,
    Value<int>? rowid,
  }) {
    return ProgressSessionsCompanion(
      sourceId: sourceId ?? this.sourceId,
      novelId: novelId ?? this.novelId,
      generation: generation ?? this.generation,
      sequence: sequence ?? this.sequence,
      removalGeneration: removalGeneration ?? this.removalGeneration,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (sourceId.present) {
      map['source_id'] = Variable<String>(sourceId.value);
    }
    if (novelId.present) {
      map['novel_id'] = Variable<String>(novelId.value);
    }
    if (generation.present) {
      map['generation'] = Variable<int>(generation.value);
    }
    if (sequence.present) {
      map['sequence'] = Variable<int>(sequence.value);
    }
    if (removalGeneration.present) {
      map['removal_generation'] = Variable<int>(removalGeneration.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ProgressSessionsCompanion(')
          ..write('sourceId: $sourceId, ')
          ..write('novelId: $novelId, ')
          ..write('generation: $generation, ')
          ..write('sequence: $sequence, ')
          ..write('removalGeneration: $removalGeneration, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class ReadingProgress extends Table
    with TableInfo<ReadingProgress, ReadingProgressData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  ReadingProgress(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _sourceIdMeta = const VerificationMeta(
    'sourceId',
  );
  late final GeneratedColumn<String> sourceId = GeneratedColumn<String>(
    'source_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _novelIdMeta = const VerificationMeta(
    'novelId',
  );
  late final GeneratedColumn<String> novelId = GeneratedColumn<String>(
    'novel_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _chapterIdMeta = const VerificationMeta(
    'chapterId',
  );
  late final GeneratedColumn<String> chapterId = GeneratedColumn<String>(
    'chapter_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _summaryJsonMeta = const VerificationMeta(
    'summaryJson',
  );
  late final GeneratedColumn<String> summaryJson = GeneratedColumn<String>(
    'summary_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _chapterOrdinalMeta = const VerificationMeta(
    'chapterOrdinal',
  );
  late final GeneratedColumn<int> chapterOrdinal = GeneratedColumn<int>(
    'chapter_ordinal',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (chapter_ordinal >= 0)',
  );
  static const VerificationMeta _catalogRevisionMeta = const VerificationMeta(
    'catalogRevision',
  );
  late final GeneratedColumn<String> catalogRevision = GeneratedColumn<String>(
    'catalog_revision',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _contentRevisionMeta = const VerificationMeta(
    'contentRevision',
  );
  late final GeneratedColumn<String> contentRevision = GeneratedColumn<String>(
    'content_revision',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _blockKeyMeta = const VerificationMeta(
    'blockKey',
  );
  late final GeneratedColumn<String> blockKey = GeneratedColumn<String>(
    'block_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _blockIndexMeta = const VerificationMeta(
    'blockIndex',
  );
  late final GeneratedColumn<int> blockIndex = GeneratedColumn<int>(
    'block_index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (block_index >= 0)',
  );
  static const VerificationMeta _blockFractionMeta = const VerificationMeta(
    'blockFraction',
  );
  late final GeneratedColumn<double> blockFraction = GeneratedColumn<double>(
    'block_fraction',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
    $customConstraints:
        'NOT NULL CHECK (block_fraction >= 0 AND block_fraction <= 1)',
  );
  static const VerificationMeta _chapterFractionMeta = const VerificationMeta(
    'chapterFraction',
  );
  late final GeneratedColumn<double> chapterFraction = GeneratedColumn<double>(
    'chapter_fraction',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
    $customConstraints:
        'NOT NULL CHECK (chapter_fraction >= 0 AND chapter_fraction <= 1)',
  );
  static const VerificationMeta _bookProgressMeta = const VerificationMeta(
    'bookProgress',
  );
  late final GeneratedColumn<String> bookProgress = GeneratedColumn<String>(
    'book_progress',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  static const VerificationMeta _completedMeta = const VerificationMeta(
    'completed',
  );
  late final GeneratedColumn<int> completed = GeneratedColumn<int>(
    'completed',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (completed IN (0, 1))',
  );
  static const VerificationMeta _pixelOffsetMeta = const VerificationMeta(
    'pixelOffset',
  );
  late final GeneratedColumn<double> pixelOffset = GeneratedColumn<double>(
    'pixel_offset',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    $customConstraints: 'CHECK (pixel_offset >= 0)',
  );
  static const VerificationMeta _layoutKeyMeta = const VerificationMeta(
    'layoutKey',
  );
  late final GeneratedColumn<String> layoutKey = GeneratedColumn<String>(
    'layout_key',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  static const VerificationMeta _positionVersionMeta = const VerificationMeta(
    'positionVersion',
  );
  late final GeneratedColumn<int> positionVersion = GeneratedColumn<int>(
    'position_version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (position_version >= 1)',
  );
  static const VerificationMeta _lastReadAtMeta = const VerificationMeta(
    'lastReadAt',
  );
  late final GeneratedColumn<int> lastReadAt = GeneratedColumn<int>(
    'last_read_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  @override
  List<GeneratedColumn> get $columns => [
    sourceId,
    novelId,
    chapterId,
    summaryJson,
    chapterOrdinal,
    catalogRevision,
    contentRevision,
    blockKey,
    blockIndex,
    blockFraction,
    chapterFraction,
    bookProgress,
    completed,
    pixelOffset,
    layoutKey,
    positionVersion,
    lastReadAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'reading_progress';
  @override
  VerificationContext validateIntegrity(
    Insertable<ReadingProgressData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('source_id')) {
      context.handle(
        _sourceIdMeta,
        sourceId.isAcceptableOrUnknown(data['source_id']!, _sourceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceIdMeta);
    }
    if (data.containsKey('novel_id')) {
      context.handle(
        _novelIdMeta,
        novelId.isAcceptableOrUnknown(data['novel_id']!, _novelIdMeta),
      );
    } else if (isInserting) {
      context.missing(_novelIdMeta);
    }
    if (data.containsKey('chapter_id')) {
      context.handle(
        _chapterIdMeta,
        chapterId.isAcceptableOrUnknown(data['chapter_id']!, _chapterIdMeta),
      );
    } else if (isInserting) {
      context.missing(_chapterIdMeta);
    }
    if (data.containsKey('summary_json')) {
      context.handle(
        _summaryJsonMeta,
        summaryJson.isAcceptableOrUnknown(
          data['summary_json']!,
          _summaryJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_summaryJsonMeta);
    }
    if (data.containsKey('chapter_ordinal')) {
      context.handle(
        _chapterOrdinalMeta,
        chapterOrdinal.isAcceptableOrUnknown(
          data['chapter_ordinal']!,
          _chapterOrdinalMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_chapterOrdinalMeta);
    }
    if (data.containsKey('catalog_revision')) {
      context.handle(
        _catalogRevisionMeta,
        catalogRevision.isAcceptableOrUnknown(
          data['catalog_revision']!,
          _catalogRevisionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_catalogRevisionMeta);
    }
    if (data.containsKey('content_revision')) {
      context.handle(
        _contentRevisionMeta,
        contentRevision.isAcceptableOrUnknown(
          data['content_revision']!,
          _contentRevisionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_contentRevisionMeta);
    }
    if (data.containsKey('block_key')) {
      context.handle(
        _blockKeyMeta,
        blockKey.isAcceptableOrUnknown(data['block_key']!, _blockKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_blockKeyMeta);
    }
    if (data.containsKey('block_index')) {
      context.handle(
        _blockIndexMeta,
        blockIndex.isAcceptableOrUnknown(data['block_index']!, _blockIndexMeta),
      );
    } else if (isInserting) {
      context.missing(_blockIndexMeta);
    }
    if (data.containsKey('block_fraction')) {
      context.handle(
        _blockFractionMeta,
        blockFraction.isAcceptableOrUnknown(
          data['block_fraction']!,
          _blockFractionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_blockFractionMeta);
    }
    if (data.containsKey('chapter_fraction')) {
      context.handle(
        _chapterFractionMeta,
        chapterFraction.isAcceptableOrUnknown(
          data['chapter_fraction']!,
          _chapterFractionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_chapterFractionMeta);
    }
    if (data.containsKey('book_progress')) {
      context.handle(
        _bookProgressMeta,
        bookProgress.isAcceptableOrUnknown(
          data['book_progress']!,
          _bookProgressMeta,
        ),
      );
    }
    if (data.containsKey('completed')) {
      context.handle(
        _completedMeta,
        completed.isAcceptableOrUnknown(data['completed']!, _completedMeta),
      );
    } else if (isInserting) {
      context.missing(_completedMeta);
    }
    if (data.containsKey('pixel_offset')) {
      context.handle(
        _pixelOffsetMeta,
        pixelOffset.isAcceptableOrUnknown(
          data['pixel_offset']!,
          _pixelOffsetMeta,
        ),
      );
    }
    if (data.containsKey('layout_key')) {
      context.handle(
        _layoutKeyMeta,
        layoutKey.isAcceptableOrUnknown(data['layout_key']!, _layoutKeyMeta),
      );
    }
    if (data.containsKey('position_version')) {
      context.handle(
        _positionVersionMeta,
        positionVersion.isAcceptableOrUnknown(
          data['position_version']!,
          _positionVersionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_positionVersionMeta);
    }
    if (data.containsKey('last_read_at')) {
      context.handle(
        _lastReadAtMeta,
        lastReadAt.isAcceptableOrUnknown(
          data['last_read_at']!,
          _lastReadAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_lastReadAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {sourceId, novelId};
  @override
  ReadingProgressData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ReadingProgressData(
      sourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_id'],
      )!,
      novelId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}novel_id'],
      )!,
      chapterId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}chapter_id'],
      )!,
      summaryJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}summary_json'],
      )!,
      chapterOrdinal: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}chapter_ordinal'],
      )!,
      catalogRevision: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}catalog_revision'],
      )!,
      contentRevision: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content_revision'],
      )!,
      blockKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}block_key'],
      )!,
      blockIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}block_index'],
      )!,
      blockFraction: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}block_fraction'],
      )!,
      chapterFraction: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}chapter_fraction'],
      )!,
      bookProgress: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}book_progress'],
      ),
      completed: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}completed'],
      )!,
      pixelOffset: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}pixel_offset'],
      ),
      layoutKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}layout_key'],
      ),
      positionVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position_version'],
      )!,
      lastReadAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_read_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  ReadingProgress createAlias(String alias) {
    return ReadingProgress(attachedDatabase, alias);
  }

  @override
  List<String> get customConstraints => const [
    'CHECK((pixel_offset IS NULL)=(layout_key IS NULL))',
    'PRIMARY KEY(source_id, novel_id)',
  ];
  @override
  bool get dontWriteConstraints => true;
}

class ReadingProgressData extends DataClass
    implements Insertable<ReadingProgressData> {
  final String sourceId;
  final String novelId;
  final String chapterId;
  final String summaryJson;
  final int chapterOrdinal;
  final String catalogRevision;
  final String contentRevision;
  final String blockKey;
  final int blockIndex;
  final double blockFraction;
  final double chapterFraction;
  final String? bookProgress;
  final int completed;
  final double? pixelOffset;
  final String? layoutKey;
  final int positionVersion;
  final int lastReadAt;
  final int updatedAt;
  const ReadingProgressData({
    required this.sourceId,
    required this.novelId,
    required this.chapterId,
    required this.summaryJson,
    required this.chapterOrdinal,
    required this.catalogRevision,
    required this.contentRevision,
    required this.blockKey,
    required this.blockIndex,
    required this.blockFraction,
    required this.chapterFraction,
    this.bookProgress,
    required this.completed,
    this.pixelOffset,
    this.layoutKey,
    required this.positionVersion,
    required this.lastReadAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['source_id'] = Variable<String>(sourceId);
    map['novel_id'] = Variable<String>(novelId);
    map['chapter_id'] = Variable<String>(chapterId);
    map['summary_json'] = Variable<String>(summaryJson);
    map['chapter_ordinal'] = Variable<int>(chapterOrdinal);
    map['catalog_revision'] = Variable<String>(catalogRevision);
    map['content_revision'] = Variable<String>(contentRevision);
    map['block_key'] = Variable<String>(blockKey);
    map['block_index'] = Variable<int>(blockIndex);
    map['block_fraction'] = Variable<double>(blockFraction);
    map['chapter_fraction'] = Variable<double>(chapterFraction);
    if (!nullToAbsent || bookProgress != null) {
      map['book_progress'] = Variable<String>(bookProgress);
    }
    map['completed'] = Variable<int>(completed);
    if (!nullToAbsent || pixelOffset != null) {
      map['pixel_offset'] = Variable<double>(pixelOffset);
    }
    if (!nullToAbsent || layoutKey != null) {
      map['layout_key'] = Variable<String>(layoutKey);
    }
    map['position_version'] = Variable<int>(positionVersion);
    map['last_read_at'] = Variable<int>(lastReadAt);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  ReadingProgressCompanion toCompanion(bool nullToAbsent) {
    return ReadingProgressCompanion(
      sourceId: Value(sourceId),
      novelId: Value(novelId),
      chapterId: Value(chapterId),
      summaryJson: Value(summaryJson),
      chapterOrdinal: Value(chapterOrdinal),
      catalogRevision: Value(catalogRevision),
      contentRevision: Value(contentRevision),
      blockKey: Value(blockKey),
      blockIndex: Value(blockIndex),
      blockFraction: Value(blockFraction),
      chapterFraction: Value(chapterFraction),
      bookProgress: bookProgress == null && nullToAbsent
          ? const Value.absent()
          : Value(bookProgress),
      completed: Value(completed),
      pixelOffset: pixelOffset == null && nullToAbsent
          ? const Value.absent()
          : Value(pixelOffset),
      layoutKey: layoutKey == null && nullToAbsent
          ? const Value.absent()
          : Value(layoutKey),
      positionVersion: Value(positionVersion),
      lastReadAt: Value(lastReadAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory ReadingProgressData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ReadingProgressData(
      sourceId: serializer.fromJson<String>(json['source_id']),
      novelId: serializer.fromJson<String>(json['novel_id']),
      chapterId: serializer.fromJson<String>(json['chapter_id']),
      summaryJson: serializer.fromJson<String>(json['summary_json']),
      chapterOrdinal: serializer.fromJson<int>(json['chapter_ordinal']),
      catalogRevision: serializer.fromJson<String>(json['catalog_revision']),
      contentRevision: serializer.fromJson<String>(json['content_revision']),
      blockKey: serializer.fromJson<String>(json['block_key']),
      blockIndex: serializer.fromJson<int>(json['block_index']),
      blockFraction: serializer.fromJson<double>(json['block_fraction']),
      chapterFraction: serializer.fromJson<double>(json['chapter_fraction']),
      bookProgress: serializer.fromJson<String?>(json['book_progress']),
      completed: serializer.fromJson<int>(json['completed']),
      pixelOffset: serializer.fromJson<double?>(json['pixel_offset']),
      layoutKey: serializer.fromJson<String?>(json['layout_key']),
      positionVersion: serializer.fromJson<int>(json['position_version']),
      lastReadAt: serializer.fromJson<int>(json['last_read_at']),
      updatedAt: serializer.fromJson<int>(json['updated_at']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'source_id': serializer.toJson<String>(sourceId),
      'novel_id': serializer.toJson<String>(novelId),
      'chapter_id': serializer.toJson<String>(chapterId),
      'summary_json': serializer.toJson<String>(summaryJson),
      'chapter_ordinal': serializer.toJson<int>(chapterOrdinal),
      'catalog_revision': serializer.toJson<String>(catalogRevision),
      'content_revision': serializer.toJson<String>(contentRevision),
      'block_key': serializer.toJson<String>(blockKey),
      'block_index': serializer.toJson<int>(blockIndex),
      'block_fraction': serializer.toJson<double>(blockFraction),
      'chapter_fraction': serializer.toJson<double>(chapterFraction),
      'book_progress': serializer.toJson<String?>(bookProgress),
      'completed': serializer.toJson<int>(completed),
      'pixel_offset': serializer.toJson<double?>(pixelOffset),
      'layout_key': serializer.toJson<String?>(layoutKey),
      'position_version': serializer.toJson<int>(positionVersion),
      'last_read_at': serializer.toJson<int>(lastReadAt),
      'updated_at': serializer.toJson<int>(updatedAt),
    };
  }

  ReadingProgressData copyWith({
    String? sourceId,
    String? novelId,
    String? chapterId,
    String? summaryJson,
    int? chapterOrdinal,
    String? catalogRevision,
    String? contentRevision,
    String? blockKey,
    int? blockIndex,
    double? blockFraction,
    double? chapterFraction,
    Value<String?> bookProgress = const Value.absent(),
    int? completed,
    Value<double?> pixelOffset = const Value.absent(),
    Value<String?> layoutKey = const Value.absent(),
    int? positionVersion,
    int? lastReadAt,
    int? updatedAt,
  }) => ReadingProgressData(
    sourceId: sourceId ?? this.sourceId,
    novelId: novelId ?? this.novelId,
    chapterId: chapterId ?? this.chapterId,
    summaryJson: summaryJson ?? this.summaryJson,
    chapterOrdinal: chapterOrdinal ?? this.chapterOrdinal,
    catalogRevision: catalogRevision ?? this.catalogRevision,
    contentRevision: contentRevision ?? this.contentRevision,
    blockKey: blockKey ?? this.blockKey,
    blockIndex: blockIndex ?? this.blockIndex,
    blockFraction: blockFraction ?? this.blockFraction,
    chapterFraction: chapterFraction ?? this.chapterFraction,
    bookProgress: bookProgress.present ? bookProgress.value : this.bookProgress,
    completed: completed ?? this.completed,
    pixelOffset: pixelOffset.present ? pixelOffset.value : this.pixelOffset,
    layoutKey: layoutKey.present ? layoutKey.value : this.layoutKey,
    positionVersion: positionVersion ?? this.positionVersion,
    lastReadAt: lastReadAt ?? this.lastReadAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  ReadingProgressData copyWithCompanion(ReadingProgressCompanion data) {
    return ReadingProgressData(
      sourceId: data.sourceId.present ? data.sourceId.value : this.sourceId,
      novelId: data.novelId.present ? data.novelId.value : this.novelId,
      chapterId: data.chapterId.present ? data.chapterId.value : this.chapterId,
      summaryJson: data.summaryJson.present
          ? data.summaryJson.value
          : this.summaryJson,
      chapterOrdinal: data.chapterOrdinal.present
          ? data.chapterOrdinal.value
          : this.chapterOrdinal,
      catalogRevision: data.catalogRevision.present
          ? data.catalogRevision.value
          : this.catalogRevision,
      contentRevision: data.contentRevision.present
          ? data.contentRevision.value
          : this.contentRevision,
      blockKey: data.blockKey.present ? data.blockKey.value : this.blockKey,
      blockIndex: data.blockIndex.present
          ? data.blockIndex.value
          : this.blockIndex,
      blockFraction: data.blockFraction.present
          ? data.blockFraction.value
          : this.blockFraction,
      chapterFraction: data.chapterFraction.present
          ? data.chapterFraction.value
          : this.chapterFraction,
      bookProgress: data.bookProgress.present
          ? data.bookProgress.value
          : this.bookProgress,
      completed: data.completed.present ? data.completed.value : this.completed,
      pixelOffset: data.pixelOffset.present
          ? data.pixelOffset.value
          : this.pixelOffset,
      layoutKey: data.layoutKey.present ? data.layoutKey.value : this.layoutKey,
      positionVersion: data.positionVersion.present
          ? data.positionVersion.value
          : this.positionVersion,
      lastReadAt: data.lastReadAt.present
          ? data.lastReadAt.value
          : this.lastReadAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ReadingProgressData(')
          ..write('sourceId: $sourceId, ')
          ..write('novelId: $novelId, ')
          ..write('chapterId: $chapterId, ')
          ..write('summaryJson: $summaryJson, ')
          ..write('chapterOrdinal: $chapterOrdinal, ')
          ..write('catalogRevision: $catalogRevision, ')
          ..write('contentRevision: $contentRevision, ')
          ..write('blockKey: $blockKey, ')
          ..write('blockIndex: $blockIndex, ')
          ..write('blockFraction: $blockFraction, ')
          ..write('chapterFraction: $chapterFraction, ')
          ..write('bookProgress: $bookProgress, ')
          ..write('completed: $completed, ')
          ..write('pixelOffset: $pixelOffset, ')
          ..write('layoutKey: $layoutKey, ')
          ..write('positionVersion: $positionVersion, ')
          ..write('lastReadAt: $lastReadAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    sourceId,
    novelId,
    chapterId,
    summaryJson,
    chapterOrdinal,
    catalogRevision,
    contentRevision,
    blockKey,
    blockIndex,
    blockFraction,
    chapterFraction,
    bookProgress,
    completed,
    pixelOffset,
    layoutKey,
    positionVersion,
    lastReadAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ReadingProgressData &&
          other.sourceId == this.sourceId &&
          other.novelId == this.novelId &&
          other.chapterId == this.chapterId &&
          other.summaryJson == this.summaryJson &&
          other.chapterOrdinal == this.chapterOrdinal &&
          other.catalogRevision == this.catalogRevision &&
          other.contentRevision == this.contentRevision &&
          other.blockKey == this.blockKey &&
          other.blockIndex == this.blockIndex &&
          other.blockFraction == this.blockFraction &&
          other.chapterFraction == this.chapterFraction &&
          other.bookProgress == this.bookProgress &&
          other.completed == this.completed &&
          other.pixelOffset == this.pixelOffset &&
          other.layoutKey == this.layoutKey &&
          other.positionVersion == this.positionVersion &&
          other.lastReadAt == this.lastReadAt &&
          other.updatedAt == this.updatedAt);
}

class ReadingProgressCompanion extends UpdateCompanion<ReadingProgressData> {
  final Value<String> sourceId;
  final Value<String> novelId;
  final Value<String> chapterId;
  final Value<String> summaryJson;
  final Value<int> chapterOrdinal;
  final Value<String> catalogRevision;
  final Value<String> contentRevision;
  final Value<String> blockKey;
  final Value<int> blockIndex;
  final Value<double> blockFraction;
  final Value<double> chapterFraction;
  final Value<String?> bookProgress;
  final Value<int> completed;
  final Value<double?> pixelOffset;
  final Value<String?> layoutKey;
  final Value<int> positionVersion;
  final Value<int> lastReadAt;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const ReadingProgressCompanion({
    this.sourceId = const Value.absent(),
    this.novelId = const Value.absent(),
    this.chapterId = const Value.absent(),
    this.summaryJson = const Value.absent(),
    this.chapterOrdinal = const Value.absent(),
    this.catalogRevision = const Value.absent(),
    this.contentRevision = const Value.absent(),
    this.blockKey = const Value.absent(),
    this.blockIndex = const Value.absent(),
    this.blockFraction = const Value.absent(),
    this.chapterFraction = const Value.absent(),
    this.bookProgress = const Value.absent(),
    this.completed = const Value.absent(),
    this.pixelOffset = const Value.absent(),
    this.layoutKey = const Value.absent(),
    this.positionVersion = const Value.absent(),
    this.lastReadAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ReadingProgressCompanion.insert({
    required String sourceId,
    required String novelId,
    required String chapterId,
    required String summaryJson,
    required int chapterOrdinal,
    required String catalogRevision,
    required String contentRevision,
    required String blockKey,
    required int blockIndex,
    required double blockFraction,
    required double chapterFraction,
    this.bookProgress = const Value.absent(),
    required int completed,
    this.pixelOffset = const Value.absent(),
    this.layoutKey = const Value.absent(),
    required int positionVersion,
    required int lastReadAt,
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : sourceId = Value(sourceId),
       novelId = Value(novelId),
       chapterId = Value(chapterId),
       summaryJson = Value(summaryJson),
       chapterOrdinal = Value(chapterOrdinal),
       catalogRevision = Value(catalogRevision),
       contentRevision = Value(contentRevision),
       blockKey = Value(blockKey),
       blockIndex = Value(blockIndex),
       blockFraction = Value(blockFraction),
       chapterFraction = Value(chapterFraction),
       completed = Value(completed),
       positionVersion = Value(positionVersion),
       lastReadAt = Value(lastReadAt),
       updatedAt = Value(updatedAt);
  static Insertable<ReadingProgressData> custom({
    Expression<String>? sourceId,
    Expression<String>? novelId,
    Expression<String>? chapterId,
    Expression<String>? summaryJson,
    Expression<int>? chapterOrdinal,
    Expression<String>? catalogRevision,
    Expression<String>? contentRevision,
    Expression<String>? blockKey,
    Expression<int>? blockIndex,
    Expression<double>? blockFraction,
    Expression<double>? chapterFraction,
    Expression<String>? bookProgress,
    Expression<int>? completed,
    Expression<double>? pixelOffset,
    Expression<String>? layoutKey,
    Expression<int>? positionVersion,
    Expression<int>? lastReadAt,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (sourceId != null) 'source_id': sourceId,
      if (novelId != null) 'novel_id': novelId,
      if (chapterId != null) 'chapter_id': chapterId,
      if (summaryJson != null) 'summary_json': summaryJson,
      if (chapterOrdinal != null) 'chapter_ordinal': chapterOrdinal,
      if (catalogRevision != null) 'catalog_revision': catalogRevision,
      if (contentRevision != null) 'content_revision': contentRevision,
      if (blockKey != null) 'block_key': blockKey,
      if (blockIndex != null) 'block_index': blockIndex,
      if (blockFraction != null) 'block_fraction': blockFraction,
      if (chapterFraction != null) 'chapter_fraction': chapterFraction,
      if (bookProgress != null) 'book_progress': bookProgress,
      if (completed != null) 'completed': completed,
      if (pixelOffset != null) 'pixel_offset': pixelOffset,
      if (layoutKey != null) 'layout_key': layoutKey,
      if (positionVersion != null) 'position_version': positionVersion,
      if (lastReadAt != null) 'last_read_at': lastReadAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ReadingProgressCompanion copyWith({
    Value<String>? sourceId,
    Value<String>? novelId,
    Value<String>? chapterId,
    Value<String>? summaryJson,
    Value<int>? chapterOrdinal,
    Value<String>? catalogRevision,
    Value<String>? contentRevision,
    Value<String>? blockKey,
    Value<int>? blockIndex,
    Value<double>? blockFraction,
    Value<double>? chapterFraction,
    Value<String?>? bookProgress,
    Value<int>? completed,
    Value<double?>? pixelOffset,
    Value<String?>? layoutKey,
    Value<int>? positionVersion,
    Value<int>? lastReadAt,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return ReadingProgressCompanion(
      sourceId: sourceId ?? this.sourceId,
      novelId: novelId ?? this.novelId,
      chapterId: chapterId ?? this.chapterId,
      summaryJson: summaryJson ?? this.summaryJson,
      chapterOrdinal: chapterOrdinal ?? this.chapterOrdinal,
      catalogRevision: catalogRevision ?? this.catalogRevision,
      contentRevision: contentRevision ?? this.contentRevision,
      blockKey: blockKey ?? this.blockKey,
      blockIndex: blockIndex ?? this.blockIndex,
      blockFraction: blockFraction ?? this.blockFraction,
      chapterFraction: chapterFraction ?? this.chapterFraction,
      bookProgress: bookProgress ?? this.bookProgress,
      completed: completed ?? this.completed,
      pixelOffset: pixelOffset ?? this.pixelOffset,
      layoutKey: layoutKey ?? this.layoutKey,
      positionVersion: positionVersion ?? this.positionVersion,
      lastReadAt: lastReadAt ?? this.lastReadAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (sourceId.present) {
      map['source_id'] = Variable<String>(sourceId.value);
    }
    if (novelId.present) {
      map['novel_id'] = Variable<String>(novelId.value);
    }
    if (chapterId.present) {
      map['chapter_id'] = Variable<String>(chapterId.value);
    }
    if (summaryJson.present) {
      map['summary_json'] = Variable<String>(summaryJson.value);
    }
    if (chapterOrdinal.present) {
      map['chapter_ordinal'] = Variable<int>(chapterOrdinal.value);
    }
    if (catalogRevision.present) {
      map['catalog_revision'] = Variable<String>(catalogRevision.value);
    }
    if (contentRevision.present) {
      map['content_revision'] = Variable<String>(contentRevision.value);
    }
    if (blockKey.present) {
      map['block_key'] = Variable<String>(blockKey.value);
    }
    if (blockIndex.present) {
      map['block_index'] = Variable<int>(blockIndex.value);
    }
    if (blockFraction.present) {
      map['block_fraction'] = Variable<double>(blockFraction.value);
    }
    if (chapterFraction.present) {
      map['chapter_fraction'] = Variable<double>(chapterFraction.value);
    }
    if (bookProgress.present) {
      map['book_progress'] = Variable<String>(bookProgress.value);
    }
    if (completed.present) {
      map['completed'] = Variable<int>(completed.value);
    }
    if (pixelOffset.present) {
      map['pixel_offset'] = Variable<double>(pixelOffset.value);
    }
    if (layoutKey.present) {
      map['layout_key'] = Variable<String>(layoutKey.value);
    }
    if (positionVersion.present) {
      map['position_version'] = Variable<int>(positionVersion.value);
    }
    if (lastReadAt.present) {
      map['last_read_at'] = Variable<int>(lastReadAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReadingProgressCompanion(')
          ..write('sourceId: $sourceId, ')
          ..write('novelId: $novelId, ')
          ..write('chapterId: $chapterId, ')
          ..write('summaryJson: $summaryJson, ')
          ..write('chapterOrdinal: $chapterOrdinal, ')
          ..write('catalogRevision: $catalogRevision, ')
          ..write('contentRevision: $contentRevision, ')
          ..write('blockKey: $blockKey, ')
          ..write('blockIndex: $blockIndex, ')
          ..write('blockFraction: $blockFraction, ')
          ..write('chapterFraction: $chapterFraction, ')
          ..write('bookProgress: $bookProgress, ')
          ..write('completed: $completed, ')
          ..write('pixelOffset: $pixelOffset, ')
          ..write('layoutKey: $layoutKey, ')
          ..write('positionVersion: $positionVersion, ')
          ..write('lastReadAt: $lastReadAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class PrefetchChoices extends Table
    with TableInfo<PrefetchChoices, PrefetchChoice> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  PrefetchChoices(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _sourceIdMeta = const VerificationMeta(
    'sourceId',
  );
  late final GeneratedColumn<String> sourceId = GeneratedColumn<String>(
    'source_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _novelIdMeta = const VerificationMeta(
    'novelId',
  );
  late final GeneratedColumn<String> novelId = GeneratedColumn<String>(
    'novel_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _chapterIdMeta = const VerificationMeta(
    'chapterId',
  );
  late final GeneratedColumn<String> chapterId = GeneratedColumn<String>(
    'chapter_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _targetIdMeta = const VerificationMeta(
    'targetId',
  );
  late final GeneratedColumn<String> targetId = GeneratedColumn<String>(
    'target_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  @override
  List<GeneratedColumn> get $columns => [
    sourceId,
    novelId,
    chapterId,
    targetId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'prefetch_choices';
  @override
  VerificationContext validateIntegrity(
    Insertable<PrefetchChoice> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('source_id')) {
      context.handle(
        _sourceIdMeta,
        sourceId.isAcceptableOrUnknown(data['source_id']!, _sourceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceIdMeta);
    }
    if (data.containsKey('novel_id')) {
      context.handle(
        _novelIdMeta,
        novelId.isAcceptableOrUnknown(data['novel_id']!, _novelIdMeta),
      );
    } else if (isInserting) {
      context.missing(_novelIdMeta);
    }
    if (data.containsKey('chapter_id')) {
      context.handle(
        _chapterIdMeta,
        chapterId.isAcceptableOrUnknown(data['chapter_id']!, _chapterIdMeta),
      );
    } else if (isInserting) {
      context.missing(_chapterIdMeta);
    }
    if (data.containsKey('target_id')) {
      context.handle(
        _targetIdMeta,
        targetId.isAcceptableOrUnknown(data['target_id']!, _targetIdMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {sourceId, novelId, chapterId};
  @override
  PrefetchChoice map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PrefetchChoice(
      sourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_id'],
      )!,
      novelId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}novel_id'],
      )!,
      chapterId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}chapter_id'],
      )!,
      targetId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}target_id'],
      ),
    );
  }

  @override
  PrefetchChoices createAlias(String alias) {
    return PrefetchChoices(attachedDatabase, alias);
  }

  @override
  List<String> get customConstraints => const [
    'PRIMARY KEY(source_id, novel_id, chapter_id)',
  ];
  @override
  bool get dontWriteConstraints => true;
}

class PrefetchChoice extends DataClass implements Insertable<PrefetchChoice> {
  final String sourceId;
  final String novelId;
  final String chapterId;
  final String? targetId;
  const PrefetchChoice({
    required this.sourceId,
    required this.novelId,
    required this.chapterId,
    this.targetId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['source_id'] = Variable<String>(sourceId);
    map['novel_id'] = Variable<String>(novelId);
    map['chapter_id'] = Variable<String>(chapterId);
    if (!nullToAbsent || targetId != null) {
      map['target_id'] = Variable<String>(targetId);
    }
    return map;
  }

  PrefetchChoicesCompanion toCompanion(bool nullToAbsent) {
    return PrefetchChoicesCompanion(
      sourceId: Value(sourceId),
      novelId: Value(novelId),
      chapterId: Value(chapterId),
      targetId: targetId == null && nullToAbsent
          ? const Value.absent()
          : Value(targetId),
    );
  }

  factory PrefetchChoice.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PrefetchChoice(
      sourceId: serializer.fromJson<String>(json['source_id']),
      novelId: serializer.fromJson<String>(json['novel_id']),
      chapterId: serializer.fromJson<String>(json['chapter_id']),
      targetId: serializer.fromJson<String?>(json['target_id']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'source_id': serializer.toJson<String>(sourceId),
      'novel_id': serializer.toJson<String>(novelId),
      'chapter_id': serializer.toJson<String>(chapterId),
      'target_id': serializer.toJson<String?>(targetId),
    };
  }

  PrefetchChoice copyWith({
    String? sourceId,
    String? novelId,
    String? chapterId,
    Value<String?> targetId = const Value.absent(),
  }) => PrefetchChoice(
    sourceId: sourceId ?? this.sourceId,
    novelId: novelId ?? this.novelId,
    chapterId: chapterId ?? this.chapterId,
    targetId: targetId.present ? targetId.value : this.targetId,
  );
  PrefetchChoice copyWithCompanion(PrefetchChoicesCompanion data) {
    return PrefetchChoice(
      sourceId: data.sourceId.present ? data.sourceId.value : this.sourceId,
      novelId: data.novelId.present ? data.novelId.value : this.novelId,
      chapterId: data.chapterId.present ? data.chapterId.value : this.chapterId,
      targetId: data.targetId.present ? data.targetId.value : this.targetId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PrefetchChoice(')
          ..write('sourceId: $sourceId, ')
          ..write('novelId: $novelId, ')
          ..write('chapterId: $chapterId, ')
          ..write('targetId: $targetId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(sourceId, novelId, chapterId, targetId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PrefetchChoice &&
          other.sourceId == this.sourceId &&
          other.novelId == this.novelId &&
          other.chapterId == this.chapterId &&
          other.targetId == this.targetId);
}

class PrefetchChoicesCompanion extends UpdateCompanion<PrefetchChoice> {
  final Value<String> sourceId;
  final Value<String> novelId;
  final Value<String> chapterId;
  final Value<String?> targetId;
  final Value<int> rowid;
  const PrefetchChoicesCompanion({
    this.sourceId = const Value.absent(),
    this.novelId = const Value.absent(),
    this.chapterId = const Value.absent(),
    this.targetId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PrefetchChoicesCompanion.insert({
    required String sourceId,
    required String novelId,
    required String chapterId,
    this.targetId = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : sourceId = Value(sourceId),
       novelId = Value(novelId),
       chapterId = Value(chapterId);
  static Insertable<PrefetchChoice> custom({
    Expression<String>? sourceId,
    Expression<String>? novelId,
    Expression<String>? chapterId,
    Expression<String>? targetId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (sourceId != null) 'source_id': sourceId,
      if (novelId != null) 'novel_id': novelId,
      if (chapterId != null) 'chapter_id': chapterId,
      if (targetId != null) 'target_id': targetId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PrefetchChoicesCompanion copyWith({
    Value<String>? sourceId,
    Value<String>? novelId,
    Value<String>? chapterId,
    Value<String?>? targetId,
    Value<int>? rowid,
  }) {
    return PrefetchChoicesCompanion(
      sourceId: sourceId ?? this.sourceId,
      novelId: novelId ?? this.novelId,
      chapterId: chapterId ?? this.chapterId,
      targetId: targetId ?? this.targetId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (sourceId.present) {
      map['source_id'] = Variable<String>(sourceId.value);
    }
    if (novelId.present) {
      map['novel_id'] = Variable<String>(novelId.value);
    }
    if (chapterId.present) {
      map['chapter_id'] = Variable<String>(chapterId.value);
    }
    if (targetId.present) {
      map['target_id'] = Variable<String>(targetId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PrefetchChoicesCompanion(')
          ..write('sourceId: $sourceId, ')
          ..write('novelId: $novelId, ')
          ..write('chapterId: $chapterId, ')
          ..write('targetId: $targetId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class PrefetchSettings extends Table
    with TableInfo<PrefetchSettings, PrefetchSetting> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  PrefetchSettings(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL PRIMARY KEY CHECK (id = 1)',
  );
  static const VerificationMeta _currentEnabledMeta = const VerificationMeta(
    'currentEnabled',
  );
  late final GeneratedColumn<int> currentEnabled = GeneratedColumn<int>(
    'current_enabled',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _nextEnabledMeta = const VerificationMeta(
    'nextEnabled',
  );
  late final GeneratedColumn<int> nextEnabled = GeneratedColumn<int>(
    'next_enabled',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _autoNoticePendingMeta = const VerificationMeta(
    'autoNoticePending',
  );
  late final GeneratedColumn<int> autoNoticePending = GeneratedColumn<int>(
    'auto_notice_pending',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints:
        'NOT NULL DEFAULT 0 CHECK (auto_notice_pending IN (0, 1))',
    defaultValue: const CustomExpression('0'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    currentEnabled,
    nextEnabled,
    autoNoticePending,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'prefetch_settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<PrefetchSetting> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('current_enabled')) {
      context.handle(
        _currentEnabledMeta,
        currentEnabled.isAcceptableOrUnknown(
          data['current_enabled']!,
          _currentEnabledMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_currentEnabledMeta);
    }
    if (data.containsKey('next_enabled')) {
      context.handle(
        _nextEnabledMeta,
        nextEnabled.isAcceptableOrUnknown(
          data['next_enabled']!,
          _nextEnabledMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_nextEnabledMeta);
    }
    if (data.containsKey('auto_notice_pending')) {
      context.handle(
        _autoNoticePendingMeta,
        autoNoticePending.isAcceptableOrUnknown(
          data['auto_notice_pending']!,
          _autoNoticePendingMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PrefetchSetting map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PrefetchSetting(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      currentEnabled: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}current_enabled'],
      )!,
      nextEnabled: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}next_enabled'],
      )!,
      autoNoticePending: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}auto_notice_pending'],
      )!,
    );
  }

  @override
  PrefetchSettings createAlias(String alias) {
    return PrefetchSettings(attachedDatabase, alias);
  }

  @override
  bool get dontWriteConstraints => true;
}

class PrefetchSetting extends DataClass implements Insertable<PrefetchSetting> {
  final int id;
  final int currentEnabled;
  final int nextEnabled;
  final int autoNoticePending;
  const PrefetchSetting({
    required this.id,
    required this.currentEnabled,
    required this.nextEnabled,
    required this.autoNoticePending,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['current_enabled'] = Variable<int>(currentEnabled);
    map['next_enabled'] = Variable<int>(nextEnabled);
    map['auto_notice_pending'] = Variable<int>(autoNoticePending);
    return map;
  }

  PrefetchSettingsCompanion toCompanion(bool nullToAbsent) {
    return PrefetchSettingsCompanion(
      id: Value(id),
      currentEnabled: Value(currentEnabled),
      nextEnabled: Value(nextEnabled),
      autoNoticePending: Value(autoNoticePending),
    );
  }

  factory PrefetchSetting.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PrefetchSetting(
      id: serializer.fromJson<int>(json['id']),
      currentEnabled: serializer.fromJson<int>(json['current_enabled']),
      nextEnabled: serializer.fromJson<int>(json['next_enabled']),
      autoNoticePending: serializer.fromJson<int>(json['auto_notice_pending']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'current_enabled': serializer.toJson<int>(currentEnabled),
      'next_enabled': serializer.toJson<int>(nextEnabled),
      'auto_notice_pending': serializer.toJson<int>(autoNoticePending),
    };
  }

  PrefetchSetting copyWith({
    int? id,
    int? currentEnabled,
    int? nextEnabled,
    int? autoNoticePending,
  }) => PrefetchSetting(
    id: id ?? this.id,
    currentEnabled: currentEnabled ?? this.currentEnabled,
    nextEnabled: nextEnabled ?? this.nextEnabled,
    autoNoticePending: autoNoticePending ?? this.autoNoticePending,
  );
  PrefetchSetting copyWithCompanion(PrefetchSettingsCompanion data) {
    return PrefetchSetting(
      id: data.id.present ? data.id.value : this.id,
      currentEnabled: data.currentEnabled.present
          ? data.currentEnabled.value
          : this.currentEnabled,
      nextEnabled: data.nextEnabled.present
          ? data.nextEnabled.value
          : this.nextEnabled,
      autoNoticePending: data.autoNoticePending.present
          ? data.autoNoticePending.value
          : this.autoNoticePending,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PrefetchSetting(')
          ..write('id: $id, ')
          ..write('currentEnabled: $currentEnabled, ')
          ..write('nextEnabled: $nextEnabled, ')
          ..write('autoNoticePending: $autoNoticePending')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, currentEnabled, nextEnabled, autoNoticePending);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PrefetchSetting &&
          other.id == this.id &&
          other.currentEnabled == this.currentEnabled &&
          other.nextEnabled == this.nextEnabled &&
          other.autoNoticePending == this.autoNoticePending);
}

class PrefetchSettingsCompanion extends UpdateCompanion<PrefetchSetting> {
  final Value<int> id;
  final Value<int> currentEnabled;
  final Value<int> nextEnabled;
  final Value<int> autoNoticePending;
  const PrefetchSettingsCompanion({
    this.id = const Value.absent(),
    this.currentEnabled = const Value.absent(),
    this.nextEnabled = const Value.absent(),
    this.autoNoticePending = const Value.absent(),
  });
  PrefetchSettingsCompanion.insert({
    this.id = const Value.absent(),
    required int currentEnabled,
    required int nextEnabled,
    this.autoNoticePending = const Value.absent(),
  }) : currentEnabled = Value(currentEnabled),
       nextEnabled = Value(nextEnabled);
  static Insertable<PrefetchSetting> custom({
    Expression<int>? id,
    Expression<int>? currentEnabled,
    Expression<int>? nextEnabled,
    Expression<int>? autoNoticePending,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (currentEnabled != null) 'current_enabled': currentEnabled,
      if (nextEnabled != null) 'next_enabled': nextEnabled,
      if (autoNoticePending != null) 'auto_notice_pending': autoNoticePending,
    });
  }

  PrefetchSettingsCompanion copyWith({
    Value<int>? id,
    Value<int>? currentEnabled,
    Value<int>? nextEnabled,
    Value<int>? autoNoticePending,
  }) {
    return PrefetchSettingsCompanion(
      id: id ?? this.id,
      currentEnabled: currentEnabled ?? this.currentEnabled,
      nextEnabled: nextEnabled ?? this.nextEnabled,
      autoNoticePending: autoNoticePending ?? this.autoNoticePending,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (currentEnabled.present) {
      map['current_enabled'] = Variable<int>(currentEnabled.value);
    }
    if (nextEnabled.present) {
      map['next_enabled'] = Variable<int>(nextEnabled.value);
    }
    if (autoNoticePending.present) {
      map['auto_notice_pending'] = Variable<int>(autoNoticePending.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PrefetchSettingsCompanion(')
          ..write('id: $id, ')
          ..write('currentEnabled: $currentEnabled, ')
          ..write('nextEnabled: $nextEnabled, ')
          ..write('autoNoticePending: $autoNoticePending')
          ..write(')'))
        .toString();
  }
}

class LocalBooks extends Table with TableInfo<LocalBooks, LocalBook> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  LocalBooks(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _digestMeta = const VerificationMeta('digest');
  late final GeneratedColumn<String> digest = GeneratedColumn<String>(
    'digest',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL PRIMARY KEY CHECK (length(digest) = 64)',
  );
  static const VerificationMeta _formatMeta = const VerificationMeta('format');
  late final GeneratedColumn<String> format = GeneratedColumn<String>(
    'format',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (format IN (\'txt\', \'epub\'))',
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _importedAtMeta = const VerificationMeta(
    'importedAt',
  );
  late final GeneratedColumn<int> importedAt = GeneratedColumn<int>(
    'imported_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _manifestHashMeta = const VerificationMeta(
    'manifestHash',
  );
  late final GeneratedColumn<String> manifestHash = GeneratedColumn<String>(
    'manifest_hash',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (length(manifest_hash) = 64)',
  );
  static const VerificationMeta _activeBundleMeta = const VerificationMeta(
    'activeBundle',
  );
  late final GeneratedColumn<String> activeBundle = GeneratedColumn<String>(
    'active_bundle',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  static const VerificationMeta _parserVersionMeta = const VerificationMeta(
    'parserVersion',
  );
  late final GeneratedColumn<int> parserVersion = GeneratedColumn<int>(
    'parser_version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL DEFAULT 1',
    defaultValue: const CustomExpression('1'),
  );
  static const VerificationMeta _maintenanceMeta = const VerificationMeta(
    'maintenance',
  );
  late final GeneratedColumn<int> maintenance = GeneratedColumn<int>(
    'maintenance',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL DEFAULT 0 CHECK (maintenance IN (0, 1))',
    defaultValue: const CustomExpression('0'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    digest,
    format,
    title,
    importedAt,
    manifestHash,
    activeBundle,
    parserVersion,
    maintenance,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_books';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalBook> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('digest')) {
      context.handle(
        _digestMeta,
        digest.isAcceptableOrUnknown(data['digest']!, _digestMeta),
      );
    } else if (isInserting) {
      context.missing(_digestMeta);
    }
    if (data.containsKey('format')) {
      context.handle(
        _formatMeta,
        format.isAcceptableOrUnknown(data['format']!, _formatMeta),
      );
    } else if (isInserting) {
      context.missing(_formatMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('imported_at')) {
      context.handle(
        _importedAtMeta,
        importedAt.isAcceptableOrUnknown(data['imported_at']!, _importedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_importedAtMeta);
    }
    if (data.containsKey('manifest_hash')) {
      context.handle(
        _manifestHashMeta,
        manifestHash.isAcceptableOrUnknown(
          data['manifest_hash']!,
          _manifestHashMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_manifestHashMeta);
    }
    if (data.containsKey('active_bundle')) {
      context.handle(
        _activeBundleMeta,
        activeBundle.isAcceptableOrUnknown(
          data['active_bundle']!,
          _activeBundleMeta,
        ),
      );
    }
    if (data.containsKey('parser_version')) {
      context.handle(
        _parserVersionMeta,
        parserVersion.isAcceptableOrUnknown(
          data['parser_version']!,
          _parserVersionMeta,
        ),
      );
    }
    if (data.containsKey('maintenance')) {
      context.handle(
        _maintenanceMeta,
        maintenance.isAcceptableOrUnknown(
          data['maintenance']!,
          _maintenanceMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {digest};
  @override
  LocalBook map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalBook(
      digest: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}digest'],
      )!,
      format: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}format'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      importedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}imported_at'],
      )!,
      manifestHash: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}manifest_hash'],
      )!,
      activeBundle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}active_bundle'],
      ),
      parserVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}parser_version'],
      )!,
      maintenance: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}maintenance'],
      )!,
    );
  }

  @override
  LocalBooks createAlias(String alias) {
    return LocalBooks(attachedDatabase, alias);
  }

  @override
  bool get dontWriteConstraints => true;
}

class LocalBook extends DataClass implements Insertable<LocalBook> {
  final String digest;
  final String format;
  final String title;
  final int importedAt;
  final String manifestHash;
  final String? activeBundle;
  final int parserVersion;
  final int maintenance;
  const LocalBook({
    required this.digest,
    required this.format,
    required this.title,
    required this.importedAt,
    required this.manifestHash,
    this.activeBundle,
    required this.parserVersion,
    required this.maintenance,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['digest'] = Variable<String>(digest);
    map['format'] = Variable<String>(format);
    map['title'] = Variable<String>(title);
    map['imported_at'] = Variable<int>(importedAt);
    map['manifest_hash'] = Variable<String>(manifestHash);
    if (!nullToAbsent || activeBundle != null) {
      map['active_bundle'] = Variable<String>(activeBundle);
    }
    map['parser_version'] = Variable<int>(parserVersion);
    map['maintenance'] = Variable<int>(maintenance);
    return map;
  }

  LocalBooksCompanion toCompanion(bool nullToAbsent) {
    return LocalBooksCompanion(
      digest: Value(digest),
      format: Value(format),
      title: Value(title),
      importedAt: Value(importedAt),
      manifestHash: Value(manifestHash),
      activeBundle: activeBundle == null && nullToAbsent
          ? const Value.absent()
          : Value(activeBundle),
      parserVersion: Value(parserVersion),
      maintenance: Value(maintenance),
    );
  }

  factory LocalBook.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalBook(
      digest: serializer.fromJson<String>(json['digest']),
      format: serializer.fromJson<String>(json['format']),
      title: serializer.fromJson<String>(json['title']),
      importedAt: serializer.fromJson<int>(json['imported_at']),
      manifestHash: serializer.fromJson<String>(json['manifest_hash']),
      activeBundle: serializer.fromJson<String?>(json['active_bundle']),
      parserVersion: serializer.fromJson<int>(json['parser_version']),
      maintenance: serializer.fromJson<int>(json['maintenance']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'digest': serializer.toJson<String>(digest),
      'format': serializer.toJson<String>(format),
      'title': serializer.toJson<String>(title),
      'imported_at': serializer.toJson<int>(importedAt),
      'manifest_hash': serializer.toJson<String>(manifestHash),
      'active_bundle': serializer.toJson<String?>(activeBundle),
      'parser_version': serializer.toJson<int>(parserVersion),
      'maintenance': serializer.toJson<int>(maintenance),
    };
  }

  LocalBook copyWith({
    String? digest,
    String? format,
    String? title,
    int? importedAt,
    String? manifestHash,
    Value<String?> activeBundle = const Value.absent(),
    int? parserVersion,
    int? maintenance,
  }) => LocalBook(
    digest: digest ?? this.digest,
    format: format ?? this.format,
    title: title ?? this.title,
    importedAt: importedAt ?? this.importedAt,
    manifestHash: manifestHash ?? this.manifestHash,
    activeBundle: activeBundle.present ? activeBundle.value : this.activeBundle,
    parserVersion: parserVersion ?? this.parserVersion,
    maintenance: maintenance ?? this.maintenance,
  );
  LocalBook copyWithCompanion(LocalBooksCompanion data) {
    return LocalBook(
      digest: data.digest.present ? data.digest.value : this.digest,
      format: data.format.present ? data.format.value : this.format,
      title: data.title.present ? data.title.value : this.title,
      importedAt: data.importedAt.present
          ? data.importedAt.value
          : this.importedAt,
      manifestHash: data.manifestHash.present
          ? data.manifestHash.value
          : this.manifestHash,
      activeBundle: data.activeBundle.present
          ? data.activeBundle.value
          : this.activeBundle,
      parserVersion: data.parserVersion.present
          ? data.parserVersion.value
          : this.parserVersion,
      maintenance: data.maintenance.present
          ? data.maintenance.value
          : this.maintenance,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalBook(')
          ..write('digest: $digest, ')
          ..write('format: $format, ')
          ..write('title: $title, ')
          ..write('importedAt: $importedAt, ')
          ..write('manifestHash: $manifestHash, ')
          ..write('activeBundle: $activeBundle, ')
          ..write('parserVersion: $parserVersion, ')
          ..write('maintenance: $maintenance')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    digest,
    format,
    title,
    importedAt,
    manifestHash,
    activeBundle,
    parserVersion,
    maintenance,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalBook &&
          other.digest == this.digest &&
          other.format == this.format &&
          other.title == this.title &&
          other.importedAt == this.importedAt &&
          other.manifestHash == this.manifestHash &&
          other.activeBundle == this.activeBundle &&
          other.parserVersion == this.parserVersion &&
          other.maintenance == this.maintenance);
}

class LocalBooksCompanion extends UpdateCompanion<LocalBook> {
  final Value<String> digest;
  final Value<String> format;
  final Value<String> title;
  final Value<int> importedAt;
  final Value<String> manifestHash;
  final Value<String?> activeBundle;
  final Value<int> parserVersion;
  final Value<int> maintenance;
  final Value<int> rowid;
  const LocalBooksCompanion({
    this.digest = const Value.absent(),
    this.format = const Value.absent(),
    this.title = const Value.absent(),
    this.importedAt = const Value.absent(),
    this.manifestHash = const Value.absent(),
    this.activeBundle = const Value.absent(),
    this.parserVersion = const Value.absent(),
    this.maintenance = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalBooksCompanion.insert({
    required String digest,
    required String format,
    required String title,
    required int importedAt,
    required String manifestHash,
    this.activeBundle = const Value.absent(),
    this.parserVersion = const Value.absent(),
    this.maintenance = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : digest = Value(digest),
       format = Value(format),
       title = Value(title),
       importedAt = Value(importedAt),
       manifestHash = Value(manifestHash);
  static Insertable<LocalBook> custom({
    Expression<String>? digest,
    Expression<String>? format,
    Expression<String>? title,
    Expression<int>? importedAt,
    Expression<String>? manifestHash,
    Expression<String>? activeBundle,
    Expression<int>? parserVersion,
    Expression<int>? maintenance,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (digest != null) 'digest': digest,
      if (format != null) 'format': format,
      if (title != null) 'title': title,
      if (importedAt != null) 'imported_at': importedAt,
      if (manifestHash != null) 'manifest_hash': manifestHash,
      if (activeBundle != null) 'active_bundle': activeBundle,
      if (parserVersion != null) 'parser_version': parserVersion,
      if (maintenance != null) 'maintenance': maintenance,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalBooksCompanion copyWith({
    Value<String>? digest,
    Value<String>? format,
    Value<String>? title,
    Value<int>? importedAt,
    Value<String>? manifestHash,
    Value<String?>? activeBundle,
    Value<int>? parserVersion,
    Value<int>? maintenance,
    Value<int>? rowid,
  }) {
    return LocalBooksCompanion(
      digest: digest ?? this.digest,
      format: format ?? this.format,
      title: title ?? this.title,
      importedAt: importedAt ?? this.importedAt,
      manifestHash: manifestHash ?? this.manifestHash,
      activeBundle: activeBundle ?? this.activeBundle,
      parserVersion: parserVersion ?? this.parserVersion,
      maintenance: maintenance ?? this.maintenance,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (digest.present) {
      map['digest'] = Variable<String>(digest.value);
    }
    if (format.present) {
      map['format'] = Variable<String>(format.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (importedAt.present) {
      map['imported_at'] = Variable<int>(importedAt.value);
    }
    if (manifestHash.present) {
      map['manifest_hash'] = Variable<String>(manifestHash.value);
    }
    if (activeBundle.present) {
      map['active_bundle'] = Variable<String>(activeBundle.value);
    }
    if (parserVersion.present) {
      map['parser_version'] = Variable<int>(parserVersion.value);
    }
    if (maintenance.present) {
      map['maintenance'] = Variable<int>(maintenance.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalBooksCompanion(')
          ..write('digest: $digest, ')
          ..write('format: $format, ')
          ..write('title: $title, ')
          ..write('importedAt: $importedAt, ')
          ..write('manifestHash: $manifestHash, ')
          ..write('activeBundle: $activeBundle, ')
          ..write('parserVersion: $parserVersion, ')
          ..write('maintenance: $maintenance, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class LocalChapterRevisions extends Table
    with TableInfo<LocalChapterRevisions, LocalChapterRevision> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  LocalChapterRevisions(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _digestMeta = const VerificationMeta('digest');
  late final GeneratedColumn<String> digest = GeneratedColumn<String>(
    'digest',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _chapterIdMeta = const VerificationMeta(
    'chapterId',
  );
  late final GeneratedColumn<String> chapterId = GeneratedColumn<String>(
    'chapter_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _contentRevisionMeta = const VerificationMeta(
    'contentRevision',
  );
  late final GeneratedColumn<String> contentRevision = GeneratedColumn<String>(
    'content_revision',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _catalogRevisionMeta = const VerificationMeta(
    'catalogRevision',
  );
  late final GeneratedColumn<String> catalogRevision = GeneratedColumn<String>(
    'catalog_revision',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  @override
  List<GeneratedColumn> get $columns => [
    digest,
    chapterId,
    contentRevision,
    catalogRevision,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_chapter_revisions';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalChapterRevision> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('digest')) {
      context.handle(
        _digestMeta,
        digest.isAcceptableOrUnknown(data['digest']!, _digestMeta),
      );
    } else if (isInserting) {
      context.missing(_digestMeta);
    }
    if (data.containsKey('chapter_id')) {
      context.handle(
        _chapterIdMeta,
        chapterId.isAcceptableOrUnknown(data['chapter_id']!, _chapterIdMeta),
      );
    } else if (isInserting) {
      context.missing(_chapterIdMeta);
    }
    if (data.containsKey('content_revision')) {
      context.handle(
        _contentRevisionMeta,
        contentRevision.isAcceptableOrUnknown(
          data['content_revision']!,
          _contentRevisionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_contentRevisionMeta);
    }
    if (data.containsKey('catalog_revision')) {
      context.handle(
        _catalogRevisionMeta,
        catalogRevision.isAcceptableOrUnknown(
          data['catalog_revision']!,
          _catalogRevisionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_catalogRevisionMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {digest, chapterId};
  @override
  LocalChapterRevision map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalChapterRevision(
      digest: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}digest'],
      )!,
      chapterId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}chapter_id'],
      )!,
      contentRevision: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content_revision'],
      )!,
      catalogRevision: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}catalog_revision'],
      )!,
    );
  }

  @override
  LocalChapterRevisions createAlias(String alias) {
    return LocalChapterRevisions(attachedDatabase, alias);
  }

  @override
  List<String> get customConstraints => const [
    'PRIMARY KEY(digest, chapter_id)',
  ];
  @override
  bool get dontWriteConstraints => true;
}

class LocalChapterRevision extends DataClass
    implements Insertable<LocalChapterRevision> {
  final String digest;
  final String chapterId;
  final String contentRevision;
  final String catalogRevision;
  const LocalChapterRevision({
    required this.digest,
    required this.chapterId,
    required this.contentRevision,
    required this.catalogRevision,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['digest'] = Variable<String>(digest);
    map['chapter_id'] = Variable<String>(chapterId);
    map['content_revision'] = Variable<String>(contentRevision);
    map['catalog_revision'] = Variable<String>(catalogRevision);
    return map;
  }

  LocalChapterRevisionsCompanion toCompanion(bool nullToAbsent) {
    return LocalChapterRevisionsCompanion(
      digest: Value(digest),
      chapterId: Value(chapterId),
      contentRevision: Value(contentRevision),
      catalogRevision: Value(catalogRevision),
    );
  }

  factory LocalChapterRevision.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalChapterRevision(
      digest: serializer.fromJson<String>(json['digest']),
      chapterId: serializer.fromJson<String>(json['chapter_id']),
      contentRevision: serializer.fromJson<String>(json['content_revision']),
      catalogRevision: serializer.fromJson<String>(json['catalog_revision']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'digest': serializer.toJson<String>(digest),
      'chapter_id': serializer.toJson<String>(chapterId),
      'content_revision': serializer.toJson<String>(contentRevision),
      'catalog_revision': serializer.toJson<String>(catalogRevision),
    };
  }

  LocalChapterRevision copyWith({
    String? digest,
    String? chapterId,
    String? contentRevision,
    String? catalogRevision,
  }) => LocalChapterRevision(
    digest: digest ?? this.digest,
    chapterId: chapterId ?? this.chapterId,
    contentRevision: contentRevision ?? this.contentRevision,
    catalogRevision: catalogRevision ?? this.catalogRevision,
  );
  LocalChapterRevision copyWithCompanion(LocalChapterRevisionsCompanion data) {
    return LocalChapterRevision(
      digest: data.digest.present ? data.digest.value : this.digest,
      chapterId: data.chapterId.present ? data.chapterId.value : this.chapterId,
      contentRevision: data.contentRevision.present
          ? data.contentRevision.value
          : this.contentRevision,
      catalogRevision: data.catalogRevision.present
          ? data.catalogRevision.value
          : this.catalogRevision,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalChapterRevision(')
          ..write('digest: $digest, ')
          ..write('chapterId: $chapterId, ')
          ..write('contentRevision: $contentRevision, ')
          ..write('catalogRevision: $catalogRevision')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(digest, chapterId, contentRevision, catalogRevision);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalChapterRevision &&
          other.digest == this.digest &&
          other.chapterId == this.chapterId &&
          other.contentRevision == this.contentRevision &&
          other.catalogRevision == this.catalogRevision);
}

class LocalChapterRevisionsCompanion
    extends UpdateCompanion<LocalChapterRevision> {
  final Value<String> digest;
  final Value<String> chapterId;
  final Value<String> contentRevision;
  final Value<String> catalogRevision;
  final Value<int> rowid;
  const LocalChapterRevisionsCompanion({
    this.digest = const Value.absent(),
    this.chapterId = const Value.absent(),
    this.contentRevision = const Value.absent(),
    this.catalogRevision = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalChapterRevisionsCompanion.insert({
    required String digest,
    required String chapterId,
    required String contentRevision,
    required String catalogRevision,
    this.rowid = const Value.absent(),
  }) : digest = Value(digest),
       chapterId = Value(chapterId),
       contentRevision = Value(contentRevision),
       catalogRevision = Value(catalogRevision);
  static Insertable<LocalChapterRevision> custom({
    Expression<String>? digest,
    Expression<String>? chapterId,
    Expression<String>? contentRevision,
    Expression<String>? catalogRevision,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (digest != null) 'digest': digest,
      if (chapterId != null) 'chapter_id': chapterId,
      if (contentRevision != null) 'content_revision': contentRevision,
      if (catalogRevision != null) 'catalog_revision': catalogRevision,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalChapterRevisionsCompanion copyWith({
    Value<String>? digest,
    Value<String>? chapterId,
    Value<String>? contentRevision,
    Value<String>? catalogRevision,
    Value<int>? rowid,
  }) {
    return LocalChapterRevisionsCompanion(
      digest: digest ?? this.digest,
      chapterId: chapterId ?? this.chapterId,
      contentRevision: contentRevision ?? this.contentRevision,
      catalogRevision: catalogRevision ?? this.catalogRevision,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (digest.present) {
      map['digest'] = Variable<String>(digest.value);
    }
    if (chapterId.present) {
      map['chapter_id'] = Variable<String>(chapterId.value);
    }
    if (contentRevision.present) {
      map['content_revision'] = Variable<String>(contentRevision.value);
    }
    if (catalogRevision.present) {
      map['catalog_revision'] = Variable<String>(catalogRevision.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalChapterRevisionsCompanion(')
          ..write('digest: $digest, ')
          ..write('chapterId: $chapterId, ')
          ..write('contentRevision: $contentRevision, ')
          ..write('catalogRevision: $catalogRevision, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class ProgressCatalogs extends Table
    with TableInfo<ProgressCatalogs, ProgressCatalog> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  ProgressCatalogs(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _sourceIdMeta = const VerificationMeta(
    'sourceId',
  );
  late final GeneratedColumn<String> sourceId = GeneratedColumn<String>(
    'source_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _novelIdMeta = const VerificationMeta(
    'novelId',
  );
  late final GeneratedColumn<String> novelId = GeneratedColumn<String>(
    'novel_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _catalogJsonMeta = const VerificationMeta(
    'catalogJson',
  );
  late final GeneratedColumn<String> catalogJson = GeneratedColumn<String>(
    'catalog_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _fetchedAtMeta = const VerificationMeta(
    'fetchedAt',
  );
  late final GeneratedColumn<int> fetchedAt = GeneratedColumn<int>(
    'fetched_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _originMeta = const VerificationMeta('origin');
  late final GeneratedColumn<String> origin = GeneratedColumn<String>(
    'origin',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints:
        'NOT NULL CHECK (origin IN (\'memory\', \'local\', \'remote\'))',
  );
  @override
  List<GeneratedColumn> get $columns => [
    sourceId,
    novelId,
    catalogJson,
    fetchedAt,
    origin,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'progress_catalogs';
  @override
  VerificationContext validateIntegrity(
    Insertable<ProgressCatalog> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('source_id')) {
      context.handle(
        _sourceIdMeta,
        sourceId.isAcceptableOrUnknown(data['source_id']!, _sourceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceIdMeta);
    }
    if (data.containsKey('novel_id')) {
      context.handle(
        _novelIdMeta,
        novelId.isAcceptableOrUnknown(data['novel_id']!, _novelIdMeta),
      );
    } else if (isInserting) {
      context.missing(_novelIdMeta);
    }
    if (data.containsKey('catalog_json')) {
      context.handle(
        _catalogJsonMeta,
        catalogJson.isAcceptableOrUnknown(
          data['catalog_json']!,
          _catalogJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_catalogJsonMeta);
    }
    if (data.containsKey('fetched_at')) {
      context.handle(
        _fetchedAtMeta,
        fetchedAt.isAcceptableOrUnknown(data['fetched_at']!, _fetchedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_fetchedAtMeta);
    }
    if (data.containsKey('origin')) {
      context.handle(
        _originMeta,
        origin.isAcceptableOrUnknown(data['origin']!, _originMeta),
      );
    } else if (isInserting) {
      context.missing(_originMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {sourceId, novelId};
  @override
  ProgressCatalog map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ProgressCatalog(
      sourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_id'],
      )!,
      novelId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}novel_id'],
      )!,
      catalogJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}catalog_json'],
      )!,
      fetchedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}fetched_at'],
      )!,
      origin: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}origin'],
      )!,
    );
  }

  @override
  ProgressCatalogs createAlias(String alias) {
    return ProgressCatalogs(attachedDatabase, alias);
  }

  @override
  List<String> get customConstraints => const [
    'PRIMARY KEY(source_id, novel_id)',
  ];
  @override
  bool get dontWriteConstraints => true;
}

class ProgressCatalog extends DataClass implements Insertable<ProgressCatalog> {
  final String sourceId;
  final String novelId;
  final String catalogJson;
  final int fetchedAt;
  final String origin;
  const ProgressCatalog({
    required this.sourceId,
    required this.novelId,
    required this.catalogJson,
    required this.fetchedAt,
    required this.origin,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['source_id'] = Variable<String>(sourceId);
    map['novel_id'] = Variable<String>(novelId);
    map['catalog_json'] = Variable<String>(catalogJson);
    map['fetched_at'] = Variable<int>(fetchedAt);
    map['origin'] = Variable<String>(origin);
    return map;
  }

  ProgressCatalogsCompanion toCompanion(bool nullToAbsent) {
    return ProgressCatalogsCompanion(
      sourceId: Value(sourceId),
      novelId: Value(novelId),
      catalogJson: Value(catalogJson),
      fetchedAt: Value(fetchedAt),
      origin: Value(origin),
    );
  }

  factory ProgressCatalog.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ProgressCatalog(
      sourceId: serializer.fromJson<String>(json['source_id']),
      novelId: serializer.fromJson<String>(json['novel_id']),
      catalogJson: serializer.fromJson<String>(json['catalog_json']),
      fetchedAt: serializer.fromJson<int>(json['fetched_at']),
      origin: serializer.fromJson<String>(json['origin']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'source_id': serializer.toJson<String>(sourceId),
      'novel_id': serializer.toJson<String>(novelId),
      'catalog_json': serializer.toJson<String>(catalogJson),
      'fetched_at': serializer.toJson<int>(fetchedAt),
      'origin': serializer.toJson<String>(origin),
    };
  }

  ProgressCatalog copyWith({
    String? sourceId,
    String? novelId,
    String? catalogJson,
    int? fetchedAt,
    String? origin,
  }) => ProgressCatalog(
    sourceId: sourceId ?? this.sourceId,
    novelId: novelId ?? this.novelId,
    catalogJson: catalogJson ?? this.catalogJson,
    fetchedAt: fetchedAt ?? this.fetchedAt,
    origin: origin ?? this.origin,
  );
  ProgressCatalog copyWithCompanion(ProgressCatalogsCompanion data) {
    return ProgressCatalog(
      sourceId: data.sourceId.present ? data.sourceId.value : this.sourceId,
      novelId: data.novelId.present ? data.novelId.value : this.novelId,
      catalogJson: data.catalogJson.present
          ? data.catalogJson.value
          : this.catalogJson,
      fetchedAt: data.fetchedAt.present ? data.fetchedAt.value : this.fetchedAt,
      origin: data.origin.present ? data.origin.value : this.origin,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ProgressCatalog(')
          ..write('sourceId: $sourceId, ')
          ..write('novelId: $novelId, ')
          ..write('catalogJson: $catalogJson, ')
          ..write('fetchedAt: $fetchedAt, ')
          ..write('origin: $origin')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(sourceId, novelId, catalogJson, fetchedAt, origin);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ProgressCatalog &&
          other.sourceId == this.sourceId &&
          other.novelId == this.novelId &&
          other.catalogJson == this.catalogJson &&
          other.fetchedAt == this.fetchedAt &&
          other.origin == this.origin);
}

class ProgressCatalogsCompanion extends UpdateCompanion<ProgressCatalog> {
  final Value<String> sourceId;
  final Value<String> novelId;
  final Value<String> catalogJson;
  final Value<int> fetchedAt;
  final Value<String> origin;
  final Value<int> rowid;
  const ProgressCatalogsCompanion({
    this.sourceId = const Value.absent(),
    this.novelId = const Value.absent(),
    this.catalogJson = const Value.absent(),
    this.fetchedAt = const Value.absent(),
    this.origin = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ProgressCatalogsCompanion.insert({
    required String sourceId,
    required String novelId,
    required String catalogJson,
    required int fetchedAt,
    required String origin,
    this.rowid = const Value.absent(),
  }) : sourceId = Value(sourceId),
       novelId = Value(novelId),
       catalogJson = Value(catalogJson),
       fetchedAt = Value(fetchedAt),
       origin = Value(origin);
  static Insertable<ProgressCatalog> custom({
    Expression<String>? sourceId,
    Expression<String>? novelId,
    Expression<String>? catalogJson,
    Expression<int>? fetchedAt,
    Expression<String>? origin,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (sourceId != null) 'source_id': sourceId,
      if (novelId != null) 'novel_id': novelId,
      if (catalogJson != null) 'catalog_json': catalogJson,
      if (fetchedAt != null) 'fetched_at': fetchedAt,
      if (origin != null) 'origin': origin,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ProgressCatalogsCompanion copyWith({
    Value<String>? sourceId,
    Value<String>? novelId,
    Value<String>? catalogJson,
    Value<int>? fetchedAt,
    Value<String>? origin,
    Value<int>? rowid,
  }) {
    return ProgressCatalogsCompanion(
      sourceId: sourceId ?? this.sourceId,
      novelId: novelId ?? this.novelId,
      catalogJson: catalogJson ?? this.catalogJson,
      fetchedAt: fetchedAt ?? this.fetchedAt,
      origin: origin ?? this.origin,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (sourceId.present) {
      map['source_id'] = Variable<String>(sourceId.value);
    }
    if (novelId.present) {
      map['novel_id'] = Variable<String>(novelId.value);
    }
    if (catalogJson.present) {
      map['catalog_json'] = Variable<String>(catalogJson.value);
    }
    if (fetchedAt.present) {
      map['fetched_at'] = Variable<int>(fetchedAt.value);
    }
    if (origin.present) {
      map['origin'] = Variable<String>(origin.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ProgressCatalogsCompanion(')
          ..write('sourceId: $sourceId, ')
          ..write('novelId: $novelId, ')
          ..write('catalogJson: $catalogJson, ')
          ..write('fetchedAt: $fetchedAt, ')
          ..write('origin: $origin, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class LocalReparseAttempts extends Table
    with TableInfo<LocalReparseAttempts, LocalReparseAttempt> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  LocalReparseAttempts(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _digestMeta = const VerificationMeta('digest');
  late final GeneratedColumn<String> digest = GeneratedColumn<String>(
    'digest',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL PRIMARY KEY',
  );
  static const VerificationMeta _targetParserVersionMeta =
      const VerificationMeta('targetParserVersion');
  late final GeneratedColumn<int> targetParserVersion = GeneratedColumn<int>(
    'target_parser_version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _outcomeMeta = const VerificationMeta(
    'outcome',
  );
  late final GeneratedColumn<String> outcome = GeneratedColumn<String>(
    'outcome',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _failureCountMeta = const VerificationMeta(
    'failureCount',
  );
  late final GeneratedColumn<int> failureCount = GeneratedColumn<int>(
    'failure_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL DEFAULT 0 CHECK (failure_count >= 0)',
    defaultValue: const CustomExpression('0'),
  );
  static const VerificationMeta _nextRetryAtMeta = const VerificationMeta(
    'nextRetryAt',
  );
  late final GeneratedColumn<int> nextRetryAt = GeneratedColumn<int>(
    'next_retry_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  static const VerificationMeta _attemptedAtMeta = const VerificationMeta(
    'attemptedAt',
  );
  late final GeneratedColumn<int> attemptedAt = GeneratedColumn<int>(
    'attempted_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  @override
  List<GeneratedColumn> get $columns => [
    digest,
    targetParserVersion,
    outcome,
    failureCount,
    nextRetryAt,
    attemptedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_reparse_attempts';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalReparseAttempt> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('digest')) {
      context.handle(
        _digestMeta,
        digest.isAcceptableOrUnknown(data['digest']!, _digestMeta),
      );
    } else if (isInserting) {
      context.missing(_digestMeta);
    }
    if (data.containsKey('target_parser_version')) {
      context.handle(
        _targetParserVersionMeta,
        targetParserVersion.isAcceptableOrUnknown(
          data['target_parser_version']!,
          _targetParserVersionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_targetParserVersionMeta);
    }
    if (data.containsKey('outcome')) {
      context.handle(
        _outcomeMeta,
        outcome.isAcceptableOrUnknown(data['outcome']!, _outcomeMeta),
      );
    } else if (isInserting) {
      context.missing(_outcomeMeta);
    }
    if (data.containsKey('failure_count')) {
      context.handle(
        _failureCountMeta,
        failureCount.isAcceptableOrUnknown(
          data['failure_count']!,
          _failureCountMeta,
        ),
      );
    }
    if (data.containsKey('next_retry_at')) {
      context.handle(
        _nextRetryAtMeta,
        nextRetryAt.isAcceptableOrUnknown(
          data['next_retry_at']!,
          _nextRetryAtMeta,
        ),
      );
    }
    if (data.containsKey('attempted_at')) {
      context.handle(
        _attemptedAtMeta,
        attemptedAt.isAcceptableOrUnknown(
          data['attempted_at']!,
          _attemptedAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_attemptedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {digest};
  @override
  LocalReparseAttempt map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalReparseAttempt(
      digest: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}digest'],
      )!,
      targetParserVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}target_parser_version'],
      )!,
      outcome: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}outcome'],
      )!,
      failureCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}failure_count'],
      )!,
      nextRetryAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}next_retry_at'],
      ),
      attemptedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}attempted_at'],
      )!,
    );
  }

  @override
  LocalReparseAttempts createAlias(String alias) {
    return LocalReparseAttempts(attachedDatabase, alias);
  }

  @override
  bool get dontWriteConstraints => true;
}

class LocalReparseAttempt extends DataClass
    implements Insertable<LocalReparseAttempt> {
  final String digest;
  final int targetParserVersion;
  final String outcome;
  final int failureCount;
  final int? nextRetryAt;
  final int attemptedAt;
  const LocalReparseAttempt({
    required this.digest,
    required this.targetParserVersion,
    required this.outcome,
    required this.failureCount,
    this.nextRetryAt,
    required this.attemptedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['digest'] = Variable<String>(digest);
    map['target_parser_version'] = Variable<int>(targetParserVersion);
    map['outcome'] = Variable<String>(outcome);
    map['failure_count'] = Variable<int>(failureCount);
    if (!nullToAbsent || nextRetryAt != null) {
      map['next_retry_at'] = Variable<int>(nextRetryAt);
    }
    map['attempted_at'] = Variable<int>(attemptedAt);
    return map;
  }

  LocalReparseAttemptsCompanion toCompanion(bool nullToAbsent) {
    return LocalReparseAttemptsCompanion(
      digest: Value(digest),
      targetParserVersion: Value(targetParserVersion),
      outcome: Value(outcome),
      failureCount: Value(failureCount),
      nextRetryAt: nextRetryAt == null && nullToAbsent
          ? const Value.absent()
          : Value(nextRetryAt),
      attemptedAt: Value(attemptedAt),
    );
  }

  factory LocalReparseAttempt.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalReparseAttempt(
      digest: serializer.fromJson<String>(json['digest']),
      targetParserVersion: serializer.fromJson<int>(
        json['target_parser_version'],
      ),
      outcome: serializer.fromJson<String>(json['outcome']),
      failureCount: serializer.fromJson<int>(json['failure_count']),
      nextRetryAt: serializer.fromJson<int?>(json['next_retry_at']),
      attemptedAt: serializer.fromJson<int>(json['attempted_at']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'digest': serializer.toJson<String>(digest),
      'target_parser_version': serializer.toJson<int>(targetParserVersion),
      'outcome': serializer.toJson<String>(outcome),
      'failure_count': serializer.toJson<int>(failureCount),
      'next_retry_at': serializer.toJson<int?>(nextRetryAt),
      'attempted_at': serializer.toJson<int>(attemptedAt),
    };
  }

  LocalReparseAttempt copyWith({
    String? digest,
    int? targetParserVersion,
    String? outcome,
    int? failureCount,
    Value<int?> nextRetryAt = const Value.absent(),
    int? attemptedAt,
  }) => LocalReparseAttempt(
    digest: digest ?? this.digest,
    targetParserVersion: targetParserVersion ?? this.targetParserVersion,
    outcome: outcome ?? this.outcome,
    failureCount: failureCount ?? this.failureCount,
    nextRetryAt: nextRetryAt.present ? nextRetryAt.value : this.nextRetryAt,
    attemptedAt: attemptedAt ?? this.attemptedAt,
  );
  LocalReparseAttempt copyWithCompanion(LocalReparseAttemptsCompanion data) {
    return LocalReparseAttempt(
      digest: data.digest.present ? data.digest.value : this.digest,
      targetParserVersion: data.targetParserVersion.present
          ? data.targetParserVersion.value
          : this.targetParserVersion,
      outcome: data.outcome.present ? data.outcome.value : this.outcome,
      failureCount: data.failureCount.present
          ? data.failureCount.value
          : this.failureCount,
      nextRetryAt: data.nextRetryAt.present
          ? data.nextRetryAt.value
          : this.nextRetryAt,
      attemptedAt: data.attemptedAt.present
          ? data.attemptedAt.value
          : this.attemptedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalReparseAttempt(')
          ..write('digest: $digest, ')
          ..write('targetParserVersion: $targetParserVersion, ')
          ..write('outcome: $outcome, ')
          ..write('failureCount: $failureCount, ')
          ..write('nextRetryAt: $nextRetryAt, ')
          ..write('attemptedAt: $attemptedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    digest,
    targetParserVersion,
    outcome,
    failureCount,
    nextRetryAt,
    attemptedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalReparseAttempt &&
          other.digest == this.digest &&
          other.targetParserVersion == this.targetParserVersion &&
          other.outcome == this.outcome &&
          other.failureCount == this.failureCount &&
          other.nextRetryAt == this.nextRetryAt &&
          other.attemptedAt == this.attemptedAt);
}

class LocalReparseAttemptsCompanion
    extends UpdateCompanion<LocalReparseAttempt> {
  final Value<String> digest;
  final Value<int> targetParserVersion;
  final Value<String> outcome;
  final Value<int> failureCount;
  final Value<int?> nextRetryAt;
  final Value<int> attemptedAt;
  final Value<int> rowid;
  const LocalReparseAttemptsCompanion({
    this.digest = const Value.absent(),
    this.targetParserVersion = const Value.absent(),
    this.outcome = const Value.absent(),
    this.failureCount = const Value.absent(),
    this.nextRetryAt = const Value.absent(),
    this.attemptedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalReparseAttemptsCompanion.insert({
    required String digest,
    required int targetParserVersion,
    required String outcome,
    this.failureCount = const Value.absent(),
    this.nextRetryAt = const Value.absent(),
    required int attemptedAt,
    this.rowid = const Value.absent(),
  }) : digest = Value(digest),
       targetParserVersion = Value(targetParserVersion),
       outcome = Value(outcome),
       attemptedAt = Value(attemptedAt);
  static Insertable<LocalReparseAttempt> custom({
    Expression<String>? digest,
    Expression<int>? targetParserVersion,
    Expression<String>? outcome,
    Expression<int>? failureCount,
    Expression<int>? nextRetryAt,
    Expression<int>? attemptedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (digest != null) 'digest': digest,
      if (targetParserVersion != null)
        'target_parser_version': targetParserVersion,
      if (outcome != null) 'outcome': outcome,
      if (failureCount != null) 'failure_count': failureCount,
      if (nextRetryAt != null) 'next_retry_at': nextRetryAt,
      if (attemptedAt != null) 'attempted_at': attemptedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalReparseAttemptsCompanion copyWith({
    Value<String>? digest,
    Value<int>? targetParserVersion,
    Value<String>? outcome,
    Value<int>? failureCount,
    Value<int?>? nextRetryAt,
    Value<int>? attemptedAt,
    Value<int>? rowid,
  }) {
    return LocalReparseAttemptsCompanion(
      digest: digest ?? this.digest,
      targetParserVersion: targetParserVersion ?? this.targetParserVersion,
      outcome: outcome ?? this.outcome,
      failureCount: failureCount ?? this.failureCount,
      nextRetryAt: nextRetryAt ?? this.nextRetryAt,
      attemptedAt: attemptedAt ?? this.attemptedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (digest.present) {
      map['digest'] = Variable<String>(digest.value);
    }
    if (targetParserVersion.present) {
      map['target_parser_version'] = Variable<int>(targetParserVersion.value);
    }
    if (outcome.present) {
      map['outcome'] = Variable<String>(outcome.value);
    }
    if (failureCount.present) {
      map['failure_count'] = Variable<int>(failureCount.value);
    }
    if (nextRetryAt.present) {
      map['next_retry_at'] = Variable<int>(nextRetryAt.value);
    }
    if (attemptedAt.present) {
      map['attempted_at'] = Variable<int>(attemptedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalReparseAttemptsCompanion(')
          ..write('digest: $digest, ')
          ..write('targetParserVersion: $targetParserVersion, ')
          ..write('outcome: $outcome, ')
          ..write('failureCount: $failureCount, ')
          ..write('nextRetryAt: $nextRetryAt, ')
          ..write('attemptedAt: $attemptedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class BookmarkVersions extends Table
    with TableInfo<BookmarkVersions, BookmarkVersion> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  BookmarkVersions(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _sourceIdMeta = const VerificationMeta(
    'sourceId',
  );
  late final GeneratedColumn<String> sourceId = GeneratedColumn<String>(
    'source_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _novelIdMeta = const VerificationMeta(
    'novelId',
  );
  late final GeneratedColumn<String> novelId = GeneratedColumn<String>(
    'novel_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _revisionMeta = const VerificationMeta(
    'revision',
  );
  late final GeneratedColumn<int> revision = GeneratedColumn<int>(
    'revision',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (revision >= 1)',
  );
  @override
  List<GeneratedColumn> get $columns => [sourceId, novelId, revision];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'bookmark_versions';
  @override
  VerificationContext validateIntegrity(
    Insertable<BookmarkVersion> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('source_id')) {
      context.handle(
        _sourceIdMeta,
        sourceId.isAcceptableOrUnknown(data['source_id']!, _sourceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceIdMeta);
    }
    if (data.containsKey('novel_id')) {
      context.handle(
        _novelIdMeta,
        novelId.isAcceptableOrUnknown(data['novel_id']!, _novelIdMeta),
      );
    } else if (isInserting) {
      context.missing(_novelIdMeta);
    }
    if (data.containsKey('revision')) {
      context.handle(
        _revisionMeta,
        revision.isAcceptableOrUnknown(data['revision']!, _revisionMeta),
      );
    } else if (isInserting) {
      context.missing(_revisionMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {sourceId, novelId};
  @override
  BookmarkVersion map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BookmarkVersion(
      sourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_id'],
      )!,
      novelId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}novel_id'],
      )!,
      revision: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}revision'],
      )!,
    );
  }

  @override
  BookmarkVersions createAlias(String alias) {
    return BookmarkVersions(attachedDatabase, alias);
  }

  @override
  List<String> get customConstraints => const [
    'PRIMARY KEY(source_id, novel_id)',
  ];
  @override
  bool get dontWriteConstraints => true;
}

class BookmarkVersion extends DataClass implements Insertable<BookmarkVersion> {
  final String sourceId;
  final String novelId;
  final int revision;
  const BookmarkVersion({
    required this.sourceId,
    required this.novelId,
    required this.revision,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['source_id'] = Variable<String>(sourceId);
    map['novel_id'] = Variable<String>(novelId);
    map['revision'] = Variable<int>(revision);
    return map;
  }

  BookmarkVersionsCompanion toCompanion(bool nullToAbsent) {
    return BookmarkVersionsCompanion(
      sourceId: Value(sourceId),
      novelId: Value(novelId),
      revision: Value(revision),
    );
  }

  factory BookmarkVersion.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BookmarkVersion(
      sourceId: serializer.fromJson<String>(json['source_id']),
      novelId: serializer.fromJson<String>(json['novel_id']),
      revision: serializer.fromJson<int>(json['revision']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'source_id': serializer.toJson<String>(sourceId),
      'novel_id': serializer.toJson<String>(novelId),
      'revision': serializer.toJson<int>(revision),
    };
  }

  BookmarkVersion copyWith({
    String? sourceId,
    String? novelId,
    int? revision,
  }) => BookmarkVersion(
    sourceId: sourceId ?? this.sourceId,
    novelId: novelId ?? this.novelId,
    revision: revision ?? this.revision,
  );
  BookmarkVersion copyWithCompanion(BookmarkVersionsCompanion data) {
    return BookmarkVersion(
      sourceId: data.sourceId.present ? data.sourceId.value : this.sourceId,
      novelId: data.novelId.present ? data.novelId.value : this.novelId,
      revision: data.revision.present ? data.revision.value : this.revision,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BookmarkVersion(')
          ..write('sourceId: $sourceId, ')
          ..write('novelId: $novelId, ')
          ..write('revision: $revision')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(sourceId, novelId, revision);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BookmarkVersion &&
          other.sourceId == this.sourceId &&
          other.novelId == this.novelId &&
          other.revision == this.revision);
}

class BookmarkVersionsCompanion extends UpdateCompanion<BookmarkVersion> {
  final Value<String> sourceId;
  final Value<String> novelId;
  final Value<int> revision;
  final Value<int> rowid;
  const BookmarkVersionsCompanion({
    this.sourceId = const Value.absent(),
    this.novelId = const Value.absent(),
    this.revision = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BookmarkVersionsCompanion.insert({
    required String sourceId,
    required String novelId,
    required int revision,
    this.rowid = const Value.absent(),
  }) : sourceId = Value(sourceId),
       novelId = Value(novelId),
       revision = Value(revision);
  static Insertable<BookmarkVersion> custom({
    Expression<String>? sourceId,
    Expression<String>? novelId,
    Expression<int>? revision,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (sourceId != null) 'source_id': sourceId,
      if (novelId != null) 'novel_id': novelId,
      if (revision != null) 'revision': revision,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BookmarkVersionsCompanion copyWith({
    Value<String>? sourceId,
    Value<String>? novelId,
    Value<int>? revision,
    Value<int>? rowid,
  }) {
    return BookmarkVersionsCompanion(
      sourceId: sourceId ?? this.sourceId,
      novelId: novelId ?? this.novelId,
      revision: revision ?? this.revision,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (sourceId.present) {
      map['source_id'] = Variable<String>(sourceId.value);
    }
    if (novelId.present) {
      map['novel_id'] = Variable<String>(novelId.value);
    }
    if (revision.present) {
      map['revision'] = Variable<int>(revision.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BookmarkVersionsCompanion(')
          ..write('sourceId: $sourceId, ')
          ..write('novelId: $novelId, ')
          ..write('revision: $revision, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class UserBookmarks extends Table with TableInfo<UserBookmarks, UserBookmark> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  UserBookmarks(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL PRIMARY KEY',
  );
  static const VerificationMeta _sourceIdMeta = const VerificationMeta(
    'sourceId',
  );
  late final GeneratedColumn<String> sourceId = GeneratedColumn<String>(
    'source_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _novelIdMeta = const VerificationMeta(
    'novelId',
  );
  late final GeneratedColumn<String> novelId = GeneratedColumn<String>(
    'novel_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _chapterIdMeta = const VerificationMeta(
    'chapterId',
  );
  late final GeneratedColumn<String> chapterId = GeneratedColumn<String>(
    'chapter_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _anchorJsonMeta = const VerificationMeta(
    'anchorJson',
  );
  late final GeneratedColumn<String> anchorJson = GeneratedColumn<String>(
    'anchor_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _chapterTitleMeta = const VerificationMeta(
    'chapterTitle',
  );
  late final GeneratedColumn<String> chapterTitle = GeneratedColumn<String>(
    'chapter_title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (version >= 1)',
  );
  static const VerificationMeta _locationMeta = const VerificationMeta(
    'location',
  );
  late final GeneratedColumn<String> location = GeneratedColumn<String>(
    'location',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints:
        'NOT NULL CHECK (location IN (\'exact\', \'migrated\', \'inexact\', \'unavailable\'))',
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    sourceId,
    novelId,
    chapterId,
    anchorJson,
    chapterTitle,
    createdAt,
    version,
    location,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'user_bookmarks';
  @override
  VerificationContext validateIntegrity(
    Insertable<UserBookmark> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('source_id')) {
      context.handle(
        _sourceIdMeta,
        sourceId.isAcceptableOrUnknown(data['source_id']!, _sourceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceIdMeta);
    }
    if (data.containsKey('novel_id')) {
      context.handle(
        _novelIdMeta,
        novelId.isAcceptableOrUnknown(data['novel_id']!, _novelIdMeta),
      );
    } else if (isInserting) {
      context.missing(_novelIdMeta);
    }
    if (data.containsKey('chapter_id')) {
      context.handle(
        _chapterIdMeta,
        chapterId.isAcceptableOrUnknown(data['chapter_id']!, _chapterIdMeta),
      );
    } else if (isInserting) {
      context.missing(_chapterIdMeta);
    }
    if (data.containsKey('anchor_json')) {
      context.handle(
        _anchorJsonMeta,
        anchorJson.isAcceptableOrUnknown(data['anchor_json']!, _anchorJsonMeta),
      );
    } else if (isInserting) {
      context.missing(_anchorJsonMeta);
    }
    if (data.containsKey('chapter_title')) {
      context.handle(
        _chapterTitleMeta,
        chapterTitle.isAcceptableOrUnknown(
          data['chapter_title']!,
          _chapterTitleMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_chapterTitleMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    } else if (isInserting) {
      context.missing(_versionMeta);
    }
    if (data.containsKey('location')) {
      context.handle(
        _locationMeta,
        location.isAcceptableOrUnknown(data['location']!, _locationMeta),
      );
    } else if (isInserting) {
      context.missing(_locationMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  UserBookmark map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return UserBookmark(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      sourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_id'],
      )!,
      novelId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}novel_id'],
      )!,
      chapterId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}chapter_id'],
      )!,
      anchorJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}anchor_json'],
      )!,
      chapterTitle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}chapter_title'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      location: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}location'],
      )!,
    );
  }

  @override
  UserBookmarks createAlias(String alias) {
    return UserBookmarks(attachedDatabase, alias);
  }

  @override
  bool get dontWriteConstraints => true;
}

class UserBookmark extends DataClass implements Insertable<UserBookmark> {
  final String id;
  final String sourceId;
  final String novelId;
  final String chapterId;
  final String anchorJson;
  final String chapterTitle;
  final int createdAt;
  final int version;
  final String location;
  const UserBookmark({
    required this.id,
    required this.sourceId,
    required this.novelId,
    required this.chapterId,
    required this.anchorJson,
    required this.chapterTitle,
    required this.createdAt,
    required this.version,
    required this.location,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['source_id'] = Variable<String>(sourceId);
    map['novel_id'] = Variable<String>(novelId);
    map['chapter_id'] = Variable<String>(chapterId);
    map['anchor_json'] = Variable<String>(anchorJson);
    map['chapter_title'] = Variable<String>(chapterTitle);
    map['created_at'] = Variable<int>(createdAt);
    map['version'] = Variable<int>(version);
    map['location'] = Variable<String>(location);
    return map;
  }

  UserBookmarksCompanion toCompanion(bool nullToAbsent) {
    return UserBookmarksCompanion(
      id: Value(id),
      sourceId: Value(sourceId),
      novelId: Value(novelId),
      chapterId: Value(chapterId),
      anchorJson: Value(anchorJson),
      chapterTitle: Value(chapterTitle),
      createdAt: Value(createdAt),
      version: Value(version),
      location: Value(location),
    );
  }

  factory UserBookmark.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return UserBookmark(
      id: serializer.fromJson<String>(json['id']),
      sourceId: serializer.fromJson<String>(json['source_id']),
      novelId: serializer.fromJson<String>(json['novel_id']),
      chapterId: serializer.fromJson<String>(json['chapter_id']),
      anchorJson: serializer.fromJson<String>(json['anchor_json']),
      chapterTitle: serializer.fromJson<String>(json['chapter_title']),
      createdAt: serializer.fromJson<int>(json['created_at']),
      version: serializer.fromJson<int>(json['version']),
      location: serializer.fromJson<String>(json['location']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'source_id': serializer.toJson<String>(sourceId),
      'novel_id': serializer.toJson<String>(novelId),
      'chapter_id': serializer.toJson<String>(chapterId),
      'anchor_json': serializer.toJson<String>(anchorJson),
      'chapter_title': serializer.toJson<String>(chapterTitle),
      'created_at': serializer.toJson<int>(createdAt),
      'version': serializer.toJson<int>(version),
      'location': serializer.toJson<String>(location),
    };
  }

  UserBookmark copyWith({
    String? id,
    String? sourceId,
    String? novelId,
    String? chapterId,
    String? anchorJson,
    String? chapterTitle,
    int? createdAt,
    int? version,
    String? location,
  }) => UserBookmark(
    id: id ?? this.id,
    sourceId: sourceId ?? this.sourceId,
    novelId: novelId ?? this.novelId,
    chapterId: chapterId ?? this.chapterId,
    anchorJson: anchorJson ?? this.anchorJson,
    chapterTitle: chapterTitle ?? this.chapterTitle,
    createdAt: createdAt ?? this.createdAt,
    version: version ?? this.version,
    location: location ?? this.location,
  );
  UserBookmark copyWithCompanion(UserBookmarksCompanion data) {
    return UserBookmark(
      id: data.id.present ? data.id.value : this.id,
      sourceId: data.sourceId.present ? data.sourceId.value : this.sourceId,
      novelId: data.novelId.present ? data.novelId.value : this.novelId,
      chapterId: data.chapterId.present ? data.chapterId.value : this.chapterId,
      anchorJson: data.anchorJson.present
          ? data.anchorJson.value
          : this.anchorJson,
      chapterTitle: data.chapterTitle.present
          ? data.chapterTitle.value
          : this.chapterTitle,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      version: data.version.present ? data.version.value : this.version,
      location: data.location.present ? data.location.value : this.location,
    );
  }

  @override
  String toString() {
    return (StringBuffer('UserBookmark(')
          ..write('id: $id, ')
          ..write('sourceId: $sourceId, ')
          ..write('novelId: $novelId, ')
          ..write('chapterId: $chapterId, ')
          ..write('anchorJson: $anchorJson, ')
          ..write('chapterTitle: $chapterTitle, ')
          ..write('createdAt: $createdAt, ')
          ..write('version: $version, ')
          ..write('location: $location')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    sourceId,
    novelId,
    chapterId,
    anchorJson,
    chapterTitle,
    createdAt,
    version,
    location,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is UserBookmark &&
          other.id == this.id &&
          other.sourceId == this.sourceId &&
          other.novelId == this.novelId &&
          other.chapterId == this.chapterId &&
          other.anchorJson == this.anchorJson &&
          other.chapterTitle == this.chapterTitle &&
          other.createdAt == this.createdAt &&
          other.version == this.version &&
          other.location == this.location);
}

class UserBookmarksCompanion extends UpdateCompanion<UserBookmark> {
  final Value<String> id;
  final Value<String> sourceId;
  final Value<String> novelId;
  final Value<String> chapterId;
  final Value<String> anchorJson;
  final Value<String> chapterTitle;
  final Value<int> createdAt;
  final Value<int> version;
  final Value<String> location;
  final Value<int> rowid;
  const UserBookmarksCompanion({
    this.id = const Value.absent(),
    this.sourceId = const Value.absent(),
    this.novelId = const Value.absent(),
    this.chapterId = const Value.absent(),
    this.anchorJson = const Value.absent(),
    this.chapterTitle = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.version = const Value.absent(),
    this.location = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  UserBookmarksCompanion.insert({
    required String id,
    required String sourceId,
    required String novelId,
    required String chapterId,
    required String anchorJson,
    required String chapterTitle,
    required int createdAt,
    required int version,
    required String location,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       sourceId = Value(sourceId),
       novelId = Value(novelId),
       chapterId = Value(chapterId),
       anchorJson = Value(anchorJson),
       chapterTitle = Value(chapterTitle),
       createdAt = Value(createdAt),
       version = Value(version),
       location = Value(location);
  static Insertable<UserBookmark> custom({
    Expression<String>? id,
    Expression<String>? sourceId,
    Expression<String>? novelId,
    Expression<String>? chapterId,
    Expression<String>? anchorJson,
    Expression<String>? chapterTitle,
    Expression<int>? createdAt,
    Expression<int>? version,
    Expression<String>? location,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sourceId != null) 'source_id': sourceId,
      if (novelId != null) 'novel_id': novelId,
      if (chapterId != null) 'chapter_id': chapterId,
      if (anchorJson != null) 'anchor_json': anchorJson,
      if (chapterTitle != null) 'chapter_title': chapterTitle,
      if (createdAt != null) 'created_at': createdAt,
      if (version != null) 'version': version,
      if (location != null) 'location': location,
      if (rowid != null) 'rowid': rowid,
    });
  }

  UserBookmarksCompanion copyWith({
    Value<String>? id,
    Value<String>? sourceId,
    Value<String>? novelId,
    Value<String>? chapterId,
    Value<String>? anchorJson,
    Value<String>? chapterTitle,
    Value<int>? createdAt,
    Value<int>? version,
    Value<String>? location,
    Value<int>? rowid,
  }) {
    return UserBookmarksCompanion(
      id: id ?? this.id,
      sourceId: sourceId ?? this.sourceId,
      novelId: novelId ?? this.novelId,
      chapterId: chapterId ?? this.chapterId,
      anchorJson: anchorJson ?? this.anchorJson,
      chapterTitle: chapterTitle ?? this.chapterTitle,
      createdAt: createdAt ?? this.createdAt,
      version: version ?? this.version,
      location: location ?? this.location,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (sourceId.present) {
      map['source_id'] = Variable<String>(sourceId.value);
    }
    if (novelId.present) {
      map['novel_id'] = Variable<String>(novelId.value);
    }
    if (chapterId.present) {
      map['chapter_id'] = Variable<String>(chapterId.value);
    }
    if (anchorJson.present) {
      map['anchor_json'] = Variable<String>(anchorJson.value);
    }
    if (chapterTitle.present) {
      map['chapter_title'] = Variable<String>(chapterTitle.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (location.present) {
      map['location'] = Variable<String>(location.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('UserBookmarksCompanion(')
          ..write('id: $id, ')
          ..write('sourceId: $sourceId, ')
          ..write('novelId: $novelId, ')
          ..write('chapterId: $chapterId, ')
          ..write('anchorJson: $anchorJson, ')
          ..write('chapterTitle: $chapterTitle, ')
          ..write('createdAt: $createdAt, ')
          ..write('version: $version, ')
          ..write('location: $location, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class ReadingStatisticsState extends Table
    with TableInfo<ReadingStatisticsState, ReadingStatisticsStateData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  ReadingStatisticsState(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL PRIMARY KEY CHECK (id = 1)',
  );
  static const VerificationMeta _enabledMeta = const VerificationMeta(
    'enabled',
  );
  late final GeneratedColumn<int> enabled = GeneratedColumn<int>(
    'enabled',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL DEFAULT 1 CHECK (enabled IN (0, 1))',
    defaultValue: const CustomExpression('1'),
  );
  static const VerificationMeta _noticeSeenMeta = const VerificationMeta(
    'noticeSeen',
  );
  late final GeneratedColumn<int> noticeSeen = GeneratedColumn<int>(
    'notice_seen',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL DEFAULT 0 CHECK (notice_seen IN (0, 1))',
    defaultValue: const CustomExpression('0'),
  );
  static const VerificationMeta _epochMeta = const VerificationMeta('epoch');
  late final GeneratedColumn<int> epoch = GeneratedColumn<int>(
    'epoch',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL DEFAULT 0 CHECK (epoch >= 0)',
    defaultValue: const CustomExpression('0'),
  );
  static const VerificationMeta _startedDayMeta = const VerificationMeta(
    'startedDay',
  );
  late final GeneratedColumn<int> startedDay = GeneratedColumn<int>(
    'started_day',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    enabled,
    noticeSeen,
    epoch,
    startedDay,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'reading_statistics_state';
  @override
  VerificationContext validateIntegrity(
    Insertable<ReadingStatisticsStateData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('enabled')) {
      context.handle(
        _enabledMeta,
        enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta),
      );
    }
    if (data.containsKey('notice_seen')) {
      context.handle(
        _noticeSeenMeta,
        noticeSeen.isAcceptableOrUnknown(data['notice_seen']!, _noticeSeenMeta),
      );
    }
    if (data.containsKey('epoch')) {
      context.handle(
        _epochMeta,
        epoch.isAcceptableOrUnknown(data['epoch']!, _epochMeta),
      );
    }
    if (data.containsKey('started_day')) {
      context.handle(
        _startedDayMeta,
        startedDay.isAcceptableOrUnknown(data['started_day']!, _startedDayMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ReadingStatisticsStateData map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ReadingStatisticsStateData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      enabled: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}enabled'],
      )!,
      noticeSeen: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}notice_seen'],
      )!,
      epoch: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}epoch'],
      )!,
      startedDay: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}started_day'],
      ),
    );
  }

  @override
  ReadingStatisticsState createAlias(String alias) {
    return ReadingStatisticsState(attachedDatabase, alias);
  }

  @override
  bool get dontWriteConstraints => true;
}

class ReadingStatisticsStateData extends DataClass
    implements Insertable<ReadingStatisticsStateData> {
  final int id;
  final int enabled;
  final int noticeSeen;
  final int epoch;
  final int? startedDay;
  const ReadingStatisticsStateData({
    required this.id,
    required this.enabled,
    required this.noticeSeen,
    required this.epoch,
    this.startedDay,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['enabled'] = Variable<int>(enabled);
    map['notice_seen'] = Variable<int>(noticeSeen);
    map['epoch'] = Variable<int>(epoch);
    if (!nullToAbsent || startedDay != null) {
      map['started_day'] = Variable<int>(startedDay);
    }
    return map;
  }

  ReadingStatisticsStateCompanion toCompanion(bool nullToAbsent) {
    return ReadingStatisticsStateCompanion(
      id: Value(id),
      enabled: Value(enabled),
      noticeSeen: Value(noticeSeen),
      epoch: Value(epoch),
      startedDay: startedDay == null && nullToAbsent
          ? const Value.absent()
          : Value(startedDay),
    );
  }

  factory ReadingStatisticsStateData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ReadingStatisticsStateData(
      id: serializer.fromJson<int>(json['id']),
      enabled: serializer.fromJson<int>(json['enabled']),
      noticeSeen: serializer.fromJson<int>(json['notice_seen']),
      epoch: serializer.fromJson<int>(json['epoch']),
      startedDay: serializer.fromJson<int?>(json['started_day']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'enabled': serializer.toJson<int>(enabled),
      'notice_seen': serializer.toJson<int>(noticeSeen),
      'epoch': serializer.toJson<int>(epoch),
      'started_day': serializer.toJson<int?>(startedDay),
    };
  }

  ReadingStatisticsStateData copyWith({
    int? id,
    int? enabled,
    int? noticeSeen,
    int? epoch,
    Value<int?> startedDay = const Value.absent(),
  }) => ReadingStatisticsStateData(
    id: id ?? this.id,
    enabled: enabled ?? this.enabled,
    noticeSeen: noticeSeen ?? this.noticeSeen,
    epoch: epoch ?? this.epoch,
    startedDay: startedDay.present ? startedDay.value : this.startedDay,
  );
  ReadingStatisticsStateData copyWithCompanion(
    ReadingStatisticsStateCompanion data,
  ) {
    return ReadingStatisticsStateData(
      id: data.id.present ? data.id.value : this.id,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
      noticeSeen: data.noticeSeen.present
          ? data.noticeSeen.value
          : this.noticeSeen,
      epoch: data.epoch.present ? data.epoch.value : this.epoch,
      startedDay: data.startedDay.present
          ? data.startedDay.value
          : this.startedDay,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ReadingStatisticsStateData(')
          ..write('id: $id, ')
          ..write('enabled: $enabled, ')
          ..write('noticeSeen: $noticeSeen, ')
          ..write('epoch: $epoch, ')
          ..write('startedDay: $startedDay')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, enabled, noticeSeen, epoch, startedDay);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ReadingStatisticsStateData &&
          other.id == this.id &&
          other.enabled == this.enabled &&
          other.noticeSeen == this.noticeSeen &&
          other.epoch == this.epoch &&
          other.startedDay == this.startedDay);
}

class ReadingStatisticsStateCompanion
    extends UpdateCompanion<ReadingStatisticsStateData> {
  final Value<int> id;
  final Value<int> enabled;
  final Value<int> noticeSeen;
  final Value<int> epoch;
  final Value<int?> startedDay;
  const ReadingStatisticsStateCompanion({
    this.id = const Value.absent(),
    this.enabled = const Value.absent(),
    this.noticeSeen = const Value.absent(),
    this.epoch = const Value.absent(),
    this.startedDay = const Value.absent(),
  });
  ReadingStatisticsStateCompanion.insert({
    this.id = const Value.absent(),
    this.enabled = const Value.absent(),
    this.noticeSeen = const Value.absent(),
    this.epoch = const Value.absent(),
    this.startedDay = const Value.absent(),
  });
  static Insertable<ReadingStatisticsStateData> custom({
    Expression<int>? id,
    Expression<int>? enabled,
    Expression<int>? noticeSeen,
    Expression<int>? epoch,
    Expression<int>? startedDay,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (enabled != null) 'enabled': enabled,
      if (noticeSeen != null) 'notice_seen': noticeSeen,
      if (epoch != null) 'epoch': epoch,
      if (startedDay != null) 'started_day': startedDay,
    });
  }

  ReadingStatisticsStateCompanion copyWith({
    Value<int>? id,
    Value<int>? enabled,
    Value<int>? noticeSeen,
    Value<int>? epoch,
    Value<int?>? startedDay,
  }) {
    return ReadingStatisticsStateCompanion(
      id: id ?? this.id,
      enabled: enabled ?? this.enabled,
      noticeSeen: noticeSeen ?? this.noticeSeen,
      epoch: epoch ?? this.epoch,
      startedDay: startedDay ?? this.startedDay,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<int>(enabled.value);
    }
    if (noticeSeen.present) {
      map['notice_seen'] = Variable<int>(noticeSeen.value);
    }
    if (epoch.present) {
      map['epoch'] = Variable<int>(epoch.value);
    }
    if (startedDay.present) {
      map['started_day'] = Variable<int>(startedDay.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReadingStatisticsStateCompanion(')
          ..write('id: $id, ')
          ..write('enabled: $enabled, ')
          ..write('noticeSeen: $noticeSeen, ')
          ..write('epoch: $epoch, ')
          ..write('startedDay: $startedDay')
          ..write(')'))
        .toString();
  }
}

class ReadingStatisticsDays extends Table
    with TableInfo<ReadingStatisticsDays, ReadingStatisticsDay> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  ReadingStatisticsDays(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _dayMeta = const VerificationMeta('day');
  late final GeneratedColumn<int> day = GeneratedColumn<int>(
    'day',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL PRIMARY KEY',
  );
  static const VerificationMeta _millisecondsMeta = const VerificationMeta(
    'milliseconds',
  );
  late final GeneratedColumn<int> milliseconds = GeneratedColumn<int>(
    'milliseconds',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (milliseconds >= 0)',
  );
  @override
  List<GeneratedColumn> get $columns => [day, milliseconds];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'reading_statistics_days';
  @override
  VerificationContext validateIntegrity(
    Insertable<ReadingStatisticsDay> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('day')) {
      context.handle(
        _dayMeta,
        day.isAcceptableOrUnknown(data['day']!, _dayMeta),
      );
    }
    if (data.containsKey('milliseconds')) {
      context.handle(
        _millisecondsMeta,
        milliseconds.isAcceptableOrUnknown(
          data['milliseconds']!,
          _millisecondsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_millisecondsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {day};
  @override
  ReadingStatisticsDay map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ReadingStatisticsDay(
      day: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}day'],
      )!,
      milliseconds: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}milliseconds'],
      )!,
    );
  }

  @override
  ReadingStatisticsDays createAlias(String alias) {
    return ReadingStatisticsDays(attachedDatabase, alias);
  }

  @override
  bool get dontWriteConstraints => true;
}

class ReadingStatisticsDay extends DataClass
    implements Insertable<ReadingStatisticsDay> {
  final int day;
  final int milliseconds;
  const ReadingStatisticsDay({required this.day, required this.milliseconds});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['day'] = Variable<int>(day);
    map['milliseconds'] = Variable<int>(milliseconds);
    return map;
  }

  ReadingStatisticsDaysCompanion toCompanion(bool nullToAbsent) {
    return ReadingStatisticsDaysCompanion(
      day: Value(day),
      milliseconds: Value(milliseconds),
    );
  }

  factory ReadingStatisticsDay.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ReadingStatisticsDay(
      day: serializer.fromJson<int>(json['day']),
      milliseconds: serializer.fromJson<int>(json['milliseconds']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'day': serializer.toJson<int>(day),
      'milliseconds': serializer.toJson<int>(milliseconds),
    };
  }

  ReadingStatisticsDay copyWith({int? day, int? milliseconds}) =>
      ReadingStatisticsDay(
        day: day ?? this.day,
        milliseconds: milliseconds ?? this.milliseconds,
      );
  ReadingStatisticsDay copyWithCompanion(ReadingStatisticsDaysCompanion data) {
    return ReadingStatisticsDay(
      day: data.day.present ? data.day.value : this.day,
      milliseconds: data.milliseconds.present
          ? data.milliseconds.value
          : this.milliseconds,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ReadingStatisticsDay(')
          ..write('day: $day, ')
          ..write('milliseconds: $milliseconds')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(day, milliseconds);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ReadingStatisticsDay &&
          other.day == this.day &&
          other.milliseconds == this.milliseconds);
}

class ReadingStatisticsDaysCompanion
    extends UpdateCompanion<ReadingStatisticsDay> {
  final Value<int> day;
  final Value<int> milliseconds;
  const ReadingStatisticsDaysCompanion({
    this.day = const Value.absent(),
    this.milliseconds = const Value.absent(),
  });
  ReadingStatisticsDaysCompanion.insert({
    this.day = const Value.absent(),
    required int milliseconds,
  }) : milliseconds = Value(milliseconds);
  static Insertable<ReadingStatisticsDay> custom({
    Expression<int>? day,
    Expression<int>? milliseconds,
  }) {
    return RawValuesInsertable({
      if (day != null) 'day': day,
      if (milliseconds != null) 'milliseconds': milliseconds,
    });
  }

  ReadingStatisticsDaysCompanion copyWith({
    Value<int>? day,
    Value<int>? milliseconds,
  }) {
    return ReadingStatisticsDaysCompanion(
      day: day ?? this.day,
      milliseconds: milliseconds ?? this.milliseconds,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (day.present) {
      map['day'] = Variable<int>(day.value);
    }
    if (milliseconds.present) {
      map['milliseconds'] = Variable<int>(milliseconds.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReadingStatisticsDaysCompanion(')
          ..write('day: $day, ')
          ..write('milliseconds: $milliseconds')
          ..write(')'))
        .toString();
  }
}

class ReadingStatisticsBooks extends Table
    with TableInfo<ReadingStatisticsBooks, ReadingStatisticsBook> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  ReadingStatisticsBooks(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _dayMeta = const VerificationMeta('day');
  late final GeneratedColumn<int> day = GeneratedColumn<int>(
    'day',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _sourceIdMeta = const VerificationMeta(
    'sourceId',
  );
  late final GeneratedColumn<String> sourceId = GeneratedColumn<String>(
    'source_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _novelIdMeta = const VerificationMeta(
    'novelId',
  );
  late final GeneratedColumn<String> novelId = GeneratedColumn<String>(
    'novel_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _millisecondsMeta = const VerificationMeta(
    'milliseconds',
  );
  late final GeneratedColumn<int> milliseconds = GeneratedColumn<int>(
    'milliseconds',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (milliseconds >= 0)',
  );
  @override
  List<GeneratedColumn> get $columns => [day, sourceId, novelId, milliseconds];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'reading_statistics_books';
  @override
  VerificationContext validateIntegrity(
    Insertable<ReadingStatisticsBook> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('day')) {
      context.handle(
        _dayMeta,
        day.isAcceptableOrUnknown(data['day']!, _dayMeta),
      );
    } else if (isInserting) {
      context.missing(_dayMeta);
    }
    if (data.containsKey('source_id')) {
      context.handle(
        _sourceIdMeta,
        sourceId.isAcceptableOrUnknown(data['source_id']!, _sourceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceIdMeta);
    }
    if (data.containsKey('novel_id')) {
      context.handle(
        _novelIdMeta,
        novelId.isAcceptableOrUnknown(data['novel_id']!, _novelIdMeta),
      );
    } else if (isInserting) {
      context.missing(_novelIdMeta);
    }
    if (data.containsKey('milliseconds')) {
      context.handle(
        _millisecondsMeta,
        milliseconds.isAcceptableOrUnknown(
          data['milliseconds']!,
          _millisecondsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_millisecondsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {day, sourceId, novelId};
  @override
  ReadingStatisticsBook map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ReadingStatisticsBook(
      day: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}day'],
      )!,
      sourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_id'],
      )!,
      novelId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}novel_id'],
      )!,
      milliseconds: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}milliseconds'],
      )!,
    );
  }

  @override
  ReadingStatisticsBooks createAlias(String alias) {
    return ReadingStatisticsBooks(attachedDatabase, alias);
  }

  @override
  List<String> get customConstraints => const [
    'PRIMARY KEY(day, source_id, novel_id)',
  ];
  @override
  bool get dontWriteConstraints => true;
}

class ReadingStatisticsBook extends DataClass
    implements Insertable<ReadingStatisticsBook> {
  final int day;
  final String sourceId;
  final String novelId;
  final int milliseconds;
  const ReadingStatisticsBook({
    required this.day,
    required this.sourceId,
    required this.novelId,
    required this.milliseconds,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['day'] = Variable<int>(day);
    map['source_id'] = Variable<String>(sourceId);
    map['novel_id'] = Variable<String>(novelId);
    map['milliseconds'] = Variable<int>(milliseconds);
    return map;
  }

  ReadingStatisticsBooksCompanion toCompanion(bool nullToAbsent) {
    return ReadingStatisticsBooksCompanion(
      day: Value(day),
      sourceId: Value(sourceId),
      novelId: Value(novelId),
      milliseconds: Value(milliseconds),
    );
  }

  factory ReadingStatisticsBook.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ReadingStatisticsBook(
      day: serializer.fromJson<int>(json['day']),
      sourceId: serializer.fromJson<String>(json['source_id']),
      novelId: serializer.fromJson<String>(json['novel_id']),
      milliseconds: serializer.fromJson<int>(json['milliseconds']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'day': serializer.toJson<int>(day),
      'source_id': serializer.toJson<String>(sourceId),
      'novel_id': serializer.toJson<String>(novelId),
      'milliseconds': serializer.toJson<int>(milliseconds),
    };
  }

  ReadingStatisticsBook copyWith({
    int? day,
    String? sourceId,
    String? novelId,
    int? milliseconds,
  }) => ReadingStatisticsBook(
    day: day ?? this.day,
    sourceId: sourceId ?? this.sourceId,
    novelId: novelId ?? this.novelId,
    milliseconds: milliseconds ?? this.milliseconds,
  );
  ReadingStatisticsBook copyWithCompanion(
    ReadingStatisticsBooksCompanion data,
  ) {
    return ReadingStatisticsBook(
      day: data.day.present ? data.day.value : this.day,
      sourceId: data.sourceId.present ? data.sourceId.value : this.sourceId,
      novelId: data.novelId.present ? data.novelId.value : this.novelId,
      milliseconds: data.milliseconds.present
          ? data.milliseconds.value
          : this.milliseconds,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ReadingStatisticsBook(')
          ..write('day: $day, ')
          ..write('sourceId: $sourceId, ')
          ..write('novelId: $novelId, ')
          ..write('milliseconds: $milliseconds')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(day, sourceId, novelId, milliseconds);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ReadingStatisticsBook &&
          other.day == this.day &&
          other.sourceId == this.sourceId &&
          other.novelId == this.novelId &&
          other.milliseconds == this.milliseconds);
}

class ReadingStatisticsBooksCompanion
    extends UpdateCompanion<ReadingStatisticsBook> {
  final Value<int> day;
  final Value<String> sourceId;
  final Value<String> novelId;
  final Value<int> milliseconds;
  final Value<int> rowid;
  const ReadingStatisticsBooksCompanion({
    this.day = const Value.absent(),
    this.sourceId = const Value.absent(),
    this.novelId = const Value.absent(),
    this.milliseconds = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ReadingStatisticsBooksCompanion.insert({
    required int day,
    required String sourceId,
    required String novelId,
    required int milliseconds,
    this.rowid = const Value.absent(),
  }) : day = Value(day),
       sourceId = Value(sourceId),
       novelId = Value(novelId),
       milliseconds = Value(milliseconds);
  static Insertable<ReadingStatisticsBook> custom({
    Expression<int>? day,
    Expression<String>? sourceId,
    Expression<String>? novelId,
    Expression<int>? milliseconds,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (day != null) 'day': day,
      if (sourceId != null) 'source_id': sourceId,
      if (novelId != null) 'novel_id': novelId,
      if (milliseconds != null) 'milliseconds': milliseconds,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ReadingStatisticsBooksCompanion copyWith({
    Value<int>? day,
    Value<String>? sourceId,
    Value<String>? novelId,
    Value<int>? milliseconds,
    Value<int>? rowid,
  }) {
    return ReadingStatisticsBooksCompanion(
      day: day ?? this.day,
      sourceId: sourceId ?? this.sourceId,
      novelId: novelId ?? this.novelId,
      milliseconds: milliseconds ?? this.milliseconds,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (day.present) {
      map['day'] = Variable<int>(day.value);
    }
    if (sourceId.present) {
      map['source_id'] = Variable<String>(sourceId.value);
    }
    if (novelId.present) {
      map['novel_id'] = Variable<String>(novelId.value);
    }
    if (milliseconds.present) {
      map['milliseconds'] = Variable<int>(milliseconds.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReadingStatisticsBooksCompanion(')
          ..write('day: $day, ')
          ..write('sourceId: $sourceId, ')
          ..write('novelId: $novelId, ')
          ..write('milliseconds: $milliseconds, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class ReadingStatisticsCheckpoints extends Table
    with TableInfo<ReadingStatisticsCheckpoints, ReadingStatisticsCheckpoint> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  ReadingStatisticsCheckpoints(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _sessionIdMeta = const VerificationMeta(
    'sessionId',
  );
  late final GeneratedColumn<String> sessionId = GeneratedColumn<String>(
    'session_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL PRIMARY KEY',
  );
  static const VerificationMeta _sourceIdMeta = const VerificationMeta(
    'sourceId',
  );
  late final GeneratedColumn<String> sourceId = GeneratedColumn<String>(
    'source_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _novelIdMeta = const VerificationMeta(
    'novelId',
  );
  late final GeneratedColumn<String> novelId = GeneratedColumn<String>(
    'novel_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _epochMeta = const VerificationMeta('epoch');
  late final GeneratedColumn<int> epoch = GeneratedColumn<int>(
    'epoch',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _removalGenerationMeta = const VerificationMeta(
    'removalGeneration',
  );
  late final GeneratedColumn<int> removalGeneration = GeneratedColumn<int>(
    'removal_generation',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _sequenceMeta = const VerificationMeta(
    'sequence',
  );
  late final GeneratedColumn<int> sequence = GeneratedColumn<int>(
    'sequence',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL DEFAULT 0 CHECK (sequence >= 0)',
    defaultValue: const CustomExpression('0'),
  );
  static const VerificationMeta _payloadMeta = const VerificationMeta(
    'payload',
  );
  late final GeneratedColumn<String> payload = GeneratedColumn<String>(
    'payload',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL DEFAULT \'\'',
    defaultValue: const CustomExpression('\'\''),
  );
  @override
  List<GeneratedColumn> get $columns => [
    sessionId,
    sourceId,
    novelId,
    epoch,
    removalGeneration,
    sequence,
    payload,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'reading_statistics_checkpoints';
  @override
  VerificationContext validateIntegrity(
    Insertable<ReadingStatisticsCheckpoint> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('session_id')) {
      context.handle(
        _sessionIdMeta,
        sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sessionIdMeta);
    }
    if (data.containsKey('source_id')) {
      context.handle(
        _sourceIdMeta,
        sourceId.isAcceptableOrUnknown(data['source_id']!, _sourceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceIdMeta);
    }
    if (data.containsKey('novel_id')) {
      context.handle(
        _novelIdMeta,
        novelId.isAcceptableOrUnknown(data['novel_id']!, _novelIdMeta),
      );
    } else if (isInserting) {
      context.missing(_novelIdMeta);
    }
    if (data.containsKey('epoch')) {
      context.handle(
        _epochMeta,
        epoch.isAcceptableOrUnknown(data['epoch']!, _epochMeta),
      );
    } else if (isInserting) {
      context.missing(_epochMeta);
    }
    if (data.containsKey('removal_generation')) {
      context.handle(
        _removalGenerationMeta,
        removalGeneration.isAcceptableOrUnknown(
          data['removal_generation']!,
          _removalGenerationMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_removalGenerationMeta);
    }
    if (data.containsKey('sequence')) {
      context.handle(
        _sequenceMeta,
        sequence.isAcceptableOrUnknown(data['sequence']!, _sequenceMeta),
      );
    }
    if (data.containsKey('payload')) {
      context.handle(
        _payloadMeta,
        payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {sessionId};
  @override
  ReadingStatisticsCheckpoint map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ReadingStatisticsCheckpoint(
      sessionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}session_id'],
      )!,
      sourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_id'],
      )!,
      novelId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}novel_id'],
      )!,
      epoch: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}epoch'],
      )!,
      removalGeneration: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}removal_generation'],
      )!,
      sequence: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sequence'],
      )!,
      payload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload'],
      )!,
    );
  }

  @override
  ReadingStatisticsCheckpoints createAlias(String alias) {
    return ReadingStatisticsCheckpoints(attachedDatabase, alias);
  }

  @override
  bool get dontWriteConstraints => true;
}

class ReadingStatisticsCheckpoint extends DataClass
    implements Insertable<ReadingStatisticsCheckpoint> {
  final String sessionId;
  final String sourceId;
  final String novelId;
  final int epoch;
  final int removalGeneration;
  final int sequence;
  final String payload;
  const ReadingStatisticsCheckpoint({
    required this.sessionId,
    required this.sourceId,
    required this.novelId,
    required this.epoch,
    required this.removalGeneration,
    required this.sequence,
    required this.payload,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['session_id'] = Variable<String>(sessionId);
    map['source_id'] = Variable<String>(sourceId);
    map['novel_id'] = Variable<String>(novelId);
    map['epoch'] = Variable<int>(epoch);
    map['removal_generation'] = Variable<int>(removalGeneration);
    map['sequence'] = Variable<int>(sequence);
    map['payload'] = Variable<String>(payload);
    return map;
  }

  ReadingStatisticsCheckpointsCompanion toCompanion(bool nullToAbsent) {
    return ReadingStatisticsCheckpointsCompanion(
      sessionId: Value(sessionId),
      sourceId: Value(sourceId),
      novelId: Value(novelId),
      epoch: Value(epoch),
      removalGeneration: Value(removalGeneration),
      sequence: Value(sequence),
      payload: Value(payload),
    );
  }

  factory ReadingStatisticsCheckpoint.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ReadingStatisticsCheckpoint(
      sessionId: serializer.fromJson<String>(json['session_id']),
      sourceId: serializer.fromJson<String>(json['source_id']),
      novelId: serializer.fromJson<String>(json['novel_id']),
      epoch: serializer.fromJson<int>(json['epoch']),
      removalGeneration: serializer.fromJson<int>(json['removal_generation']),
      sequence: serializer.fromJson<int>(json['sequence']),
      payload: serializer.fromJson<String>(json['payload']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'session_id': serializer.toJson<String>(sessionId),
      'source_id': serializer.toJson<String>(sourceId),
      'novel_id': serializer.toJson<String>(novelId),
      'epoch': serializer.toJson<int>(epoch),
      'removal_generation': serializer.toJson<int>(removalGeneration),
      'sequence': serializer.toJson<int>(sequence),
      'payload': serializer.toJson<String>(payload),
    };
  }

  ReadingStatisticsCheckpoint copyWith({
    String? sessionId,
    String? sourceId,
    String? novelId,
    int? epoch,
    int? removalGeneration,
    int? sequence,
    String? payload,
  }) => ReadingStatisticsCheckpoint(
    sessionId: sessionId ?? this.sessionId,
    sourceId: sourceId ?? this.sourceId,
    novelId: novelId ?? this.novelId,
    epoch: epoch ?? this.epoch,
    removalGeneration: removalGeneration ?? this.removalGeneration,
    sequence: sequence ?? this.sequence,
    payload: payload ?? this.payload,
  );
  ReadingStatisticsCheckpoint copyWithCompanion(
    ReadingStatisticsCheckpointsCompanion data,
  ) {
    return ReadingStatisticsCheckpoint(
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      sourceId: data.sourceId.present ? data.sourceId.value : this.sourceId,
      novelId: data.novelId.present ? data.novelId.value : this.novelId,
      epoch: data.epoch.present ? data.epoch.value : this.epoch,
      removalGeneration: data.removalGeneration.present
          ? data.removalGeneration.value
          : this.removalGeneration,
      sequence: data.sequence.present ? data.sequence.value : this.sequence,
      payload: data.payload.present ? data.payload.value : this.payload,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ReadingStatisticsCheckpoint(')
          ..write('sessionId: $sessionId, ')
          ..write('sourceId: $sourceId, ')
          ..write('novelId: $novelId, ')
          ..write('epoch: $epoch, ')
          ..write('removalGeneration: $removalGeneration, ')
          ..write('sequence: $sequence, ')
          ..write('payload: $payload')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    sessionId,
    sourceId,
    novelId,
    epoch,
    removalGeneration,
    sequence,
    payload,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ReadingStatisticsCheckpoint &&
          other.sessionId == this.sessionId &&
          other.sourceId == this.sourceId &&
          other.novelId == this.novelId &&
          other.epoch == this.epoch &&
          other.removalGeneration == this.removalGeneration &&
          other.sequence == this.sequence &&
          other.payload == this.payload);
}

class ReadingStatisticsCheckpointsCompanion
    extends UpdateCompanion<ReadingStatisticsCheckpoint> {
  final Value<String> sessionId;
  final Value<String> sourceId;
  final Value<String> novelId;
  final Value<int> epoch;
  final Value<int> removalGeneration;
  final Value<int> sequence;
  final Value<String> payload;
  final Value<int> rowid;
  const ReadingStatisticsCheckpointsCompanion({
    this.sessionId = const Value.absent(),
    this.sourceId = const Value.absent(),
    this.novelId = const Value.absent(),
    this.epoch = const Value.absent(),
    this.removalGeneration = const Value.absent(),
    this.sequence = const Value.absent(),
    this.payload = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ReadingStatisticsCheckpointsCompanion.insert({
    required String sessionId,
    required String sourceId,
    required String novelId,
    required int epoch,
    required int removalGeneration,
    this.sequence = const Value.absent(),
    this.payload = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : sessionId = Value(sessionId),
       sourceId = Value(sourceId),
       novelId = Value(novelId),
       epoch = Value(epoch),
       removalGeneration = Value(removalGeneration);
  static Insertable<ReadingStatisticsCheckpoint> custom({
    Expression<String>? sessionId,
    Expression<String>? sourceId,
    Expression<String>? novelId,
    Expression<int>? epoch,
    Expression<int>? removalGeneration,
    Expression<int>? sequence,
    Expression<String>? payload,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (sessionId != null) 'session_id': sessionId,
      if (sourceId != null) 'source_id': sourceId,
      if (novelId != null) 'novel_id': novelId,
      if (epoch != null) 'epoch': epoch,
      if (removalGeneration != null) 'removal_generation': removalGeneration,
      if (sequence != null) 'sequence': sequence,
      if (payload != null) 'payload': payload,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ReadingStatisticsCheckpointsCompanion copyWith({
    Value<String>? sessionId,
    Value<String>? sourceId,
    Value<String>? novelId,
    Value<int>? epoch,
    Value<int>? removalGeneration,
    Value<int>? sequence,
    Value<String>? payload,
    Value<int>? rowid,
  }) {
    return ReadingStatisticsCheckpointsCompanion(
      sessionId: sessionId ?? this.sessionId,
      sourceId: sourceId ?? this.sourceId,
      novelId: novelId ?? this.novelId,
      epoch: epoch ?? this.epoch,
      removalGeneration: removalGeneration ?? this.removalGeneration,
      sequence: sequence ?? this.sequence,
      payload: payload ?? this.payload,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (sessionId.present) {
      map['session_id'] = Variable<String>(sessionId.value);
    }
    if (sourceId.present) {
      map['source_id'] = Variable<String>(sourceId.value);
    }
    if (novelId.present) {
      map['novel_id'] = Variable<String>(novelId.value);
    }
    if (epoch.present) {
      map['epoch'] = Variable<int>(epoch.value);
    }
    if (removalGeneration.present) {
      map['removal_generation'] = Variable<int>(removalGeneration.value);
    }
    if (sequence.present) {
      map['sequence'] = Variable<int>(sequence.value);
    }
    if (payload.present) {
      map['payload'] = Variable<String>(payload.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReadingStatisticsCheckpointsCompanion(')
          ..write('sessionId: $sessionId, ')
          ..write('sourceId: $sourceId, ')
          ..write('novelId: $novelId, ')
          ..write('epoch: $epoch, ')
          ..write('removalGeneration: $removalGeneration, ')
          ..write('sequence: $sequence, ')
          ..write('payload: $payload, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$UserDatabase extends GeneratedDatabase {
  _$UserDatabase(QueryExecutor e) : super(e);
  $UserDatabaseManager get managers => $UserDatabaseManager(this);
  late final Bookshelf bookshelf = Bookshelf(this);
  late final Index bookshelfAdded = Index(
    'bookshelf_added',
    'CREATE INDEX bookshelf_added ON bookshelf (added_at DESC)',
  );
  late final ProgressSessions progressSessions = ProgressSessions(this);
  late final ReadingProgress readingProgress = ReadingProgress(this);
  late final Index progressRecent = Index(
    'progress_recent',
    'CREATE INDEX progress_recent ON reading_progress (last_read_at DESC)',
  );
  late final PrefetchChoices prefetchChoices = PrefetchChoices(this);
  late final PrefetchSettings prefetchSettings = PrefetchSettings(this);
  late final LocalBooks localBooks = LocalBooks(this);
  late final LocalChapterRevisions localChapterRevisions =
      LocalChapterRevisions(this);
  late final ProgressCatalogs progressCatalogs = ProgressCatalogs(this);
  late final LocalReparseAttempts localReparseAttempts = LocalReparseAttempts(
    this,
  );
  late final BookmarkVersions bookmarkVersions = BookmarkVersions(this);
  late final UserBookmarks userBookmarks = UserBookmarks(this);
  late final Index bookmarksBook = Index(
    'bookmarks_book',
    'CREATE INDEX bookmarks_book ON user_bookmarks (source_id, novel_id, created_at DESC)',
  );
  late final ReadingStatisticsState readingStatisticsState =
      ReadingStatisticsState(this);
  late final ReadingStatisticsDays readingStatisticsDays =
      ReadingStatisticsDays(this);
  late final ReadingStatisticsBooks readingStatisticsBooks =
      ReadingStatisticsBooks(this);
  late final Index statisticsBook = Index(
    'statistics_book',
    'CREATE INDEX statistics_book ON reading_statistics_books (source_id, novel_id)',
  );
  late final ReadingStatisticsCheckpoints readingStatisticsCheckpoints =
      ReadingStatisticsCheckpoints(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    bookshelf,
    bookshelfAdded,
    progressSessions,
    readingProgress,
    progressRecent,
    prefetchChoices,
    prefetchSettings,
    localBooks,
    localChapterRevisions,
    progressCatalogs,
    localReparseAttempts,
    bookmarkVersions,
    userBookmarks,
    bookmarksBook,
    readingStatisticsState,
    readingStatisticsDays,
    readingStatisticsBooks,
    statisticsBook,
    readingStatisticsCheckpoints,
  ];
}

typedef $BookshelfCreateCompanionBuilder =
    BookshelfCompanion Function({
      required String sourceId,
      required String novelId,
      required String summaryJson,
      required int addedAt,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $BookshelfUpdateCompanionBuilder =
    BookshelfCompanion Function({
      Value<String> sourceId,
      Value<String> novelId,
      Value<String> summaryJson,
      Value<int> addedAt,
      Value<int> updatedAt,
      Value<int> rowid,
    });

class $BookshelfFilterComposer extends Composer<_$UserDatabase, Bookshelf> {
  $BookshelfFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get novelId => $composableBuilder(
    column: $table.novelId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get summaryJson => $composableBuilder(
    column: $table.summaryJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $BookshelfOrderingComposer extends Composer<_$UserDatabase, Bookshelf> {
  $BookshelfOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get novelId => $composableBuilder(
    column: $table.novelId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get summaryJson => $composableBuilder(
    column: $table.summaryJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $BookshelfAnnotationComposer extends Composer<_$UserDatabase, Bookshelf> {
  $BookshelfAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get sourceId =>
      $composableBuilder(column: $table.sourceId, builder: (column) => column);

  GeneratedColumn<String> get novelId =>
      $composableBuilder(column: $table.novelId, builder: (column) => column);

  GeneratedColumn<String> get summaryJson => $composableBuilder(
    column: $table.summaryJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get addedAt =>
      $composableBuilder(column: $table.addedAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $BookshelfTableManager
    extends
        RootTableManager<
          _$UserDatabase,
          Bookshelf,
          BookshelfData,
          $BookshelfFilterComposer,
          $BookshelfOrderingComposer,
          $BookshelfAnnotationComposer,
          $BookshelfCreateCompanionBuilder,
          $BookshelfUpdateCompanionBuilder,
          (
            BookshelfData,
            BaseReferences<_$UserDatabase, Bookshelf, BookshelfData>,
          ),
          BookshelfData,
          PrefetchHooks Function()
        > {
  $BookshelfTableManager(_$UserDatabase db, Bookshelf table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $BookshelfFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $BookshelfOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $BookshelfAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> sourceId = const Value.absent(),
                Value<String> novelId = const Value.absent(),
                Value<String> summaryJson = const Value.absent(),
                Value<int> addedAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BookshelfCompanion(
                sourceId: sourceId,
                novelId: novelId,
                summaryJson: summaryJson,
                addedAt: addedAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String sourceId,
                required String novelId,
                required String summaryJson,
                required int addedAt,
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => BookshelfCompanion.insert(
                sourceId: sourceId,
                novelId: novelId,
                summaryJson: summaryJson,
                addedAt: addedAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $BookshelfProcessedTableManager =
    ProcessedTableManager<
      _$UserDatabase,
      Bookshelf,
      BookshelfData,
      $BookshelfFilterComposer,
      $BookshelfOrderingComposer,
      $BookshelfAnnotationComposer,
      $BookshelfCreateCompanionBuilder,
      $BookshelfUpdateCompanionBuilder,
      (BookshelfData, BaseReferences<_$UserDatabase, Bookshelf, BookshelfData>),
      BookshelfData,
      PrefetchHooks Function()
    >;
typedef $ProgressSessionsCreateCompanionBuilder =
    ProgressSessionsCompanion Function({
      required String sourceId,
      required String novelId,
      required int generation,
      Value<int> sequence,
      Value<int> removalGeneration,
      Value<int> rowid,
    });
typedef $ProgressSessionsUpdateCompanionBuilder =
    ProgressSessionsCompanion Function({
      Value<String> sourceId,
      Value<String> novelId,
      Value<int> generation,
      Value<int> sequence,
      Value<int> removalGeneration,
      Value<int> rowid,
    });

class $ProgressSessionsFilterComposer
    extends Composer<_$UserDatabase, ProgressSessions> {
  $ProgressSessionsFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get novelId => $composableBuilder(
    column: $table.novelId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get generation => $composableBuilder(
    column: $table.generation,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sequence => $composableBuilder(
    column: $table.sequence,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get removalGeneration => $composableBuilder(
    column: $table.removalGeneration,
    builder: (column) => ColumnFilters(column),
  );
}

class $ProgressSessionsOrderingComposer
    extends Composer<_$UserDatabase, ProgressSessions> {
  $ProgressSessionsOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get novelId => $composableBuilder(
    column: $table.novelId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get generation => $composableBuilder(
    column: $table.generation,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sequence => $composableBuilder(
    column: $table.sequence,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get removalGeneration => $composableBuilder(
    column: $table.removalGeneration,
    builder: (column) => ColumnOrderings(column),
  );
}

class $ProgressSessionsAnnotationComposer
    extends Composer<_$UserDatabase, ProgressSessions> {
  $ProgressSessionsAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get sourceId =>
      $composableBuilder(column: $table.sourceId, builder: (column) => column);

  GeneratedColumn<String> get novelId =>
      $composableBuilder(column: $table.novelId, builder: (column) => column);

  GeneratedColumn<int> get generation => $composableBuilder(
    column: $table.generation,
    builder: (column) => column,
  );

  GeneratedColumn<int> get sequence =>
      $composableBuilder(column: $table.sequence, builder: (column) => column);

  GeneratedColumn<int> get removalGeneration => $composableBuilder(
    column: $table.removalGeneration,
    builder: (column) => column,
  );
}

class $ProgressSessionsTableManager
    extends
        RootTableManager<
          _$UserDatabase,
          ProgressSessions,
          ProgressSession,
          $ProgressSessionsFilterComposer,
          $ProgressSessionsOrderingComposer,
          $ProgressSessionsAnnotationComposer,
          $ProgressSessionsCreateCompanionBuilder,
          $ProgressSessionsUpdateCompanionBuilder,
          (
            ProgressSession,
            BaseReferences<_$UserDatabase, ProgressSessions, ProgressSession>,
          ),
          ProgressSession,
          PrefetchHooks Function()
        > {
  $ProgressSessionsTableManager(_$UserDatabase db, ProgressSessions table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $ProgressSessionsFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $ProgressSessionsOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $ProgressSessionsAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> sourceId = const Value.absent(),
                Value<String> novelId = const Value.absent(),
                Value<int> generation = const Value.absent(),
                Value<int> sequence = const Value.absent(),
                Value<int> removalGeneration = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProgressSessionsCompanion(
                sourceId: sourceId,
                novelId: novelId,
                generation: generation,
                sequence: sequence,
                removalGeneration: removalGeneration,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String sourceId,
                required String novelId,
                required int generation,
                Value<int> sequence = const Value.absent(),
                Value<int> removalGeneration = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProgressSessionsCompanion.insert(
                sourceId: sourceId,
                novelId: novelId,
                generation: generation,
                sequence: sequence,
                removalGeneration: removalGeneration,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $ProgressSessionsProcessedTableManager =
    ProcessedTableManager<
      _$UserDatabase,
      ProgressSessions,
      ProgressSession,
      $ProgressSessionsFilterComposer,
      $ProgressSessionsOrderingComposer,
      $ProgressSessionsAnnotationComposer,
      $ProgressSessionsCreateCompanionBuilder,
      $ProgressSessionsUpdateCompanionBuilder,
      (
        ProgressSession,
        BaseReferences<_$UserDatabase, ProgressSessions, ProgressSession>,
      ),
      ProgressSession,
      PrefetchHooks Function()
    >;
typedef $ReadingProgressCreateCompanionBuilder =
    ReadingProgressCompanion Function({
      required String sourceId,
      required String novelId,
      required String chapterId,
      required String summaryJson,
      required int chapterOrdinal,
      required String catalogRevision,
      required String contentRevision,
      required String blockKey,
      required int blockIndex,
      required double blockFraction,
      required double chapterFraction,
      Value<String?> bookProgress,
      required int completed,
      Value<double?> pixelOffset,
      Value<String?> layoutKey,
      required int positionVersion,
      required int lastReadAt,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $ReadingProgressUpdateCompanionBuilder =
    ReadingProgressCompanion Function({
      Value<String> sourceId,
      Value<String> novelId,
      Value<String> chapterId,
      Value<String> summaryJson,
      Value<int> chapterOrdinal,
      Value<String> catalogRevision,
      Value<String> contentRevision,
      Value<String> blockKey,
      Value<int> blockIndex,
      Value<double> blockFraction,
      Value<double> chapterFraction,
      Value<String?> bookProgress,
      Value<int> completed,
      Value<double?> pixelOffset,
      Value<String?> layoutKey,
      Value<int> positionVersion,
      Value<int> lastReadAt,
      Value<int> updatedAt,
      Value<int> rowid,
    });

class $ReadingProgressFilterComposer
    extends Composer<_$UserDatabase, ReadingProgress> {
  $ReadingProgressFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get novelId => $composableBuilder(
    column: $table.novelId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get chapterId => $composableBuilder(
    column: $table.chapterId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get summaryJson => $composableBuilder(
    column: $table.summaryJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get chapterOrdinal => $composableBuilder(
    column: $table.chapterOrdinal,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get catalogRevision => $composableBuilder(
    column: $table.catalogRevision,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get contentRevision => $composableBuilder(
    column: $table.contentRevision,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get blockKey => $composableBuilder(
    column: $table.blockKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get blockIndex => $composableBuilder(
    column: $table.blockIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get blockFraction => $composableBuilder(
    column: $table.blockFraction,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get chapterFraction => $composableBuilder(
    column: $table.chapterFraction,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get bookProgress => $composableBuilder(
    column: $table.bookProgress,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get completed => $composableBuilder(
    column: $table.completed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get pixelOffset => $composableBuilder(
    column: $table.pixelOffset,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get layoutKey => $composableBuilder(
    column: $table.layoutKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get positionVersion => $composableBuilder(
    column: $table.positionVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastReadAt => $composableBuilder(
    column: $table.lastReadAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $ReadingProgressOrderingComposer
    extends Composer<_$UserDatabase, ReadingProgress> {
  $ReadingProgressOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get novelId => $composableBuilder(
    column: $table.novelId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get chapterId => $composableBuilder(
    column: $table.chapterId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get summaryJson => $composableBuilder(
    column: $table.summaryJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get chapterOrdinal => $composableBuilder(
    column: $table.chapterOrdinal,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get catalogRevision => $composableBuilder(
    column: $table.catalogRevision,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get contentRevision => $composableBuilder(
    column: $table.contentRevision,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get blockKey => $composableBuilder(
    column: $table.blockKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get blockIndex => $composableBuilder(
    column: $table.blockIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get blockFraction => $composableBuilder(
    column: $table.blockFraction,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get chapterFraction => $composableBuilder(
    column: $table.chapterFraction,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bookProgress => $composableBuilder(
    column: $table.bookProgress,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get completed => $composableBuilder(
    column: $table.completed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get pixelOffset => $composableBuilder(
    column: $table.pixelOffset,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get layoutKey => $composableBuilder(
    column: $table.layoutKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get positionVersion => $composableBuilder(
    column: $table.positionVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastReadAt => $composableBuilder(
    column: $table.lastReadAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $ReadingProgressAnnotationComposer
    extends Composer<_$UserDatabase, ReadingProgress> {
  $ReadingProgressAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get sourceId =>
      $composableBuilder(column: $table.sourceId, builder: (column) => column);

  GeneratedColumn<String> get novelId =>
      $composableBuilder(column: $table.novelId, builder: (column) => column);

  GeneratedColumn<String> get chapterId =>
      $composableBuilder(column: $table.chapterId, builder: (column) => column);

  GeneratedColumn<String> get summaryJson => $composableBuilder(
    column: $table.summaryJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get chapterOrdinal => $composableBuilder(
    column: $table.chapterOrdinal,
    builder: (column) => column,
  );

  GeneratedColumn<String> get catalogRevision => $composableBuilder(
    column: $table.catalogRevision,
    builder: (column) => column,
  );

  GeneratedColumn<String> get contentRevision => $composableBuilder(
    column: $table.contentRevision,
    builder: (column) => column,
  );

  GeneratedColumn<String> get blockKey =>
      $composableBuilder(column: $table.blockKey, builder: (column) => column);

  GeneratedColumn<int> get blockIndex => $composableBuilder(
    column: $table.blockIndex,
    builder: (column) => column,
  );

  GeneratedColumn<double> get blockFraction => $composableBuilder(
    column: $table.blockFraction,
    builder: (column) => column,
  );

  GeneratedColumn<double> get chapterFraction => $composableBuilder(
    column: $table.chapterFraction,
    builder: (column) => column,
  );

  GeneratedColumn<String> get bookProgress => $composableBuilder(
    column: $table.bookProgress,
    builder: (column) => column,
  );

  GeneratedColumn<int> get completed =>
      $composableBuilder(column: $table.completed, builder: (column) => column);

  GeneratedColumn<double> get pixelOffset => $composableBuilder(
    column: $table.pixelOffset,
    builder: (column) => column,
  );

  GeneratedColumn<String> get layoutKey =>
      $composableBuilder(column: $table.layoutKey, builder: (column) => column);

  GeneratedColumn<int> get positionVersion => $composableBuilder(
    column: $table.positionVersion,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lastReadAt => $composableBuilder(
    column: $table.lastReadAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $ReadingProgressTableManager
    extends
        RootTableManager<
          _$UserDatabase,
          ReadingProgress,
          ReadingProgressData,
          $ReadingProgressFilterComposer,
          $ReadingProgressOrderingComposer,
          $ReadingProgressAnnotationComposer,
          $ReadingProgressCreateCompanionBuilder,
          $ReadingProgressUpdateCompanionBuilder,
          (
            ReadingProgressData,
            BaseReferences<
              _$UserDatabase,
              ReadingProgress,
              ReadingProgressData
            >,
          ),
          ReadingProgressData,
          PrefetchHooks Function()
        > {
  $ReadingProgressTableManager(_$UserDatabase db, ReadingProgress table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $ReadingProgressFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $ReadingProgressOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $ReadingProgressAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> sourceId = const Value.absent(),
                Value<String> novelId = const Value.absent(),
                Value<String> chapterId = const Value.absent(),
                Value<String> summaryJson = const Value.absent(),
                Value<int> chapterOrdinal = const Value.absent(),
                Value<String> catalogRevision = const Value.absent(),
                Value<String> contentRevision = const Value.absent(),
                Value<String> blockKey = const Value.absent(),
                Value<int> blockIndex = const Value.absent(),
                Value<double> blockFraction = const Value.absent(),
                Value<double> chapterFraction = const Value.absent(),
                Value<String?> bookProgress = const Value.absent(),
                Value<int> completed = const Value.absent(),
                Value<double?> pixelOffset = const Value.absent(),
                Value<String?> layoutKey = const Value.absent(),
                Value<int> positionVersion = const Value.absent(),
                Value<int> lastReadAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ReadingProgressCompanion(
                sourceId: sourceId,
                novelId: novelId,
                chapterId: chapterId,
                summaryJson: summaryJson,
                chapterOrdinal: chapterOrdinal,
                catalogRevision: catalogRevision,
                contentRevision: contentRevision,
                blockKey: blockKey,
                blockIndex: blockIndex,
                blockFraction: blockFraction,
                chapterFraction: chapterFraction,
                bookProgress: bookProgress,
                completed: completed,
                pixelOffset: pixelOffset,
                layoutKey: layoutKey,
                positionVersion: positionVersion,
                lastReadAt: lastReadAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String sourceId,
                required String novelId,
                required String chapterId,
                required String summaryJson,
                required int chapterOrdinal,
                required String catalogRevision,
                required String contentRevision,
                required String blockKey,
                required int blockIndex,
                required double blockFraction,
                required double chapterFraction,
                Value<String?> bookProgress = const Value.absent(),
                required int completed,
                Value<double?> pixelOffset = const Value.absent(),
                Value<String?> layoutKey = const Value.absent(),
                required int positionVersion,
                required int lastReadAt,
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => ReadingProgressCompanion.insert(
                sourceId: sourceId,
                novelId: novelId,
                chapterId: chapterId,
                summaryJson: summaryJson,
                chapterOrdinal: chapterOrdinal,
                catalogRevision: catalogRevision,
                contentRevision: contentRevision,
                blockKey: blockKey,
                blockIndex: blockIndex,
                blockFraction: blockFraction,
                chapterFraction: chapterFraction,
                bookProgress: bookProgress,
                completed: completed,
                pixelOffset: pixelOffset,
                layoutKey: layoutKey,
                positionVersion: positionVersion,
                lastReadAt: lastReadAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $ReadingProgressProcessedTableManager =
    ProcessedTableManager<
      _$UserDatabase,
      ReadingProgress,
      ReadingProgressData,
      $ReadingProgressFilterComposer,
      $ReadingProgressOrderingComposer,
      $ReadingProgressAnnotationComposer,
      $ReadingProgressCreateCompanionBuilder,
      $ReadingProgressUpdateCompanionBuilder,
      (
        ReadingProgressData,
        BaseReferences<_$UserDatabase, ReadingProgress, ReadingProgressData>,
      ),
      ReadingProgressData,
      PrefetchHooks Function()
    >;
typedef $PrefetchChoicesCreateCompanionBuilder =
    PrefetchChoicesCompanion Function({
      required String sourceId,
      required String novelId,
      required String chapterId,
      Value<String?> targetId,
      Value<int> rowid,
    });
typedef $PrefetchChoicesUpdateCompanionBuilder =
    PrefetchChoicesCompanion Function({
      Value<String> sourceId,
      Value<String> novelId,
      Value<String> chapterId,
      Value<String?> targetId,
      Value<int> rowid,
    });

class $PrefetchChoicesFilterComposer
    extends Composer<_$UserDatabase, PrefetchChoices> {
  $PrefetchChoicesFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get novelId => $composableBuilder(
    column: $table.novelId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get chapterId => $composableBuilder(
    column: $table.chapterId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get targetId => $composableBuilder(
    column: $table.targetId,
    builder: (column) => ColumnFilters(column),
  );
}

class $PrefetchChoicesOrderingComposer
    extends Composer<_$UserDatabase, PrefetchChoices> {
  $PrefetchChoicesOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get novelId => $composableBuilder(
    column: $table.novelId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get chapterId => $composableBuilder(
    column: $table.chapterId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get targetId => $composableBuilder(
    column: $table.targetId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $PrefetchChoicesAnnotationComposer
    extends Composer<_$UserDatabase, PrefetchChoices> {
  $PrefetchChoicesAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get sourceId =>
      $composableBuilder(column: $table.sourceId, builder: (column) => column);

  GeneratedColumn<String> get novelId =>
      $composableBuilder(column: $table.novelId, builder: (column) => column);

  GeneratedColumn<String> get chapterId =>
      $composableBuilder(column: $table.chapterId, builder: (column) => column);

  GeneratedColumn<String> get targetId =>
      $composableBuilder(column: $table.targetId, builder: (column) => column);
}

class $PrefetchChoicesTableManager
    extends
        RootTableManager<
          _$UserDatabase,
          PrefetchChoices,
          PrefetchChoice,
          $PrefetchChoicesFilterComposer,
          $PrefetchChoicesOrderingComposer,
          $PrefetchChoicesAnnotationComposer,
          $PrefetchChoicesCreateCompanionBuilder,
          $PrefetchChoicesUpdateCompanionBuilder,
          (
            PrefetchChoice,
            BaseReferences<_$UserDatabase, PrefetchChoices, PrefetchChoice>,
          ),
          PrefetchChoice,
          PrefetchHooks Function()
        > {
  $PrefetchChoicesTableManager(_$UserDatabase db, PrefetchChoices table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $PrefetchChoicesFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $PrefetchChoicesOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $PrefetchChoicesAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> sourceId = const Value.absent(),
                Value<String> novelId = const Value.absent(),
                Value<String> chapterId = const Value.absent(),
                Value<String?> targetId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PrefetchChoicesCompanion(
                sourceId: sourceId,
                novelId: novelId,
                chapterId: chapterId,
                targetId: targetId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String sourceId,
                required String novelId,
                required String chapterId,
                Value<String?> targetId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PrefetchChoicesCompanion.insert(
                sourceId: sourceId,
                novelId: novelId,
                chapterId: chapterId,
                targetId: targetId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $PrefetchChoicesProcessedTableManager =
    ProcessedTableManager<
      _$UserDatabase,
      PrefetchChoices,
      PrefetchChoice,
      $PrefetchChoicesFilterComposer,
      $PrefetchChoicesOrderingComposer,
      $PrefetchChoicesAnnotationComposer,
      $PrefetchChoicesCreateCompanionBuilder,
      $PrefetchChoicesUpdateCompanionBuilder,
      (
        PrefetchChoice,
        BaseReferences<_$UserDatabase, PrefetchChoices, PrefetchChoice>,
      ),
      PrefetchChoice,
      PrefetchHooks Function()
    >;
typedef $PrefetchSettingsCreateCompanionBuilder =
    PrefetchSettingsCompanion Function({
      Value<int> id,
      required int currentEnabled,
      required int nextEnabled,
      Value<int> autoNoticePending,
    });
typedef $PrefetchSettingsUpdateCompanionBuilder =
    PrefetchSettingsCompanion Function({
      Value<int> id,
      Value<int> currentEnabled,
      Value<int> nextEnabled,
      Value<int> autoNoticePending,
    });

class $PrefetchSettingsFilterComposer
    extends Composer<_$UserDatabase, PrefetchSettings> {
  $PrefetchSettingsFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get currentEnabled => $composableBuilder(
    column: $table.currentEnabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get nextEnabled => $composableBuilder(
    column: $table.nextEnabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get autoNoticePending => $composableBuilder(
    column: $table.autoNoticePending,
    builder: (column) => ColumnFilters(column),
  );
}

class $PrefetchSettingsOrderingComposer
    extends Composer<_$UserDatabase, PrefetchSettings> {
  $PrefetchSettingsOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get currentEnabled => $composableBuilder(
    column: $table.currentEnabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get nextEnabled => $composableBuilder(
    column: $table.nextEnabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get autoNoticePending => $composableBuilder(
    column: $table.autoNoticePending,
    builder: (column) => ColumnOrderings(column),
  );
}

class $PrefetchSettingsAnnotationComposer
    extends Composer<_$UserDatabase, PrefetchSettings> {
  $PrefetchSettingsAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get currentEnabled => $composableBuilder(
    column: $table.currentEnabled,
    builder: (column) => column,
  );

  GeneratedColumn<int> get nextEnabled => $composableBuilder(
    column: $table.nextEnabled,
    builder: (column) => column,
  );

  GeneratedColumn<int> get autoNoticePending => $composableBuilder(
    column: $table.autoNoticePending,
    builder: (column) => column,
  );
}

class $PrefetchSettingsTableManager
    extends
        RootTableManager<
          _$UserDatabase,
          PrefetchSettings,
          PrefetchSetting,
          $PrefetchSettingsFilterComposer,
          $PrefetchSettingsOrderingComposer,
          $PrefetchSettingsAnnotationComposer,
          $PrefetchSettingsCreateCompanionBuilder,
          $PrefetchSettingsUpdateCompanionBuilder,
          (
            PrefetchSetting,
            BaseReferences<_$UserDatabase, PrefetchSettings, PrefetchSetting>,
          ),
          PrefetchSetting,
          PrefetchHooks Function()
        > {
  $PrefetchSettingsTableManager(_$UserDatabase db, PrefetchSettings table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $PrefetchSettingsFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $PrefetchSettingsOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $PrefetchSettingsAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> currentEnabled = const Value.absent(),
                Value<int> nextEnabled = const Value.absent(),
                Value<int> autoNoticePending = const Value.absent(),
              }) => PrefetchSettingsCompanion(
                id: id,
                currentEnabled: currentEnabled,
                nextEnabled: nextEnabled,
                autoNoticePending: autoNoticePending,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int currentEnabled,
                required int nextEnabled,
                Value<int> autoNoticePending = const Value.absent(),
              }) => PrefetchSettingsCompanion.insert(
                id: id,
                currentEnabled: currentEnabled,
                nextEnabled: nextEnabled,
                autoNoticePending: autoNoticePending,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $PrefetchSettingsProcessedTableManager =
    ProcessedTableManager<
      _$UserDatabase,
      PrefetchSettings,
      PrefetchSetting,
      $PrefetchSettingsFilterComposer,
      $PrefetchSettingsOrderingComposer,
      $PrefetchSettingsAnnotationComposer,
      $PrefetchSettingsCreateCompanionBuilder,
      $PrefetchSettingsUpdateCompanionBuilder,
      (
        PrefetchSetting,
        BaseReferences<_$UserDatabase, PrefetchSettings, PrefetchSetting>,
      ),
      PrefetchSetting,
      PrefetchHooks Function()
    >;
typedef $LocalBooksCreateCompanionBuilder =
    LocalBooksCompanion Function({
      required String digest,
      required String format,
      required String title,
      required int importedAt,
      required String manifestHash,
      Value<String?> activeBundle,
      Value<int> parserVersion,
      Value<int> maintenance,
      Value<int> rowid,
    });
typedef $LocalBooksUpdateCompanionBuilder =
    LocalBooksCompanion Function({
      Value<String> digest,
      Value<String> format,
      Value<String> title,
      Value<int> importedAt,
      Value<String> manifestHash,
      Value<String?> activeBundle,
      Value<int> parserVersion,
      Value<int> maintenance,
      Value<int> rowid,
    });

class $LocalBooksFilterComposer extends Composer<_$UserDatabase, LocalBooks> {
  $LocalBooksFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get digest => $composableBuilder(
    column: $table.digest,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get format => $composableBuilder(
    column: $table.format,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get importedAt => $composableBuilder(
    column: $table.importedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get manifestHash => $composableBuilder(
    column: $table.manifestHash,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get activeBundle => $composableBuilder(
    column: $table.activeBundle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get parserVersion => $composableBuilder(
    column: $table.parserVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get maintenance => $composableBuilder(
    column: $table.maintenance,
    builder: (column) => ColumnFilters(column),
  );
}

class $LocalBooksOrderingComposer extends Composer<_$UserDatabase, LocalBooks> {
  $LocalBooksOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get digest => $composableBuilder(
    column: $table.digest,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get format => $composableBuilder(
    column: $table.format,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get importedAt => $composableBuilder(
    column: $table.importedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get manifestHash => $composableBuilder(
    column: $table.manifestHash,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get activeBundle => $composableBuilder(
    column: $table.activeBundle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get parserVersion => $composableBuilder(
    column: $table.parserVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get maintenance => $composableBuilder(
    column: $table.maintenance,
    builder: (column) => ColumnOrderings(column),
  );
}

class $LocalBooksAnnotationComposer
    extends Composer<_$UserDatabase, LocalBooks> {
  $LocalBooksAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get digest =>
      $composableBuilder(column: $table.digest, builder: (column) => column);

  GeneratedColumn<String> get format =>
      $composableBuilder(column: $table.format, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<int> get importedAt => $composableBuilder(
    column: $table.importedAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get manifestHash => $composableBuilder(
    column: $table.manifestHash,
    builder: (column) => column,
  );

  GeneratedColumn<String> get activeBundle => $composableBuilder(
    column: $table.activeBundle,
    builder: (column) => column,
  );

  GeneratedColumn<int> get parserVersion => $composableBuilder(
    column: $table.parserVersion,
    builder: (column) => column,
  );

  GeneratedColumn<int> get maintenance => $composableBuilder(
    column: $table.maintenance,
    builder: (column) => column,
  );
}

class $LocalBooksTableManager
    extends
        RootTableManager<
          _$UserDatabase,
          LocalBooks,
          LocalBook,
          $LocalBooksFilterComposer,
          $LocalBooksOrderingComposer,
          $LocalBooksAnnotationComposer,
          $LocalBooksCreateCompanionBuilder,
          $LocalBooksUpdateCompanionBuilder,
          (LocalBook, BaseReferences<_$UserDatabase, LocalBooks, LocalBook>),
          LocalBook,
          PrefetchHooks Function()
        > {
  $LocalBooksTableManager(_$UserDatabase db, LocalBooks table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $LocalBooksFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $LocalBooksOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $LocalBooksAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> digest = const Value.absent(),
                Value<String> format = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<int> importedAt = const Value.absent(),
                Value<String> manifestHash = const Value.absent(),
                Value<String?> activeBundle = const Value.absent(),
                Value<int> parserVersion = const Value.absent(),
                Value<int> maintenance = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalBooksCompanion(
                digest: digest,
                format: format,
                title: title,
                importedAt: importedAt,
                manifestHash: manifestHash,
                activeBundle: activeBundle,
                parserVersion: parserVersion,
                maintenance: maintenance,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String digest,
                required String format,
                required String title,
                required int importedAt,
                required String manifestHash,
                Value<String?> activeBundle = const Value.absent(),
                Value<int> parserVersion = const Value.absent(),
                Value<int> maintenance = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalBooksCompanion.insert(
                digest: digest,
                format: format,
                title: title,
                importedAt: importedAt,
                manifestHash: manifestHash,
                activeBundle: activeBundle,
                parserVersion: parserVersion,
                maintenance: maintenance,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $LocalBooksProcessedTableManager =
    ProcessedTableManager<
      _$UserDatabase,
      LocalBooks,
      LocalBook,
      $LocalBooksFilterComposer,
      $LocalBooksOrderingComposer,
      $LocalBooksAnnotationComposer,
      $LocalBooksCreateCompanionBuilder,
      $LocalBooksUpdateCompanionBuilder,
      (LocalBook, BaseReferences<_$UserDatabase, LocalBooks, LocalBook>),
      LocalBook,
      PrefetchHooks Function()
    >;
typedef $LocalChapterRevisionsCreateCompanionBuilder =
    LocalChapterRevisionsCompanion Function({
      required String digest,
      required String chapterId,
      required String contentRevision,
      required String catalogRevision,
      Value<int> rowid,
    });
typedef $LocalChapterRevisionsUpdateCompanionBuilder =
    LocalChapterRevisionsCompanion Function({
      Value<String> digest,
      Value<String> chapterId,
      Value<String> contentRevision,
      Value<String> catalogRevision,
      Value<int> rowid,
    });

class $LocalChapterRevisionsFilterComposer
    extends Composer<_$UserDatabase, LocalChapterRevisions> {
  $LocalChapterRevisionsFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get digest => $composableBuilder(
    column: $table.digest,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get chapterId => $composableBuilder(
    column: $table.chapterId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get contentRevision => $composableBuilder(
    column: $table.contentRevision,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get catalogRevision => $composableBuilder(
    column: $table.catalogRevision,
    builder: (column) => ColumnFilters(column),
  );
}

class $LocalChapterRevisionsOrderingComposer
    extends Composer<_$UserDatabase, LocalChapterRevisions> {
  $LocalChapterRevisionsOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get digest => $composableBuilder(
    column: $table.digest,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get chapterId => $composableBuilder(
    column: $table.chapterId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get contentRevision => $composableBuilder(
    column: $table.contentRevision,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get catalogRevision => $composableBuilder(
    column: $table.catalogRevision,
    builder: (column) => ColumnOrderings(column),
  );
}

class $LocalChapterRevisionsAnnotationComposer
    extends Composer<_$UserDatabase, LocalChapterRevisions> {
  $LocalChapterRevisionsAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get digest =>
      $composableBuilder(column: $table.digest, builder: (column) => column);

  GeneratedColumn<String> get chapterId =>
      $composableBuilder(column: $table.chapterId, builder: (column) => column);

  GeneratedColumn<String> get contentRevision => $composableBuilder(
    column: $table.contentRevision,
    builder: (column) => column,
  );

  GeneratedColumn<String> get catalogRevision => $composableBuilder(
    column: $table.catalogRevision,
    builder: (column) => column,
  );
}

class $LocalChapterRevisionsTableManager
    extends
        RootTableManager<
          _$UserDatabase,
          LocalChapterRevisions,
          LocalChapterRevision,
          $LocalChapterRevisionsFilterComposer,
          $LocalChapterRevisionsOrderingComposer,
          $LocalChapterRevisionsAnnotationComposer,
          $LocalChapterRevisionsCreateCompanionBuilder,
          $LocalChapterRevisionsUpdateCompanionBuilder,
          (
            LocalChapterRevision,
            BaseReferences<
              _$UserDatabase,
              LocalChapterRevisions,
              LocalChapterRevision
            >,
          ),
          LocalChapterRevision,
          PrefetchHooks Function()
        > {
  $LocalChapterRevisionsTableManager(
    _$UserDatabase db,
    LocalChapterRevisions table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $LocalChapterRevisionsFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $LocalChapterRevisionsOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $LocalChapterRevisionsAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> digest = const Value.absent(),
                Value<String> chapterId = const Value.absent(),
                Value<String> contentRevision = const Value.absent(),
                Value<String> catalogRevision = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalChapterRevisionsCompanion(
                digest: digest,
                chapterId: chapterId,
                contentRevision: contentRevision,
                catalogRevision: catalogRevision,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String digest,
                required String chapterId,
                required String contentRevision,
                required String catalogRevision,
                Value<int> rowid = const Value.absent(),
              }) => LocalChapterRevisionsCompanion.insert(
                digest: digest,
                chapterId: chapterId,
                contentRevision: contentRevision,
                catalogRevision: catalogRevision,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $LocalChapterRevisionsProcessedTableManager =
    ProcessedTableManager<
      _$UserDatabase,
      LocalChapterRevisions,
      LocalChapterRevision,
      $LocalChapterRevisionsFilterComposer,
      $LocalChapterRevisionsOrderingComposer,
      $LocalChapterRevisionsAnnotationComposer,
      $LocalChapterRevisionsCreateCompanionBuilder,
      $LocalChapterRevisionsUpdateCompanionBuilder,
      (
        LocalChapterRevision,
        BaseReferences<
          _$UserDatabase,
          LocalChapterRevisions,
          LocalChapterRevision
        >,
      ),
      LocalChapterRevision,
      PrefetchHooks Function()
    >;
typedef $ProgressCatalogsCreateCompanionBuilder =
    ProgressCatalogsCompanion Function({
      required String sourceId,
      required String novelId,
      required String catalogJson,
      required int fetchedAt,
      required String origin,
      Value<int> rowid,
    });
typedef $ProgressCatalogsUpdateCompanionBuilder =
    ProgressCatalogsCompanion Function({
      Value<String> sourceId,
      Value<String> novelId,
      Value<String> catalogJson,
      Value<int> fetchedAt,
      Value<String> origin,
      Value<int> rowid,
    });

class $ProgressCatalogsFilterComposer
    extends Composer<_$UserDatabase, ProgressCatalogs> {
  $ProgressCatalogsFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get novelId => $composableBuilder(
    column: $table.novelId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get catalogJson => $composableBuilder(
    column: $table.catalogJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get fetchedAt => $composableBuilder(
    column: $table.fetchedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnFilters(column),
  );
}

class $ProgressCatalogsOrderingComposer
    extends Composer<_$UserDatabase, ProgressCatalogs> {
  $ProgressCatalogsOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get novelId => $composableBuilder(
    column: $table.novelId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get catalogJson => $composableBuilder(
    column: $table.catalogJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fetchedAt => $composableBuilder(
    column: $table.fetchedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnOrderings(column),
  );
}

class $ProgressCatalogsAnnotationComposer
    extends Composer<_$UserDatabase, ProgressCatalogs> {
  $ProgressCatalogsAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get sourceId =>
      $composableBuilder(column: $table.sourceId, builder: (column) => column);

  GeneratedColumn<String> get novelId =>
      $composableBuilder(column: $table.novelId, builder: (column) => column);

  GeneratedColumn<String> get catalogJson => $composableBuilder(
    column: $table.catalogJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get fetchedAt =>
      $composableBuilder(column: $table.fetchedAt, builder: (column) => column);

  GeneratedColumn<String> get origin =>
      $composableBuilder(column: $table.origin, builder: (column) => column);
}

class $ProgressCatalogsTableManager
    extends
        RootTableManager<
          _$UserDatabase,
          ProgressCatalogs,
          ProgressCatalog,
          $ProgressCatalogsFilterComposer,
          $ProgressCatalogsOrderingComposer,
          $ProgressCatalogsAnnotationComposer,
          $ProgressCatalogsCreateCompanionBuilder,
          $ProgressCatalogsUpdateCompanionBuilder,
          (
            ProgressCatalog,
            BaseReferences<_$UserDatabase, ProgressCatalogs, ProgressCatalog>,
          ),
          ProgressCatalog,
          PrefetchHooks Function()
        > {
  $ProgressCatalogsTableManager(_$UserDatabase db, ProgressCatalogs table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $ProgressCatalogsFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $ProgressCatalogsOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $ProgressCatalogsAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> sourceId = const Value.absent(),
                Value<String> novelId = const Value.absent(),
                Value<String> catalogJson = const Value.absent(),
                Value<int> fetchedAt = const Value.absent(),
                Value<String> origin = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProgressCatalogsCompanion(
                sourceId: sourceId,
                novelId: novelId,
                catalogJson: catalogJson,
                fetchedAt: fetchedAt,
                origin: origin,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String sourceId,
                required String novelId,
                required String catalogJson,
                required int fetchedAt,
                required String origin,
                Value<int> rowid = const Value.absent(),
              }) => ProgressCatalogsCompanion.insert(
                sourceId: sourceId,
                novelId: novelId,
                catalogJson: catalogJson,
                fetchedAt: fetchedAt,
                origin: origin,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $ProgressCatalogsProcessedTableManager =
    ProcessedTableManager<
      _$UserDatabase,
      ProgressCatalogs,
      ProgressCatalog,
      $ProgressCatalogsFilterComposer,
      $ProgressCatalogsOrderingComposer,
      $ProgressCatalogsAnnotationComposer,
      $ProgressCatalogsCreateCompanionBuilder,
      $ProgressCatalogsUpdateCompanionBuilder,
      (
        ProgressCatalog,
        BaseReferences<_$UserDatabase, ProgressCatalogs, ProgressCatalog>,
      ),
      ProgressCatalog,
      PrefetchHooks Function()
    >;
typedef $LocalReparseAttemptsCreateCompanionBuilder =
    LocalReparseAttemptsCompanion Function({
      required String digest,
      required int targetParserVersion,
      required String outcome,
      Value<int> failureCount,
      Value<int?> nextRetryAt,
      required int attemptedAt,
      Value<int> rowid,
    });
typedef $LocalReparseAttemptsUpdateCompanionBuilder =
    LocalReparseAttemptsCompanion Function({
      Value<String> digest,
      Value<int> targetParserVersion,
      Value<String> outcome,
      Value<int> failureCount,
      Value<int?> nextRetryAt,
      Value<int> attemptedAt,
      Value<int> rowid,
    });

class $LocalReparseAttemptsFilterComposer
    extends Composer<_$UserDatabase, LocalReparseAttempts> {
  $LocalReparseAttemptsFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get digest => $composableBuilder(
    column: $table.digest,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get targetParserVersion => $composableBuilder(
    column: $table.targetParserVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get outcome => $composableBuilder(
    column: $table.outcome,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get failureCount => $composableBuilder(
    column: $table.failureCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get nextRetryAt => $composableBuilder(
    column: $table.nextRetryAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get attemptedAt => $composableBuilder(
    column: $table.attemptedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $LocalReparseAttemptsOrderingComposer
    extends Composer<_$UserDatabase, LocalReparseAttempts> {
  $LocalReparseAttemptsOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get digest => $composableBuilder(
    column: $table.digest,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get targetParserVersion => $composableBuilder(
    column: $table.targetParserVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get outcome => $composableBuilder(
    column: $table.outcome,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get failureCount => $composableBuilder(
    column: $table.failureCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get nextRetryAt => $composableBuilder(
    column: $table.nextRetryAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get attemptedAt => $composableBuilder(
    column: $table.attemptedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $LocalReparseAttemptsAnnotationComposer
    extends Composer<_$UserDatabase, LocalReparseAttempts> {
  $LocalReparseAttemptsAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get digest =>
      $composableBuilder(column: $table.digest, builder: (column) => column);

  GeneratedColumn<int> get targetParserVersion => $composableBuilder(
    column: $table.targetParserVersion,
    builder: (column) => column,
  );

  GeneratedColumn<String> get outcome =>
      $composableBuilder(column: $table.outcome, builder: (column) => column);

  GeneratedColumn<int> get failureCount => $composableBuilder(
    column: $table.failureCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get nextRetryAt => $composableBuilder(
    column: $table.nextRetryAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get attemptedAt => $composableBuilder(
    column: $table.attemptedAt,
    builder: (column) => column,
  );
}

class $LocalReparseAttemptsTableManager
    extends
        RootTableManager<
          _$UserDatabase,
          LocalReparseAttempts,
          LocalReparseAttempt,
          $LocalReparseAttemptsFilterComposer,
          $LocalReparseAttemptsOrderingComposer,
          $LocalReparseAttemptsAnnotationComposer,
          $LocalReparseAttemptsCreateCompanionBuilder,
          $LocalReparseAttemptsUpdateCompanionBuilder,
          (
            LocalReparseAttempt,
            BaseReferences<
              _$UserDatabase,
              LocalReparseAttempts,
              LocalReparseAttempt
            >,
          ),
          LocalReparseAttempt,
          PrefetchHooks Function()
        > {
  $LocalReparseAttemptsTableManager(
    _$UserDatabase db,
    LocalReparseAttempts table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $LocalReparseAttemptsFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $LocalReparseAttemptsOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $LocalReparseAttemptsAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> digest = const Value.absent(),
                Value<int> targetParserVersion = const Value.absent(),
                Value<String> outcome = const Value.absent(),
                Value<int> failureCount = const Value.absent(),
                Value<int?> nextRetryAt = const Value.absent(),
                Value<int> attemptedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalReparseAttemptsCompanion(
                digest: digest,
                targetParserVersion: targetParserVersion,
                outcome: outcome,
                failureCount: failureCount,
                nextRetryAt: nextRetryAt,
                attemptedAt: attemptedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String digest,
                required int targetParserVersion,
                required String outcome,
                Value<int> failureCount = const Value.absent(),
                Value<int?> nextRetryAt = const Value.absent(),
                required int attemptedAt,
                Value<int> rowid = const Value.absent(),
              }) => LocalReparseAttemptsCompanion.insert(
                digest: digest,
                targetParserVersion: targetParserVersion,
                outcome: outcome,
                failureCount: failureCount,
                nextRetryAt: nextRetryAt,
                attemptedAt: attemptedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $LocalReparseAttemptsProcessedTableManager =
    ProcessedTableManager<
      _$UserDatabase,
      LocalReparseAttempts,
      LocalReparseAttempt,
      $LocalReparseAttemptsFilterComposer,
      $LocalReparseAttemptsOrderingComposer,
      $LocalReparseAttemptsAnnotationComposer,
      $LocalReparseAttemptsCreateCompanionBuilder,
      $LocalReparseAttemptsUpdateCompanionBuilder,
      (
        LocalReparseAttempt,
        BaseReferences<
          _$UserDatabase,
          LocalReparseAttempts,
          LocalReparseAttempt
        >,
      ),
      LocalReparseAttempt,
      PrefetchHooks Function()
    >;
typedef $BookmarkVersionsCreateCompanionBuilder =
    BookmarkVersionsCompanion Function({
      required String sourceId,
      required String novelId,
      required int revision,
      Value<int> rowid,
    });
typedef $BookmarkVersionsUpdateCompanionBuilder =
    BookmarkVersionsCompanion Function({
      Value<String> sourceId,
      Value<String> novelId,
      Value<int> revision,
      Value<int> rowid,
    });

class $BookmarkVersionsFilterComposer
    extends Composer<_$UserDatabase, BookmarkVersions> {
  $BookmarkVersionsFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get novelId => $composableBuilder(
    column: $table.novelId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get revision => $composableBuilder(
    column: $table.revision,
    builder: (column) => ColumnFilters(column),
  );
}

class $BookmarkVersionsOrderingComposer
    extends Composer<_$UserDatabase, BookmarkVersions> {
  $BookmarkVersionsOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get novelId => $composableBuilder(
    column: $table.novelId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get revision => $composableBuilder(
    column: $table.revision,
    builder: (column) => ColumnOrderings(column),
  );
}

class $BookmarkVersionsAnnotationComposer
    extends Composer<_$UserDatabase, BookmarkVersions> {
  $BookmarkVersionsAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get sourceId =>
      $composableBuilder(column: $table.sourceId, builder: (column) => column);

  GeneratedColumn<String> get novelId =>
      $composableBuilder(column: $table.novelId, builder: (column) => column);

  GeneratedColumn<int> get revision =>
      $composableBuilder(column: $table.revision, builder: (column) => column);
}

class $BookmarkVersionsTableManager
    extends
        RootTableManager<
          _$UserDatabase,
          BookmarkVersions,
          BookmarkVersion,
          $BookmarkVersionsFilterComposer,
          $BookmarkVersionsOrderingComposer,
          $BookmarkVersionsAnnotationComposer,
          $BookmarkVersionsCreateCompanionBuilder,
          $BookmarkVersionsUpdateCompanionBuilder,
          (
            BookmarkVersion,
            BaseReferences<_$UserDatabase, BookmarkVersions, BookmarkVersion>,
          ),
          BookmarkVersion,
          PrefetchHooks Function()
        > {
  $BookmarkVersionsTableManager(_$UserDatabase db, BookmarkVersions table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $BookmarkVersionsFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $BookmarkVersionsOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $BookmarkVersionsAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> sourceId = const Value.absent(),
                Value<String> novelId = const Value.absent(),
                Value<int> revision = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BookmarkVersionsCompanion(
                sourceId: sourceId,
                novelId: novelId,
                revision: revision,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String sourceId,
                required String novelId,
                required int revision,
                Value<int> rowid = const Value.absent(),
              }) => BookmarkVersionsCompanion.insert(
                sourceId: sourceId,
                novelId: novelId,
                revision: revision,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $BookmarkVersionsProcessedTableManager =
    ProcessedTableManager<
      _$UserDatabase,
      BookmarkVersions,
      BookmarkVersion,
      $BookmarkVersionsFilterComposer,
      $BookmarkVersionsOrderingComposer,
      $BookmarkVersionsAnnotationComposer,
      $BookmarkVersionsCreateCompanionBuilder,
      $BookmarkVersionsUpdateCompanionBuilder,
      (
        BookmarkVersion,
        BaseReferences<_$UserDatabase, BookmarkVersions, BookmarkVersion>,
      ),
      BookmarkVersion,
      PrefetchHooks Function()
    >;
typedef $UserBookmarksCreateCompanionBuilder =
    UserBookmarksCompanion Function({
      required String id,
      required String sourceId,
      required String novelId,
      required String chapterId,
      required String anchorJson,
      required String chapterTitle,
      required int createdAt,
      required int version,
      required String location,
      Value<int> rowid,
    });
typedef $UserBookmarksUpdateCompanionBuilder =
    UserBookmarksCompanion Function({
      Value<String> id,
      Value<String> sourceId,
      Value<String> novelId,
      Value<String> chapterId,
      Value<String> anchorJson,
      Value<String> chapterTitle,
      Value<int> createdAt,
      Value<int> version,
      Value<String> location,
      Value<int> rowid,
    });

class $UserBookmarksFilterComposer
    extends Composer<_$UserDatabase, UserBookmarks> {
  $UserBookmarksFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get novelId => $composableBuilder(
    column: $table.novelId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get chapterId => $composableBuilder(
    column: $table.chapterId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get anchorJson => $composableBuilder(
    column: $table.anchorJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get chapterTitle => $composableBuilder(
    column: $table.chapterTitle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get location => $composableBuilder(
    column: $table.location,
    builder: (column) => ColumnFilters(column),
  );
}

class $UserBookmarksOrderingComposer
    extends Composer<_$UserDatabase, UserBookmarks> {
  $UserBookmarksOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get novelId => $composableBuilder(
    column: $table.novelId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get chapterId => $composableBuilder(
    column: $table.chapterId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get anchorJson => $composableBuilder(
    column: $table.anchorJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get chapterTitle => $composableBuilder(
    column: $table.chapterTitle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get location => $composableBuilder(
    column: $table.location,
    builder: (column) => ColumnOrderings(column),
  );
}

class $UserBookmarksAnnotationComposer
    extends Composer<_$UserDatabase, UserBookmarks> {
  $UserBookmarksAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get sourceId =>
      $composableBuilder(column: $table.sourceId, builder: (column) => column);

  GeneratedColumn<String> get novelId =>
      $composableBuilder(column: $table.novelId, builder: (column) => column);

  GeneratedColumn<String> get chapterId =>
      $composableBuilder(column: $table.chapterId, builder: (column) => column);

  GeneratedColumn<String> get anchorJson => $composableBuilder(
    column: $table.anchorJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get chapterTitle => $composableBuilder(
    column: $table.chapterTitle,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<String> get location =>
      $composableBuilder(column: $table.location, builder: (column) => column);
}

class $UserBookmarksTableManager
    extends
        RootTableManager<
          _$UserDatabase,
          UserBookmarks,
          UserBookmark,
          $UserBookmarksFilterComposer,
          $UserBookmarksOrderingComposer,
          $UserBookmarksAnnotationComposer,
          $UserBookmarksCreateCompanionBuilder,
          $UserBookmarksUpdateCompanionBuilder,
          (
            UserBookmark,
            BaseReferences<_$UserDatabase, UserBookmarks, UserBookmark>,
          ),
          UserBookmark,
          PrefetchHooks Function()
        > {
  $UserBookmarksTableManager(_$UserDatabase db, UserBookmarks table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $UserBookmarksFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $UserBookmarksOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $UserBookmarksAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> sourceId = const Value.absent(),
                Value<String> novelId = const Value.absent(),
                Value<String> chapterId = const Value.absent(),
                Value<String> anchorJson = const Value.absent(),
                Value<String> chapterTitle = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<String> location = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => UserBookmarksCompanion(
                id: id,
                sourceId: sourceId,
                novelId: novelId,
                chapterId: chapterId,
                anchorJson: anchorJson,
                chapterTitle: chapterTitle,
                createdAt: createdAt,
                version: version,
                location: location,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String sourceId,
                required String novelId,
                required String chapterId,
                required String anchorJson,
                required String chapterTitle,
                required int createdAt,
                required int version,
                required String location,
                Value<int> rowid = const Value.absent(),
              }) => UserBookmarksCompanion.insert(
                id: id,
                sourceId: sourceId,
                novelId: novelId,
                chapterId: chapterId,
                anchorJson: anchorJson,
                chapterTitle: chapterTitle,
                createdAt: createdAt,
                version: version,
                location: location,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $UserBookmarksProcessedTableManager =
    ProcessedTableManager<
      _$UserDatabase,
      UserBookmarks,
      UserBookmark,
      $UserBookmarksFilterComposer,
      $UserBookmarksOrderingComposer,
      $UserBookmarksAnnotationComposer,
      $UserBookmarksCreateCompanionBuilder,
      $UserBookmarksUpdateCompanionBuilder,
      (
        UserBookmark,
        BaseReferences<_$UserDatabase, UserBookmarks, UserBookmark>,
      ),
      UserBookmark,
      PrefetchHooks Function()
    >;
typedef $ReadingStatisticsStateCreateCompanionBuilder =
    ReadingStatisticsStateCompanion Function({
      Value<int> id,
      Value<int> enabled,
      Value<int> noticeSeen,
      Value<int> epoch,
      Value<int?> startedDay,
    });
typedef $ReadingStatisticsStateUpdateCompanionBuilder =
    ReadingStatisticsStateCompanion Function({
      Value<int> id,
      Value<int> enabled,
      Value<int> noticeSeen,
      Value<int> epoch,
      Value<int?> startedDay,
    });

class $ReadingStatisticsStateFilterComposer
    extends Composer<_$UserDatabase, ReadingStatisticsState> {
  $ReadingStatisticsStateFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get noticeSeen => $composableBuilder(
    column: $table.noticeSeen,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get epoch => $composableBuilder(
    column: $table.epoch,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get startedDay => $composableBuilder(
    column: $table.startedDay,
    builder: (column) => ColumnFilters(column),
  );
}

class $ReadingStatisticsStateOrderingComposer
    extends Composer<_$UserDatabase, ReadingStatisticsState> {
  $ReadingStatisticsStateOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get noticeSeen => $composableBuilder(
    column: $table.noticeSeen,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get epoch => $composableBuilder(
    column: $table.epoch,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get startedDay => $composableBuilder(
    column: $table.startedDay,
    builder: (column) => ColumnOrderings(column),
  );
}

class $ReadingStatisticsStateAnnotationComposer
    extends Composer<_$UserDatabase, ReadingStatisticsState> {
  $ReadingStatisticsStateAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);

  GeneratedColumn<int> get noticeSeen => $composableBuilder(
    column: $table.noticeSeen,
    builder: (column) => column,
  );

  GeneratedColumn<int> get epoch =>
      $composableBuilder(column: $table.epoch, builder: (column) => column);

  GeneratedColumn<int> get startedDay => $composableBuilder(
    column: $table.startedDay,
    builder: (column) => column,
  );
}

class $ReadingStatisticsStateTableManager
    extends
        RootTableManager<
          _$UserDatabase,
          ReadingStatisticsState,
          ReadingStatisticsStateData,
          $ReadingStatisticsStateFilterComposer,
          $ReadingStatisticsStateOrderingComposer,
          $ReadingStatisticsStateAnnotationComposer,
          $ReadingStatisticsStateCreateCompanionBuilder,
          $ReadingStatisticsStateUpdateCompanionBuilder,
          (
            ReadingStatisticsStateData,
            BaseReferences<
              _$UserDatabase,
              ReadingStatisticsState,
              ReadingStatisticsStateData
            >,
          ),
          ReadingStatisticsStateData,
          PrefetchHooks Function()
        > {
  $ReadingStatisticsStateTableManager(
    _$UserDatabase db,
    ReadingStatisticsState table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $ReadingStatisticsStateFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $ReadingStatisticsStateOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $ReadingStatisticsStateAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> enabled = const Value.absent(),
                Value<int> noticeSeen = const Value.absent(),
                Value<int> epoch = const Value.absent(),
                Value<int?> startedDay = const Value.absent(),
              }) => ReadingStatisticsStateCompanion(
                id: id,
                enabled: enabled,
                noticeSeen: noticeSeen,
                epoch: epoch,
                startedDay: startedDay,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> enabled = const Value.absent(),
                Value<int> noticeSeen = const Value.absent(),
                Value<int> epoch = const Value.absent(),
                Value<int?> startedDay = const Value.absent(),
              }) => ReadingStatisticsStateCompanion.insert(
                id: id,
                enabled: enabled,
                noticeSeen: noticeSeen,
                epoch: epoch,
                startedDay: startedDay,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $ReadingStatisticsStateProcessedTableManager =
    ProcessedTableManager<
      _$UserDatabase,
      ReadingStatisticsState,
      ReadingStatisticsStateData,
      $ReadingStatisticsStateFilterComposer,
      $ReadingStatisticsStateOrderingComposer,
      $ReadingStatisticsStateAnnotationComposer,
      $ReadingStatisticsStateCreateCompanionBuilder,
      $ReadingStatisticsStateUpdateCompanionBuilder,
      (
        ReadingStatisticsStateData,
        BaseReferences<
          _$UserDatabase,
          ReadingStatisticsState,
          ReadingStatisticsStateData
        >,
      ),
      ReadingStatisticsStateData,
      PrefetchHooks Function()
    >;
typedef $ReadingStatisticsDaysCreateCompanionBuilder =
    ReadingStatisticsDaysCompanion Function({
      Value<int> day,
      required int milliseconds,
    });
typedef $ReadingStatisticsDaysUpdateCompanionBuilder =
    ReadingStatisticsDaysCompanion Function({
      Value<int> day,
      Value<int> milliseconds,
    });

class $ReadingStatisticsDaysFilterComposer
    extends Composer<_$UserDatabase, ReadingStatisticsDays> {
  $ReadingStatisticsDaysFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get milliseconds => $composableBuilder(
    column: $table.milliseconds,
    builder: (column) => ColumnFilters(column),
  );
}

class $ReadingStatisticsDaysOrderingComposer
    extends Composer<_$UserDatabase, ReadingStatisticsDays> {
  $ReadingStatisticsDaysOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get milliseconds => $composableBuilder(
    column: $table.milliseconds,
    builder: (column) => ColumnOrderings(column),
  );
}

class $ReadingStatisticsDaysAnnotationComposer
    extends Composer<_$UserDatabase, ReadingStatisticsDays> {
  $ReadingStatisticsDaysAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get day =>
      $composableBuilder(column: $table.day, builder: (column) => column);

  GeneratedColumn<int> get milliseconds => $composableBuilder(
    column: $table.milliseconds,
    builder: (column) => column,
  );
}

class $ReadingStatisticsDaysTableManager
    extends
        RootTableManager<
          _$UserDatabase,
          ReadingStatisticsDays,
          ReadingStatisticsDay,
          $ReadingStatisticsDaysFilterComposer,
          $ReadingStatisticsDaysOrderingComposer,
          $ReadingStatisticsDaysAnnotationComposer,
          $ReadingStatisticsDaysCreateCompanionBuilder,
          $ReadingStatisticsDaysUpdateCompanionBuilder,
          (
            ReadingStatisticsDay,
            BaseReferences<
              _$UserDatabase,
              ReadingStatisticsDays,
              ReadingStatisticsDay
            >,
          ),
          ReadingStatisticsDay,
          PrefetchHooks Function()
        > {
  $ReadingStatisticsDaysTableManager(
    _$UserDatabase db,
    ReadingStatisticsDays table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $ReadingStatisticsDaysFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $ReadingStatisticsDaysOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $ReadingStatisticsDaysAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> day = const Value.absent(),
                Value<int> milliseconds = const Value.absent(),
              }) => ReadingStatisticsDaysCompanion(
                day: day,
                milliseconds: milliseconds,
              ),
          createCompanionCallback:
              ({
                Value<int> day = const Value.absent(),
                required int milliseconds,
              }) => ReadingStatisticsDaysCompanion.insert(
                day: day,
                milliseconds: milliseconds,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $ReadingStatisticsDaysProcessedTableManager =
    ProcessedTableManager<
      _$UserDatabase,
      ReadingStatisticsDays,
      ReadingStatisticsDay,
      $ReadingStatisticsDaysFilterComposer,
      $ReadingStatisticsDaysOrderingComposer,
      $ReadingStatisticsDaysAnnotationComposer,
      $ReadingStatisticsDaysCreateCompanionBuilder,
      $ReadingStatisticsDaysUpdateCompanionBuilder,
      (
        ReadingStatisticsDay,
        BaseReferences<
          _$UserDatabase,
          ReadingStatisticsDays,
          ReadingStatisticsDay
        >,
      ),
      ReadingStatisticsDay,
      PrefetchHooks Function()
    >;
typedef $ReadingStatisticsBooksCreateCompanionBuilder =
    ReadingStatisticsBooksCompanion Function({
      required int day,
      required String sourceId,
      required String novelId,
      required int milliseconds,
      Value<int> rowid,
    });
typedef $ReadingStatisticsBooksUpdateCompanionBuilder =
    ReadingStatisticsBooksCompanion Function({
      Value<int> day,
      Value<String> sourceId,
      Value<String> novelId,
      Value<int> milliseconds,
      Value<int> rowid,
    });

class $ReadingStatisticsBooksFilterComposer
    extends Composer<_$UserDatabase, ReadingStatisticsBooks> {
  $ReadingStatisticsBooksFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get novelId => $composableBuilder(
    column: $table.novelId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get milliseconds => $composableBuilder(
    column: $table.milliseconds,
    builder: (column) => ColumnFilters(column),
  );
}

class $ReadingStatisticsBooksOrderingComposer
    extends Composer<_$UserDatabase, ReadingStatisticsBooks> {
  $ReadingStatisticsBooksOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get novelId => $composableBuilder(
    column: $table.novelId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get milliseconds => $composableBuilder(
    column: $table.milliseconds,
    builder: (column) => ColumnOrderings(column),
  );
}

class $ReadingStatisticsBooksAnnotationComposer
    extends Composer<_$UserDatabase, ReadingStatisticsBooks> {
  $ReadingStatisticsBooksAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get day =>
      $composableBuilder(column: $table.day, builder: (column) => column);

  GeneratedColumn<String> get sourceId =>
      $composableBuilder(column: $table.sourceId, builder: (column) => column);

  GeneratedColumn<String> get novelId =>
      $composableBuilder(column: $table.novelId, builder: (column) => column);

  GeneratedColumn<int> get milliseconds => $composableBuilder(
    column: $table.milliseconds,
    builder: (column) => column,
  );
}

class $ReadingStatisticsBooksTableManager
    extends
        RootTableManager<
          _$UserDatabase,
          ReadingStatisticsBooks,
          ReadingStatisticsBook,
          $ReadingStatisticsBooksFilterComposer,
          $ReadingStatisticsBooksOrderingComposer,
          $ReadingStatisticsBooksAnnotationComposer,
          $ReadingStatisticsBooksCreateCompanionBuilder,
          $ReadingStatisticsBooksUpdateCompanionBuilder,
          (
            ReadingStatisticsBook,
            BaseReferences<
              _$UserDatabase,
              ReadingStatisticsBooks,
              ReadingStatisticsBook
            >,
          ),
          ReadingStatisticsBook,
          PrefetchHooks Function()
        > {
  $ReadingStatisticsBooksTableManager(
    _$UserDatabase db,
    ReadingStatisticsBooks table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $ReadingStatisticsBooksFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $ReadingStatisticsBooksOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $ReadingStatisticsBooksAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> day = const Value.absent(),
                Value<String> sourceId = const Value.absent(),
                Value<String> novelId = const Value.absent(),
                Value<int> milliseconds = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ReadingStatisticsBooksCompanion(
                day: day,
                sourceId: sourceId,
                novelId: novelId,
                milliseconds: milliseconds,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int day,
                required String sourceId,
                required String novelId,
                required int milliseconds,
                Value<int> rowid = const Value.absent(),
              }) => ReadingStatisticsBooksCompanion.insert(
                day: day,
                sourceId: sourceId,
                novelId: novelId,
                milliseconds: milliseconds,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $ReadingStatisticsBooksProcessedTableManager =
    ProcessedTableManager<
      _$UserDatabase,
      ReadingStatisticsBooks,
      ReadingStatisticsBook,
      $ReadingStatisticsBooksFilterComposer,
      $ReadingStatisticsBooksOrderingComposer,
      $ReadingStatisticsBooksAnnotationComposer,
      $ReadingStatisticsBooksCreateCompanionBuilder,
      $ReadingStatisticsBooksUpdateCompanionBuilder,
      (
        ReadingStatisticsBook,
        BaseReferences<
          _$UserDatabase,
          ReadingStatisticsBooks,
          ReadingStatisticsBook
        >,
      ),
      ReadingStatisticsBook,
      PrefetchHooks Function()
    >;
typedef $ReadingStatisticsCheckpointsCreateCompanionBuilder =
    ReadingStatisticsCheckpointsCompanion Function({
      required String sessionId,
      required String sourceId,
      required String novelId,
      required int epoch,
      required int removalGeneration,
      Value<int> sequence,
      Value<String> payload,
      Value<int> rowid,
    });
typedef $ReadingStatisticsCheckpointsUpdateCompanionBuilder =
    ReadingStatisticsCheckpointsCompanion Function({
      Value<String> sessionId,
      Value<String> sourceId,
      Value<String> novelId,
      Value<int> epoch,
      Value<int> removalGeneration,
      Value<int> sequence,
      Value<String> payload,
      Value<int> rowid,
    });

class $ReadingStatisticsCheckpointsFilterComposer
    extends Composer<_$UserDatabase, ReadingStatisticsCheckpoints> {
  $ReadingStatisticsCheckpointsFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get novelId => $composableBuilder(
    column: $table.novelId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get epoch => $composableBuilder(
    column: $table.epoch,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get removalGeneration => $composableBuilder(
    column: $table.removalGeneration,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sequence => $composableBuilder(
    column: $table.sequence,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnFilters(column),
  );
}

class $ReadingStatisticsCheckpointsOrderingComposer
    extends Composer<_$UserDatabase, ReadingStatisticsCheckpoints> {
  $ReadingStatisticsCheckpointsOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get novelId => $composableBuilder(
    column: $table.novelId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get epoch => $composableBuilder(
    column: $table.epoch,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get removalGeneration => $composableBuilder(
    column: $table.removalGeneration,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sequence => $composableBuilder(
    column: $table.sequence,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnOrderings(column),
  );
}

class $ReadingStatisticsCheckpointsAnnotationComposer
    extends Composer<_$UserDatabase, ReadingStatisticsCheckpoints> {
  $ReadingStatisticsCheckpointsAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get sessionId =>
      $composableBuilder(column: $table.sessionId, builder: (column) => column);

  GeneratedColumn<String> get sourceId =>
      $composableBuilder(column: $table.sourceId, builder: (column) => column);

  GeneratedColumn<String> get novelId =>
      $composableBuilder(column: $table.novelId, builder: (column) => column);

  GeneratedColumn<int> get epoch =>
      $composableBuilder(column: $table.epoch, builder: (column) => column);

  GeneratedColumn<int> get removalGeneration => $composableBuilder(
    column: $table.removalGeneration,
    builder: (column) => column,
  );

  GeneratedColumn<int> get sequence =>
      $composableBuilder(column: $table.sequence, builder: (column) => column);

  GeneratedColumn<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => column);
}

class $ReadingStatisticsCheckpointsTableManager
    extends
        RootTableManager<
          _$UserDatabase,
          ReadingStatisticsCheckpoints,
          ReadingStatisticsCheckpoint,
          $ReadingStatisticsCheckpointsFilterComposer,
          $ReadingStatisticsCheckpointsOrderingComposer,
          $ReadingStatisticsCheckpointsAnnotationComposer,
          $ReadingStatisticsCheckpointsCreateCompanionBuilder,
          $ReadingStatisticsCheckpointsUpdateCompanionBuilder,
          (
            ReadingStatisticsCheckpoint,
            BaseReferences<
              _$UserDatabase,
              ReadingStatisticsCheckpoints,
              ReadingStatisticsCheckpoint
            >,
          ),
          ReadingStatisticsCheckpoint,
          PrefetchHooks Function()
        > {
  $ReadingStatisticsCheckpointsTableManager(
    _$UserDatabase db,
    ReadingStatisticsCheckpoints table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $ReadingStatisticsCheckpointsFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $ReadingStatisticsCheckpointsOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $ReadingStatisticsCheckpointsAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> sessionId = const Value.absent(),
                Value<String> sourceId = const Value.absent(),
                Value<String> novelId = const Value.absent(),
                Value<int> epoch = const Value.absent(),
                Value<int> removalGeneration = const Value.absent(),
                Value<int> sequence = const Value.absent(),
                Value<String> payload = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ReadingStatisticsCheckpointsCompanion(
                sessionId: sessionId,
                sourceId: sourceId,
                novelId: novelId,
                epoch: epoch,
                removalGeneration: removalGeneration,
                sequence: sequence,
                payload: payload,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String sessionId,
                required String sourceId,
                required String novelId,
                required int epoch,
                required int removalGeneration,
                Value<int> sequence = const Value.absent(),
                Value<String> payload = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ReadingStatisticsCheckpointsCompanion.insert(
                sessionId: sessionId,
                sourceId: sourceId,
                novelId: novelId,
                epoch: epoch,
                removalGeneration: removalGeneration,
                sequence: sequence,
                payload: payload,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $ReadingStatisticsCheckpointsProcessedTableManager =
    ProcessedTableManager<
      _$UserDatabase,
      ReadingStatisticsCheckpoints,
      ReadingStatisticsCheckpoint,
      $ReadingStatisticsCheckpointsFilterComposer,
      $ReadingStatisticsCheckpointsOrderingComposer,
      $ReadingStatisticsCheckpointsAnnotationComposer,
      $ReadingStatisticsCheckpointsCreateCompanionBuilder,
      $ReadingStatisticsCheckpointsUpdateCompanionBuilder,
      (
        ReadingStatisticsCheckpoint,
        BaseReferences<
          _$UserDatabase,
          ReadingStatisticsCheckpoints,
          ReadingStatisticsCheckpoint
        >,
      ),
      ReadingStatisticsCheckpoint,
      PrefetchHooks Function()
    >;

class $UserDatabaseManager {
  final _$UserDatabase _db;
  $UserDatabaseManager(this._db);
  $BookshelfTableManager get bookshelf =>
      $BookshelfTableManager(_db, _db.bookshelf);
  $ProgressSessionsTableManager get progressSessions =>
      $ProgressSessionsTableManager(_db, _db.progressSessions);
  $ReadingProgressTableManager get readingProgress =>
      $ReadingProgressTableManager(_db, _db.readingProgress);
  $PrefetchChoicesTableManager get prefetchChoices =>
      $PrefetchChoicesTableManager(_db, _db.prefetchChoices);
  $PrefetchSettingsTableManager get prefetchSettings =>
      $PrefetchSettingsTableManager(_db, _db.prefetchSettings);
  $LocalBooksTableManager get localBooks =>
      $LocalBooksTableManager(_db, _db.localBooks);
  $LocalChapterRevisionsTableManager get localChapterRevisions =>
      $LocalChapterRevisionsTableManager(_db, _db.localChapterRevisions);
  $ProgressCatalogsTableManager get progressCatalogs =>
      $ProgressCatalogsTableManager(_db, _db.progressCatalogs);
  $LocalReparseAttemptsTableManager get localReparseAttempts =>
      $LocalReparseAttemptsTableManager(_db, _db.localReparseAttempts);
  $BookmarkVersionsTableManager get bookmarkVersions =>
      $BookmarkVersionsTableManager(_db, _db.bookmarkVersions);
  $UserBookmarksTableManager get userBookmarks =>
      $UserBookmarksTableManager(_db, _db.userBookmarks);
  $ReadingStatisticsStateTableManager get readingStatisticsState =>
      $ReadingStatisticsStateTableManager(_db, _db.readingStatisticsState);
  $ReadingStatisticsDaysTableManager get readingStatisticsDays =>
      $ReadingStatisticsDaysTableManager(_db, _db.readingStatisticsDays);
  $ReadingStatisticsBooksTableManager get readingStatisticsBooks =>
      $ReadingStatisticsBooksTableManager(_db, _db.readingStatisticsBooks);
  $ReadingStatisticsCheckpointsTableManager get readingStatisticsCheckpoints =>
      $ReadingStatisticsCheckpointsTableManager(
        _db,
        _db.readingStatisticsCheckpoints,
      );
}
