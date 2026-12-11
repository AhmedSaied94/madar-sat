// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $MatchesTable extends Matches with TableInfo<$MatchesTable, StoredMatch> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MatchesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sportMeta = const VerificationMeta('sport');
  @override
  late final GeneratedColumn<String> sport = GeneratedColumn<String>(
    'sport',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kickoffAtMeta = const VerificationMeta(
    'kickoffAt',
  );
  @override
  late final GeneratedColumn<DateTime> kickoffAt = GeneratedColumn<DateTime>(
    'kickoff_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _timeTbdMeta = const VerificationMeta(
    'timeTbd',
  );
  @override
  late final GeneratedColumn<bool> timeTbd = GeneratedColumn<bool>(
    'time_tbd',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("time_tbd" IN (0, 1))',
    ),
  );
  static const VerificationMeta _matchDateMeta = const VerificationMeta(
    'matchDate',
  );
  @override
  late final GeneratedColumn<String> matchDate = GeneratedColumn<String>(
    'match_date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _estimatedMeta = const VerificationMeta(
    'estimated',
  );
  @override
  late final GeneratedColumn<bool> estimated = GeneratedColumn<bool>(
    'estimated',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("estimated" IN (0, 1))',
    ),
  );
  static const VerificationMeta _periodMeta = const VerificationMeta('period');
  @override
  late final GeneratedColumn<String> period = GeneratedColumn<String>(
    'period',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _minuteMeta = const VerificationMeta('minute');
  @override
  late final GeneratedColumn<String> minute = GeneratedColumn<String>(
    'minute',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _scoreJsonMeta = const VerificationMeta(
    'scoreJson',
  );
  @override
  late final GeneratedColumn<String> scoreJson = GeneratedColumn<String>(
    'score_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _statusLabelMeta = const VerificationMeta(
    'statusLabel',
  );
  @override
  late final GeneratedColumn<String> statusLabel = GeneratedColumn<String>(
    'status_label',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _competitionJsonMeta = const VerificationMeta(
    'competitionJson',
  );
  @override
  late final GeneratedColumn<String> competitionJson = GeneratedColumn<String>(
    'competition_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _homeJsonMeta = const VerificationMeta(
    'homeJson',
  );
  @override
  late final GeneratedColumn<String> homeJson = GeneratedColumn<String>(
    'home_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _awayJsonMeta = const VerificationMeta(
    'awayJson',
  );
  @override
  late final GeneratedColumn<String> awayJson = GeneratedColumn<String>(
    'away_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _broadcastJsonMeta = const VerificationMeta(
    'broadcastJson',
  );
  @override
  late final GeneratedColumn<String> broadcastJson = GeneratedColumn<String>(
    'broadcast_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _commentatorJsonMeta = const VerificationMeta(
    'commentatorJson',
  );
  @override
  late final GeneratedColumn<String> commentatorJson = GeneratedColumn<String>(
    'commentator_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    sport,
    kickoffAt,
    timeTbd,
    matchDate,
    status,
    estimated,
    period,
    minute,
    scoreJson,
    statusLabel,
    competitionJson,
    homeJson,
    awayJson,
    broadcastJson,
    commentatorJson,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'matches';
  @override
  VerificationContext validateIntegrity(
    Insertable<StoredMatch> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('sport')) {
      context.handle(
        _sportMeta,
        sport.isAcceptableOrUnknown(data['sport']!, _sportMeta),
      );
    } else if (isInserting) {
      context.missing(_sportMeta);
    }
    if (data.containsKey('kickoff_at')) {
      context.handle(
        _kickoffAtMeta,
        kickoffAt.isAcceptableOrUnknown(data['kickoff_at']!, _kickoffAtMeta),
      );
    }
    if (data.containsKey('time_tbd')) {
      context.handle(
        _timeTbdMeta,
        timeTbd.isAcceptableOrUnknown(data['time_tbd']!, _timeTbdMeta),
      );
    } else if (isInserting) {
      context.missing(_timeTbdMeta);
    }
    if (data.containsKey('match_date')) {
      context.handle(
        _matchDateMeta,
        matchDate.isAcceptableOrUnknown(data['match_date']!, _matchDateMeta),
      );
    } else if (isInserting) {
      context.missing(_matchDateMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('estimated')) {
      context.handle(
        _estimatedMeta,
        estimated.isAcceptableOrUnknown(data['estimated']!, _estimatedMeta),
      );
    } else if (isInserting) {
      context.missing(_estimatedMeta);
    }
    if (data.containsKey('period')) {
      context.handle(
        _periodMeta,
        period.isAcceptableOrUnknown(data['period']!, _periodMeta),
      );
    }
    if (data.containsKey('minute')) {
      context.handle(
        _minuteMeta,
        minute.isAcceptableOrUnknown(data['minute']!, _minuteMeta),
      );
    }
    if (data.containsKey('score_json')) {
      context.handle(
        _scoreJsonMeta,
        scoreJson.isAcceptableOrUnknown(data['score_json']!, _scoreJsonMeta),
      );
    }
    if (data.containsKey('status_label')) {
      context.handle(
        _statusLabelMeta,
        statusLabel.isAcceptableOrUnknown(
          data['status_label']!,
          _statusLabelMeta,
        ),
      );
    }
    if (data.containsKey('competition_json')) {
      context.handle(
        _competitionJsonMeta,
        competitionJson.isAcceptableOrUnknown(
          data['competition_json']!,
          _competitionJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_competitionJsonMeta);
    }
    if (data.containsKey('home_json')) {
      context.handle(
        _homeJsonMeta,
        homeJson.isAcceptableOrUnknown(data['home_json']!, _homeJsonMeta),
      );
    } else if (isInserting) {
      context.missing(_homeJsonMeta);
    }
    if (data.containsKey('away_json')) {
      context.handle(
        _awayJsonMeta,
        awayJson.isAcceptableOrUnknown(data['away_json']!, _awayJsonMeta),
      );
    } else if (isInserting) {
      context.missing(_awayJsonMeta);
    }
    if (data.containsKey('broadcast_json')) {
      context.handle(
        _broadcastJsonMeta,
        broadcastJson.isAcceptableOrUnknown(
          data['broadcast_json']!,
          _broadcastJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_broadcastJsonMeta);
    }
    if (data.containsKey('commentator_json')) {
      context.handle(
        _commentatorJsonMeta,
        commentatorJson.isAcceptableOrUnknown(
          data['commentator_json']!,
          _commentatorJsonMeta,
        ),
      );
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
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  StoredMatch map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StoredMatch(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      sport: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sport'],
      )!,
      kickoffAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}kickoff_at'],
      ),
      timeTbd: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}time_tbd'],
      )!,
      matchDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}match_date'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      estimated: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}estimated'],
      )!,
      period: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}period'],
      ),
      minute: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}minute'],
      ),
      scoreJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}score_json'],
      ),
      statusLabel: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status_label'],
      ),
      competitionJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}competition_json'],
      )!,
      homeJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}home_json'],
      )!,
      awayJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}away_json'],
      )!,
      broadcastJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}broadcast_json'],
      )!,
      commentatorJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}commentator_json'],
      ),
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $MatchesTable createAlias(String alias) {
    return $MatchesTable(attachedDatabase, alias);
  }
}

class StoredMatch extends DataClass implements Insertable<StoredMatch> {
  final int id;
  final String sport;
  final DateTime? kickoffAt;
  final bool timeTbd;

  /// A calendar date, not an instant: `format: date` in the contract, so it is stored as
  /// `yyyy-MM-dd` text and read back as the same local `DateTime` the generated
  /// `fromJson` builds (FR-047).
  final String matchDate;
  final String status;
  final bool estimated;
  final String? period;
  final String? minute;
  final String? scoreJson;
  final String? statusLabel;
  final String competitionJson;
  final String homeJson;
  final String awayJson;
  final String broadcastJson;
  final String? commentatorJson;
  final DateTime updatedAt;
  const StoredMatch({
    required this.id,
    required this.sport,
    this.kickoffAt,
    required this.timeTbd,
    required this.matchDate,
    required this.status,
    required this.estimated,
    this.period,
    this.minute,
    this.scoreJson,
    this.statusLabel,
    required this.competitionJson,
    required this.homeJson,
    required this.awayJson,
    required this.broadcastJson,
    this.commentatorJson,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['sport'] = Variable<String>(sport);
    if (!nullToAbsent || kickoffAt != null) {
      map['kickoff_at'] = Variable<DateTime>(kickoffAt);
    }
    map['time_tbd'] = Variable<bool>(timeTbd);
    map['match_date'] = Variable<String>(matchDate);
    map['status'] = Variable<String>(status);
    map['estimated'] = Variable<bool>(estimated);
    if (!nullToAbsent || period != null) {
      map['period'] = Variable<String>(period);
    }
    if (!nullToAbsent || minute != null) {
      map['minute'] = Variable<String>(minute);
    }
    if (!nullToAbsent || scoreJson != null) {
      map['score_json'] = Variable<String>(scoreJson);
    }
    if (!nullToAbsent || statusLabel != null) {
      map['status_label'] = Variable<String>(statusLabel);
    }
    map['competition_json'] = Variable<String>(competitionJson);
    map['home_json'] = Variable<String>(homeJson);
    map['away_json'] = Variable<String>(awayJson);
    map['broadcast_json'] = Variable<String>(broadcastJson);
    if (!nullToAbsent || commentatorJson != null) {
      map['commentator_json'] = Variable<String>(commentatorJson);
    }
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  MatchesCompanion toCompanion(bool nullToAbsent) {
    return MatchesCompanion(
      id: Value(id),
      sport: Value(sport),
      kickoffAt: kickoffAt == null && nullToAbsent
          ? const Value.absent()
          : Value(kickoffAt),
      timeTbd: Value(timeTbd),
      matchDate: Value(matchDate),
      status: Value(status),
      estimated: Value(estimated),
      period: period == null && nullToAbsent
          ? const Value.absent()
          : Value(period),
      minute: minute == null && nullToAbsent
          ? const Value.absent()
          : Value(minute),
      scoreJson: scoreJson == null && nullToAbsent
          ? const Value.absent()
          : Value(scoreJson),
      statusLabel: statusLabel == null && nullToAbsent
          ? const Value.absent()
          : Value(statusLabel),
      competitionJson: Value(competitionJson),
      homeJson: Value(homeJson),
      awayJson: Value(awayJson),
      broadcastJson: Value(broadcastJson),
      commentatorJson: commentatorJson == null && nullToAbsent
          ? const Value.absent()
          : Value(commentatorJson),
      updatedAt: Value(updatedAt),
    );
  }

  factory StoredMatch.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StoredMatch(
      id: serializer.fromJson<int>(json['id']),
      sport: serializer.fromJson<String>(json['sport']),
      kickoffAt: serializer.fromJson<DateTime?>(json['kickoffAt']),
      timeTbd: serializer.fromJson<bool>(json['timeTbd']),
      matchDate: serializer.fromJson<String>(json['matchDate']),
      status: serializer.fromJson<String>(json['status']),
      estimated: serializer.fromJson<bool>(json['estimated']),
      period: serializer.fromJson<String?>(json['period']),
      minute: serializer.fromJson<String?>(json['minute']),
      scoreJson: serializer.fromJson<String?>(json['scoreJson']),
      statusLabel: serializer.fromJson<String?>(json['statusLabel']),
      competitionJson: serializer.fromJson<String>(json['competitionJson']),
      homeJson: serializer.fromJson<String>(json['homeJson']),
      awayJson: serializer.fromJson<String>(json['awayJson']),
      broadcastJson: serializer.fromJson<String>(json['broadcastJson']),
      commentatorJson: serializer.fromJson<String?>(json['commentatorJson']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'sport': serializer.toJson<String>(sport),
      'kickoffAt': serializer.toJson<DateTime?>(kickoffAt),
      'timeTbd': serializer.toJson<bool>(timeTbd),
      'matchDate': serializer.toJson<String>(matchDate),
      'status': serializer.toJson<String>(status),
      'estimated': serializer.toJson<bool>(estimated),
      'period': serializer.toJson<String?>(period),
      'minute': serializer.toJson<String?>(minute),
      'scoreJson': serializer.toJson<String?>(scoreJson),
      'statusLabel': serializer.toJson<String?>(statusLabel),
      'competitionJson': serializer.toJson<String>(competitionJson),
      'homeJson': serializer.toJson<String>(homeJson),
      'awayJson': serializer.toJson<String>(awayJson),
      'broadcastJson': serializer.toJson<String>(broadcastJson),
      'commentatorJson': serializer.toJson<String?>(commentatorJson),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  StoredMatch copyWith({
    int? id,
    String? sport,
    Value<DateTime?> kickoffAt = const Value.absent(),
    bool? timeTbd,
    String? matchDate,
    String? status,
    bool? estimated,
    Value<String?> period = const Value.absent(),
    Value<String?> minute = const Value.absent(),
    Value<String?> scoreJson = const Value.absent(),
    Value<String?> statusLabel = const Value.absent(),
    String? competitionJson,
    String? homeJson,
    String? awayJson,
    String? broadcastJson,
    Value<String?> commentatorJson = const Value.absent(),
    DateTime? updatedAt,
  }) => StoredMatch(
    id: id ?? this.id,
    sport: sport ?? this.sport,
    kickoffAt: kickoffAt.present ? kickoffAt.value : this.kickoffAt,
    timeTbd: timeTbd ?? this.timeTbd,
    matchDate: matchDate ?? this.matchDate,
    status: status ?? this.status,
    estimated: estimated ?? this.estimated,
    period: period.present ? period.value : this.period,
    minute: minute.present ? minute.value : this.minute,
    scoreJson: scoreJson.present ? scoreJson.value : this.scoreJson,
    statusLabel: statusLabel.present ? statusLabel.value : this.statusLabel,
    competitionJson: competitionJson ?? this.competitionJson,
    homeJson: homeJson ?? this.homeJson,
    awayJson: awayJson ?? this.awayJson,
    broadcastJson: broadcastJson ?? this.broadcastJson,
    commentatorJson: commentatorJson.present
        ? commentatorJson.value
        : this.commentatorJson,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  StoredMatch copyWithCompanion(MatchesCompanion data) {
    return StoredMatch(
      id: data.id.present ? data.id.value : this.id,
      sport: data.sport.present ? data.sport.value : this.sport,
      kickoffAt: data.kickoffAt.present ? data.kickoffAt.value : this.kickoffAt,
      timeTbd: data.timeTbd.present ? data.timeTbd.value : this.timeTbd,
      matchDate: data.matchDate.present ? data.matchDate.value : this.matchDate,
      status: data.status.present ? data.status.value : this.status,
      estimated: data.estimated.present ? data.estimated.value : this.estimated,
      period: data.period.present ? data.period.value : this.period,
      minute: data.minute.present ? data.minute.value : this.minute,
      scoreJson: data.scoreJson.present ? data.scoreJson.value : this.scoreJson,
      statusLabel: data.statusLabel.present
          ? data.statusLabel.value
          : this.statusLabel,
      competitionJson: data.competitionJson.present
          ? data.competitionJson.value
          : this.competitionJson,
      homeJson: data.homeJson.present ? data.homeJson.value : this.homeJson,
      awayJson: data.awayJson.present ? data.awayJson.value : this.awayJson,
      broadcastJson: data.broadcastJson.present
          ? data.broadcastJson.value
          : this.broadcastJson,
      commentatorJson: data.commentatorJson.present
          ? data.commentatorJson.value
          : this.commentatorJson,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StoredMatch(')
          ..write('id: $id, ')
          ..write('sport: $sport, ')
          ..write('kickoffAt: $kickoffAt, ')
          ..write('timeTbd: $timeTbd, ')
          ..write('matchDate: $matchDate, ')
          ..write('status: $status, ')
          ..write('estimated: $estimated, ')
          ..write('period: $period, ')
          ..write('minute: $minute, ')
          ..write('scoreJson: $scoreJson, ')
          ..write('statusLabel: $statusLabel, ')
          ..write('competitionJson: $competitionJson, ')
          ..write('homeJson: $homeJson, ')
          ..write('awayJson: $awayJson, ')
          ..write('broadcastJson: $broadcastJson, ')
          ..write('commentatorJson: $commentatorJson, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    sport,
    kickoffAt,
    timeTbd,
    matchDate,
    status,
    estimated,
    period,
    minute,
    scoreJson,
    statusLabel,
    competitionJson,
    homeJson,
    awayJson,
    broadcastJson,
    commentatorJson,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StoredMatch &&
          other.id == this.id &&
          other.sport == this.sport &&
          other.kickoffAt == this.kickoffAt &&
          other.timeTbd == this.timeTbd &&
          other.matchDate == this.matchDate &&
          other.status == this.status &&
          other.estimated == this.estimated &&
          other.period == this.period &&
          other.minute == this.minute &&
          other.scoreJson == this.scoreJson &&
          other.statusLabel == this.statusLabel &&
          other.competitionJson == this.competitionJson &&
          other.homeJson == this.homeJson &&
          other.awayJson == this.awayJson &&
          other.broadcastJson == this.broadcastJson &&
          other.commentatorJson == this.commentatorJson &&
          other.updatedAt == this.updatedAt);
}

class MatchesCompanion extends UpdateCompanion<StoredMatch> {
  final Value<int> id;
  final Value<String> sport;
  final Value<DateTime?> kickoffAt;
  final Value<bool> timeTbd;
  final Value<String> matchDate;
  final Value<String> status;
  final Value<bool> estimated;
  final Value<String?> period;
  final Value<String?> minute;
  final Value<String?> scoreJson;
  final Value<String?> statusLabel;
  final Value<String> competitionJson;
  final Value<String> homeJson;
  final Value<String> awayJson;
  final Value<String> broadcastJson;
  final Value<String?> commentatorJson;
  final Value<DateTime> updatedAt;
  const MatchesCompanion({
    this.id = const Value.absent(),
    this.sport = const Value.absent(),
    this.kickoffAt = const Value.absent(),
    this.timeTbd = const Value.absent(),
    this.matchDate = const Value.absent(),
    this.status = const Value.absent(),
    this.estimated = const Value.absent(),
    this.period = const Value.absent(),
    this.minute = const Value.absent(),
    this.scoreJson = const Value.absent(),
    this.statusLabel = const Value.absent(),
    this.competitionJson = const Value.absent(),
    this.homeJson = const Value.absent(),
    this.awayJson = const Value.absent(),
    this.broadcastJson = const Value.absent(),
    this.commentatorJson = const Value.absent(),
    this.updatedAt = const Value.absent(),
  });
  MatchesCompanion.insert({
    this.id = const Value.absent(),
    required String sport,
    this.kickoffAt = const Value.absent(),
    required bool timeTbd,
    required String matchDate,
    required String status,
    required bool estimated,
    this.period = const Value.absent(),
    this.minute = const Value.absent(),
    this.scoreJson = const Value.absent(),
    this.statusLabel = const Value.absent(),
    required String competitionJson,
    required String homeJson,
    required String awayJson,
    required String broadcastJson,
    this.commentatorJson = const Value.absent(),
    required DateTime updatedAt,
  }) : sport = Value(sport),
       timeTbd = Value(timeTbd),
       matchDate = Value(matchDate),
       status = Value(status),
       estimated = Value(estimated),
       competitionJson = Value(competitionJson),
       homeJson = Value(homeJson),
       awayJson = Value(awayJson),
       broadcastJson = Value(broadcastJson),
       updatedAt = Value(updatedAt);
  static Insertable<StoredMatch> custom({
    Expression<int>? id,
    Expression<String>? sport,
    Expression<DateTime>? kickoffAt,
    Expression<bool>? timeTbd,
    Expression<String>? matchDate,
    Expression<String>? status,
    Expression<bool>? estimated,
    Expression<String>? period,
    Expression<String>? minute,
    Expression<String>? scoreJson,
    Expression<String>? statusLabel,
    Expression<String>? competitionJson,
    Expression<String>? homeJson,
    Expression<String>? awayJson,
    Expression<String>? broadcastJson,
    Expression<String>? commentatorJson,
    Expression<DateTime>? updatedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sport != null) 'sport': sport,
      if (kickoffAt != null) 'kickoff_at': kickoffAt,
      if (timeTbd != null) 'time_tbd': timeTbd,
      if (matchDate != null) 'match_date': matchDate,
      if (status != null) 'status': status,
      if (estimated != null) 'estimated': estimated,
      if (period != null) 'period': period,
      if (minute != null) 'minute': minute,
      if (scoreJson != null) 'score_json': scoreJson,
      if (statusLabel != null) 'status_label': statusLabel,
      if (competitionJson != null) 'competition_json': competitionJson,
      if (homeJson != null) 'home_json': homeJson,
      if (awayJson != null) 'away_json': awayJson,
      if (broadcastJson != null) 'broadcast_json': broadcastJson,
      if (commentatorJson != null) 'commentator_json': commentatorJson,
      if (updatedAt != null) 'updated_at': updatedAt,
    });
  }

  MatchesCompanion copyWith({
    Value<int>? id,
    Value<String>? sport,
    Value<DateTime?>? kickoffAt,
    Value<bool>? timeTbd,
    Value<String>? matchDate,
    Value<String>? status,
    Value<bool>? estimated,
    Value<String?>? period,
    Value<String?>? minute,
    Value<String?>? scoreJson,
    Value<String?>? statusLabel,
    Value<String>? competitionJson,
    Value<String>? homeJson,
    Value<String>? awayJson,
    Value<String>? broadcastJson,
    Value<String?>? commentatorJson,
    Value<DateTime>? updatedAt,
  }) {
    return MatchesCompanion(
      id: id ?? this.id,
      sport: sport ?? this.sport,
      kickoffAt: kickoffAt ?? this.kickoffAt,
      timeTbd: timeTbd ?? this.timeTbd,
      matchDate: matchDate ?? this.matchDate,
      status: status ?? this.status,
      estimated: estimated ?? this.estimated,
      period: period ?? this.period,
      minute: minute ?? this.minute,
      scoreJson: scoreJson ?? this.scoreJson,
      statusLabel: statusLabel ?? this.statusLabel,
      competitionJson: competitionJson ?? this.competitionJson,
      homeJson: homeJson ?? this.homeJson,
      awayJson: awayJson ?? this.awayJson,
      broadcastJson: broadcastJson ?? this.broadcastJson,
      commentatorJson: commentatorJson ?? this.commentatorJson,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (sport.present) {
      map['sport'] = Variable<String>(sport.value);
    }
    if (kickoffAt.present) {
      map['kickoff_at'] = Variable<DateTime>(kickoffAt.value);
    }
    if (timeTbd.present) {
      map['time_tbd'] = Variable<bool>(timeTbd.value);
    }
    if (matchDate.present) {
      map['match_date'] = Variable<String>(matchDate.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (estimated.present) {
      map['estimated'] = Variable<bool>(estimated.value);
    }
    if (period.present) {
      map['period'] = Variable<String>(period.value);
    }
    if (minute.present) {
      map['minute'] = Variable<String>(minute.value);
    }
    if (scoreJson.present) {
      map['score_json'] = Variable<String>(scoreJson.value);
    }
    if (statusLabel.present) {
      map['status_label'] = Variable<String>(statusLabel.value);
    }
    if (competitionJson.present) {
      map['competition_json'] = Variable<String>(competitionJson.value);
    }
    if (homeJson.present) {
      map['home_json'] = Variable<String>(homeJson.value);
    }
    if (awayJson.present) {
      map['away_json'] = Variable<String>(awayJson.value);
    }
    if (broadcastJson.present) {
      map['broadcast_json'] = Variable<String>(broadcastJson.value);
    }
    if (commentatorJson.present) {
      map['commentator_json'] = Variable<String>(commentatorJson.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MatchesCompanion(')
          ..write('id: $id, ')
          ..write('sport: $sport, ')
          ..write('kickoffAt: $kickoffAt, ')
          ..write('timeTbd: $timeTbd, ')
          ..write('matchDate: $matchDate, ')
          ..write('status: $status, ')
          ..write('estimated: $estimated, ')
          ..write('period: $period, ')
          ..write('minute: $minute, ')
          ..write('scoreJson: $scoreJson, ')
          ..write('statusLabel: $statusLabel, ')
          ..write('competitionJson: $competitionJson, ')
          ..write('homeJson: $homeJson, ')
          ..write('awayJson: $awayJson, ')
          ..write('broadcastJson: $broadcastJson, ')
          ..write('commentatorJson: $commentatorJson, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }
}

class $MatchWindowsTable extends MatchWindows
    with TableInfo<$MatchWindowsTable, StoredWindow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MatchWindowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _dayMeta = const VerificationMeta('day');
  @override
  late final GeneratedColumn<String> day = GeneratedColumn<String>(
    'day',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _etagMeta = const VerificationMeta('etag');
  @override
  late final GeneratedColumn<String> etag = GeneratedColumn<String>(
    'etag',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _fetchedAtMeta = const VerificationMeta(
    'fetchedAt',
  );
  @override
  late final GeneratedColumn<DateTime> fetchedAt = GeneratedColumn<DateTime>(
    'fetched_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [day, etag, fetchedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'match_windows';
  @override
  VerificationContext validateIntegrity(
    Insertable<StoredWindow> instance, {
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
    if (data.containsKey('etag')) {
      context.handle(
        _etagMeta,
        etag.isAcceptableOrUnknown(data['etag']!, _etagMeta),
      );
    }
    if (data.containsKey('fetched_at')) {
      context.handle(
        _fetchedAtMeta,
        fetchedAt.isAcceptableOrUnknown(data['fetched_at']!, _fetchedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_fetchedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {day};
  @override
  StoredWindow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StoredWindow(
      day: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}day'],
      )!,
      etag: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}etag'],
      ),
      fetchedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}fetched_at'],
      )!,
    );
  }

  @override
  $MatchWindowsTable createAlias(String alias) {
    return $MatchWindowsTable(attachedDatabase, alias);
  }
}

class StoredWindow extends DataClass implements Insertable<StoredWindow> {
  /// `yyyy-MM-dd`, the device's local day.
  final String day;
  final String? etag;
  final DateTime fetchedAt;
  const StoredWindow({required this.day, this.etag, required this.fetchedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['day'] = Variable<String>(day);
    if (!nullToAbsent || etag != null) {
      map['etag'] = Variable<String>(etag);
    }
    map['fetched_at'] = Variable<DateTime>(fetchedAt);
    return map;
  }

  MatchWindowsCompanion toCompanion(bool nullToAbsent) {
    return MatchWindowsCompanion(
      day: Value(day),
      etag: etag == null && nullToAbsent ? const Value.absent() : Value(etag),
      fetchedAt: Value(fetchedAt),
    );
  }

  factory StoredWindow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StoredWindow(
      day: serializer.fromJson<String>(json['day']),
      etag: serializer.fromJson<String?>(json['etag']),
      fetchedAt: serializer.fromJson<DateTime>(json['fetchedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'day': serializer.toJson<String>(day),
      'etag': serializer.toJson<String?>(etag),
      'fetchedAt': serializer.toJson<DateTime>(fetchedAt),
    };
  }

  StoredWindow copyWith({
    String? day,
    Value<String?> etag = const Value.absent(),
    DateTime? fetchedAt,
  }) => StoredWindow(
    day: day ?? this.day,
    etag: etag.present ? etag.value : this.etag,
    fetchedAt: fetchedAt ?? this.fetchedAt,
  );
  StoredWindow copyWithCompanion(MatchWindowsCompanion data) {
    return StoredWindow(
      day: data.day.present ? data.day.value : this.day,
      etag: data.etag.present ? data.etag.value : this.etag,
      fetchedAt: data.fetchedAt.present ? data.fetchedAt.value : this.fetchedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StoredWindow(')
          ..write('day: $day, ')
          ..write('etag: $etag, ')
          ..write('fetchedAt: $fetchedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(day, etag, fetchedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StoredWindow &&
          other.day == this.day &&
          other.etag == this.etag &&
          other.fetchedAt == this.fetchedAt);
}

class MatchWindowsCompanion extends UpdateCompanion<StoredWindow> {
  final Value<String> day;
  final Value<String?> etag;
  final Value<DateTime> fetchedAt;
  final Value<int> rowid;
  const MatchWindowsCompanion({
    this.day = const Value.absent(),
    this.etag = const Value.absent(),
    this.fetchedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MatchWindowsCompanion.insert({
    required String day,
    this.etag = const Value.absent(),
    required DateTime fetchedAt,
    this.rowid = const Value.absent(),
  }) : day = Value(day),
       fetchedAt = Value(fetchedAt);
  static Insertable<StoredWindow> custom({
    Expression<String>? day,
    Expression<String>? etag,
    Expression<DateTime>? fetchedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (day != null) 'day': day,
      if (etag != null) 'etag': etag,
      if (fetchedAt != null) 'fetched_at': fetchedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MatchWindowsCompanion copyWith({
    Value<String>? day,
    Value<String?>? etag,
    Value<DateTime>? fetchedAt,
    Value<int>? rowid,
  }) {
    return MatchWindowsCompanion(
      day: day ?? this.day,
      etag: etag ?? this.etag,
      fetchedAt: fetchedAt ?? this.fetchedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (day.present) {
      map['day'] = Variable<String>(day.value);
    }
    if (etag.present) {
      map['etag'] = Variable<String>(etag.value);
    }
    if (fetchedAt.present) {
      map['fetched_at'] = Variable<DateTime>(fetchedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MatchWindowsCompanion(')
          ..write('day: $day, ')
          ..write('etag: $etag, ')
          ..write('fetchedAt: $fetchedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CachedDocumentsTable extends CachedDocuments
    with TableInfo<$CachedDocumentsTable, StoredDocument> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CachedDocumentsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _etagMeta = const VerificationMeta('etag');
  @override
  late final GeneratedColumn<String> etag = GeneratedColumn<String>(
    'etag',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _bodyMeta = const VerificationMeta('body');
  @override
  late final GeneratedColumn<String> body = GeneratedColumn<String>(
    'body',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fetchedAtMeta = const VerificationMeta(
    'fetchedAt',
  );
  @override
  late final GeneratedColumn<DateTime> fetchedAt = GeneratedColumn<DateTime>(
    'fetched_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, etag, body, fetchedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cached_documents';
  @override
  VerificationContext validateIntegrity(
    Insertable<StoredDocument> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('etag')) {
      context.handle(
        _etagMeta,
        etag.isAcceptableOrUnknown(data['etag']!, _etagMeta),
      );
    }
    if (data.containsKey('body')) {
      context.handle(
        _bodyMeta,
        body.isAcceptableOrUnknown(data['body']!, _bodyMeta),
      );
    } else if (isInserting) {
      context.missing(_bodyMeta);
    }
    if (data.containsKey('fetched_at')) {
      context.handle(
        _fetchedAtMeta,
        fetchedAt.isAcceptableOrUnknown(data['fetched_at']!, _fetchedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_fetchedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  StoredDocument map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StoredDocument(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      etag: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}etag'],
      ),
      body: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}body'],
      )!,
      fetchedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}fetched_at'],
      )!,
    );
  }

  @override
  $CachedDocumentsTable createAlias(String alias) {
    return $CachedDocumentsTable(attachedDatabase, alias);
  }
}

class StoredDocument extends DataClass implements Insertable<StoredDocument> {
  final String key;
  final String? etag;
  final String body;
  final DateTime fetchedAt;
  const StoredDocument({
    required this.key,
    this.etag,
    required this.body,
    required this.fetchedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    if (!nullToAbsent || etag != null) {
      map['etag'] = Variable<String>(etag);
    }
    map['body'] = Variable<String>(body);
    map['fetched_at'] = Variable<DateTime>(fetchedAt);
    return map;
  }

  CachedDocumentsCompanion toCompanion(bool nullToAbsent) {
    return CachedDocumentsCompanion(
      key: Value(key),
      etag: etag == null && nullToAbsent ? const Value.absent() : Value(etag),
      body: Value(body),
      fetchedAt: Value(fetchedAt),
    );
  }

  factory StoredDocument.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StoredDocument(
      key: serializer.fromJson<String>(json['key']),
      etag: serializer.fromJson<String?>(json['etag']),
      body: serializer.fromJson<String>(json['body']),
      fetchedAt: serializer.fromJson<DateTime>(json['fetchedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'etag': serializer.toJson<String?>(etag),
      'body': serializer.toJson<String>(body),
      'fetchedAt': serializer.toJson<DateTime>(fetchedAt),
    };
  }

  StoredDocument copyWith({
    String? key,
    Value<String?> etag = const Value.absent(),
    String? body,
    DateTime? fetchedAt,
  }) => StoredDocument(
    key: key ?? this.key,
    etag: etag.present ? etag.value : this.etag,
    body: body ?? this.body,
    fetchedAt: fetchedAt ?? this.fetchedAt,
  );
  StoredDocument copyWithCompanion(CachedDocumentsCompanion data) {
    return StoredDocument(
      key: data.key.present ? data.key.value : this.key,
      etag: data.etag.present ? data.etag.value : this.etag,
      body: data.body.present ? data.body.value : this.body,
      fetchedAt: data.fetchedAt.present ? data.fetchedAt.value : this.fetchedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StoredDocument(')
          ..write('key: $key, ')
          ..write('etag: $etag, ')
          ..write('body: $body, ')
          ..write('fetchedAt: $fetchedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, etag, body, fetchedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StoredDocument &&
          other.key == this.key &&
          other.etag == this.etag &&
          other.body == this.body &&
          other.fetchedAt == this.fetchedAt);
}

class CachedDocumentsCompanion extends UpdateCompanion<StoredDocument> {
  final Value<String> key;
  final Value<String?> etag;
  final Value<String> body;
  final Value<DateTime> fetchedAt;
  final Value<int> rowid;
  const CachedDocumentsCompanion({
    this.key = const Value.absent(),
    this.etag = const Value.absent(),
    this.body = const Value.absent(),
    this.fetchedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CachedDocumentsCompanion.insert({
    required String key,
    this.etag = const Value.absent(),
    required String body,
    required DateTime fetchedAt,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       body = Value(body),
       fetchedAt = Value(fetchedAt);
  static Insertable<StoredDocument> custom({
    Expression<String>? key,
    Expression<String>? etag,
    Expression<String>? body,
    Expression<DateTime>? fetchedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (etag != null) 'etag': etag,
      if (body != null) 'body': body,
      if (fetchedAt != null) 'fetched_at': fetchedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CachedDocumentsCompanion copyWith({
    Value<String>? key,
    Value<String?>? etag,
    Value<String>? body,
    Value<DateTime>? fetchedAt,
    Value<int>? rowid,
  }) {
    return CachedDocumentsCompanion(
      key: key ?? this.key,
      etag: etag ?? this.etag,
      body: body ?? this.body,
      fetchedAt: fetchedAt ?? this.fetchedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (etag.present) {
      map['etag'] = Variable<String>(etag.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    if (fetchedAt.present) {
      map['fetched_at'] = Variable<DateTime>(fetchedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CachedDocumentsCompanion(')
          ..write('key: $key, ')
          ..write('etag: $etag, ')
          ..write('body: $body, ')
          ..write('fetchedAt: $fetchedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AppSettingsTableTable extends AppSettingsTable
    with TableInfo<$AppSettingsTableTable, StoredSetting> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AppSettingsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'app_settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<StoredSetting> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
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
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  StoredSetting map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StoredSetting(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $AppSettingsTableTable createAlias(String alias) {
    return $AppSettingsTableTable(attachedDatabase, alias);
  }
}

class StoredSetting extends DataClass implements Insertable<StoredSetting> {
  final String key;
  final String value;
  final DateTime updatedAt;
  const StoredSetting({
    required this.key,
    required this.value,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  AppSettingsTableCompanion toCompanion(bool nullToAbsent) {
    return AppSettingsTableCompanion(
      key: Value(key),
      value: Value(value),
      updatedAt: Value(updatedAt),
    );
  }

  factory StoredSetting.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StoredSetting(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  StoredSetting copyWith({String? key, String? value, DateTime? updatedAt}) =>
      StoredSetting(
        key: key ?? this.key,
        value: value ?? this.value,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  StoredSetting copyWithCompanion(AppSettingsTableCompanion data) {
    return StoredSetting(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StoredSetting(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StoredSetting &&
          other.key == this.key &&
          other.value == this.value &&
          other.updatedAt == this.updatedAt);
}

class AppSettingsTableCompanion extends UpdateCompanion<StoredSetting> {
  final Value<String> key;
  final Value<String> value;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const AppSettingsTableCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AppSettingsTableCompanion.insert({
    required String key,
    required String value,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value),
       updatedAt = Value(updatedAt);
  static Insertable<StoredSetting> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AppSettingsTableCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return AppSettingsTableCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AppSettingsTableCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FollowsTable extends Follows
    with TableInfo<$FollowsTable, StoredFollow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FollowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _targetIdMeta = const VerificationMeta(
    'targetId',
  );
  @override
  late final GeneratedColumn<int> targetId = GeneratedColumn<int>(
    'target_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [kind, targetId, createdAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'follows';
  @override
  VerificationContext validateIntegrity(
    Insertable<StoredFollow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('target_id')) {
      context.handle(
        _targetIdMeta,
        targetId.isAcceptableOrUnknown(data['target_id']!, _targetIdMeta),
      );
    } else if (isInserting) {
      context.missing(_targetIdMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {kind, targetId};
  @override
  StoredFollow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StoredFollow(
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      targetId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}target_id'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $FollowsTable createAlias(String alias) {
    return $FollowsTable(attachedDatabase, alias);
  }
}

class StoredFollow extends DataClass implements Insertable<StoredFollow> {
  final String kind;
  final int targetId;
  final DateTime createdAt;
  const StoredFollow({
    required this.kind,
    required this.targetId,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['kind'] = Variable<String>(kind);
    map['target_id'] = Variable<int>(targetId);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  FollowsCompanion toCompanion(bool nullToAbsent) {
    return FollowsCompanion(
      kind: Value(kind),
      targetId: Value(targetId),
      createdAt: Value(createdAt),
    );
  }

  factory StoredFollow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StoredFollow(
      kind: serializer.fromJson<String>(json['kind']),
      targetId: serializer.fromJson<int>(json['targetId']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'kind': serializer.toJson<String>(kind),
      'targetId': serializer.toJson<int>(targetId),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  StoredFollow copyWith({String? kind, int? targetId, DateTime? createdAt}) =>
      StoredFollow(
        kind: kind ?? this.kind,
        targetId: targetId ?? this.targetId,
        createdAt: createdAt ?? this.createdAt,
      );
  StoredFollow copyWithCompanion(FollowsCompanion data) {
    return StoredFollow(
      kind: data.kind.present ? data.kind.value : this.kind,
      targetId: data.targetId.present ? data.targetId.value : this.targetId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StoredFollow(')
          ..write('kind: $kind, ')
          ..write('targetId: $targetId, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(kind, targetId, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StoredFollow &&
          other.kind == this.kind &&
          other.targetId == this.targetId &&
          other.createdAt == this.createdAt);
}

class FollowsCompanion extends UpdateCompanion<StoredFollow> {
  final Value<String> kind;
  final Value<int> targetId;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const FollowsCompanion({
    this.kind = const Value.absent(),
    this.targetId = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FollowsCompanion.insert({
    required String kind,
    required int targetId,
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : kind = Value(kind),
       targetId = Value(targetId),
       createdAt = Value(createdAt);
  static Insertable<StoredFollow> custom({
    Expression<String>? kind,
    Expression<int>? targetId,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (kind != null) 'kind': kind,
      if (targetId != null) 'target_id': targetId,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FollowsCompanion copyWith({
    Value<String>? kind,
    Value<int>? targetId,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return FollowsCompanion(
      kind: kind ?? this.kind,
      targetId: targetId ?? this.targetId,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (targetId.present) {
      map['target_id'] = Variable<int>(targetId.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FollowsCompanion(')
          ..write('kind: $kind, ')
          ..write('targetId: $targetId, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SyncStateTable extends SyncState
    with TableInfo<$SyncStateTable, StoredSyncState> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncStateTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dirtyMeta = const VerificationMeta('dirty');
  @override
  late final GeneratedColumn<bool> dirty = GeneratedColumn<bool>(
    'dirty',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("dirty" IN (0, 1))',
    ),
  );
  static const VerificationMeta _lastErrorMeta = const VerificationMeta(
    'lastError',
  );
  @override
  late final GeneratedColumn<String> lastError = GeneratedColumn<String>(
    'last_error',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _attemptedAtMeta = const VerificationMeta(
    'attemptedAt',
  );
  @override
  late final GeneratedColumn<DateTime> attemptedAt = GeneratedColumn<DateTime>(
    'attempted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [key, dirty, lastError, attemptedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_state';
  @override
  VerificationContext validateIntegrity(
    Insertable<StoredSyncState> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('dirty')) {
      context.handle(
        _dirtyMeta,
        dirty.isAcceptableOrUnknown(data['dirty']!, _dirtyMeta),
      );
    } else if (isInserting) {
      context.missing(_dirtyMeta);
    }
    if (data.containsKey('last_error')) {
      context.handle(
        _lastErrorMeta,
        lastError.isAcceptableOrUnknown(data['last_error']!, _lastErrorMeta),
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
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  StoredSyncState map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StoredSyncState(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      dirty: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}dirty'],
      )!,
      lastError: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_error'],
      ),
      attemptedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}attempted_at'],
      ),
    );
  }

  @override
  $SyncStateTable createAlias(String alias) {
    return $SyncStateTable(attachedDatabase, alias);
  }
}

class StoredSyncState extends DataClass implements Insertable<StoredSyncState> {
  final String key;
  final bool dirty;
  final String? lastError;
  final DateTime? attemptedAt;
  const StoredSyncState({
    required this.key,
    required this.dirty,
    this.lastError,
    this.attemptedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['dirty'] = Variable<bool>(dirty);
    if (!nullToAbsent || lastError != null) {
      map['last_error'] = Variable<String>(lastError);
    }
    if (!nullToAbsent || attemptedAt != null) {
      map['attempted_at'] = Variable<DateTime>(attemptedAt);
    }
    return map;
  }

  SyncStateCompanion toCompanion(bool nullToAbsent) {
    return SyncStateCompanion(
      key: Value(key),
      dirty: Value(dirty),
      lastError: lastError == null && nullToAbsent
          ? const Value.absent()
          : Value(lastError),
      attemptedAt: attemptedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(attemptedAt),
    );
  }

  factory StoredSyncState.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StoredSyncState(
      key: serializer.fromJson<String>(json['key']),
      dirty: serializer.fromJson<bool>(json['dirty']),
      lastError: serializer.fromJson<String?>(json['lastError']),
      attemptedAt: serializer.fromJson<DateTime?>(json['attemptedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'dirty': serializer.toJson<bool>(dirty),
      'lastError': serializer.toJson<String?>(lastError),
      'attemptedAt': serializer.toJson<DateTime?>(attemptedAt),
    };
  }

  StoredSyncState copyWith({
    String? key,
    bool? dirty,
    Value<String?> lastError = const Value.absent(),
    Value<DateTime?> attemptedAt = const Value.absent(),
  }) => StoredSyncState(
    key: key ?? this.key,
    dirty: dirty ?? this.dirty,
    lastError: lastError.present ? lastError.value : this.lastError,
    attemptedAt: attemptedAt.present ? attemptedAt.value : this.attemptedAt,
  );
  StoredSyncState copyWithCompanion(SyncStateCompanion data) {
    return StoredSyncState(
      key: data.key.present ? data.key.value : this.key,
      dirty: data.dirty.present ? data.dirty.value : this.dirty,
      lastError: data.lastError.present ? data.lastError.value : this.lastError,
      attemptedAt: data.attemptedAt.present
          ? data.attemptedAt.value
          : this.attemptedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StoredSyncState(')
          ..write('key: $key, ')
          ..write('dirty: $dirty, ')
          ..write('lastError: $lastError, ')
          ..write('attemptedAt: $attemptedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, dirty, lastError, attemptedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StoredSyncState &&
          other.key == this.key &&
          other.dirty == this.dirty &&
          other.lastError == this.lastError &&
          other.attemptedAt == this.attemptedAt);
}

class SyncStateCompanion extends UpdateCompanion<StoredSyncState> {
  final Value<String> key;
  final Value<bool> dirty;
  final Value<String?> lastError;
  final Value<DateTime?> attemptedAt;
  final Value<int> rowid;
  const SyncStateCompanion({
    this.key = const Value.absent(),
    this.dirty = const Value.absent(),
    this.lastError = const Value.absent(),
    this.attemptedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SyncStateCompanion.insert({
    required String key,
    required bool dirty,
    this.lastError = const Value.absent(),
    this.attemptedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       dirty = Value(dirty);
  static Insertable<StoredSyncState> custom({
    Expression<String>? key,
    Expression<bool>? dirty,
    Expression<String>? lastError,
    Expression<DateTime>? attemptedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (dirty != null) 'dirty': dirty,
      if (lastError != null) 'last_error': lastError,
      if (attemptedAt != null) 'attempted_at': attemptedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SyncStateCompanion copyWith({
    Value<String>? key,
    Value<bool>? dirty,
    Value<String?>? lastError,
    Value<DateTime?>? attemptedAt,
    Value<int>? rowid,
  }) {
    return SyncStateCompanion(
      key: key ?? this.key,
      dirty: dirty ?? this.dirty,
      lastError: lastError ?? this.lastError,
      attemptedAt: attemptedAt ?? this.attemptedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (dirty.present) {
      map['dirty'] = Variable<bool>(dirty.value);
    }
    if (lastError.present) {
      map['last_error'] = Variable<String>(lastError.value);
    }
    if (attemptedAt.present) {
      map['attempted_at'] = Variable<DateTime>(attemptedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncStateCompanion(')
          ..write('key: $key, ')
          ..write('dirty: $dirty, ')
          ..write('lastError: $lastError, ')
          ..write('attemptedAt: $attemptedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CarriagesTable extends Carriages
    with TableInfo<$CarriagesTable, StoredCarriage> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CarriagesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _satelliteIdMeta = const VerificationMeta(
    'satelliteId',
  );
  @override
  late final GeneratedColumn<int> satelliteId = GeneratedColumn<int>(
    'satellite_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _displayNameMeta = const VerificationMeta(
    'displayName',
  );
  @override
  late final GeneratedColumn<String> displayName = GeneratedColumn<String>(
    'display_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _nameNormMeta = const VerificationMeta(
    'nameNorm',
  );
  @override
  late final GeneratedColumn<String> nameNorm = GeneratedColumn<String>(
    'name_norm',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _logoMeta = const VerificationMeta('logo');
  @override
  late final GeneratedColumn<String> logo = GeneratedColumn<String>(
    'logo',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _categoryMeta = const VerificationMeta(
    'category',
  );
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
    'category',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _frequencyMhzMeta = const VerificationMeta(
    'frequencyMhz',
  );
  @override
  late final GeneratedColumn<int> frequencyMhz = GeneratedColumn<int>(
    'frequency_mhz',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _polarizationMeta = const VerificationMeta(
    'polarization',
  );
  @override
  late final GeneratedColumn<String> polarization = GeneratedColumn<String>(
    'polarization',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _symbolRateMeta = const VerificationMeta(
    'symbolRate',
  );
  @override
  late final GeneratedColumn<int> symbolRate = GeneratedColumn<int>(
    'symbol_rate',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _frequencyNoteMeta = const VerificationMeta(
    'frequencyNote',
  );
  @override
  late final GeneratedColumn<String> frequencyNote = GeneratedColumn<String>(
    'frequency_note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _accessMeta = const VerificationMeta('access');
  @override
  late final GeneratedColumn<String> access = GeneratedColumn<String>(
    'access',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _providerMeta = const VerificationMeta(
    'provider',
  );
  @override
  late final GeneratedColumn<String> provider = GeneratedColumn<String>(
    'provider',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _packageMeta = const VerificationMeta(
    'package',
  );
  @override
  late final GeneratedColumn<String> package = GeneratedColumn<String>(
    'package',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _beamMeta = const VerificationMeta('beam');
  @override
  late final GeneratedColumn<String> beam = GeneratedColumn<String>(
    'beam',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _countryMeta = const VerificationMeta(
    'country',
  );
  @override
  late final GeneratedColumn<String> country = GeneratedColumn<String>(
    'country',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _frequencyChangedAtMeta =
      const VerificationMeta('frequencyChangedAt');
  @override
  late final GeneratedColumn<DateTime> frequencyChangedAt =
      GeneratedColumn<DateTime>(
        'frequency_changed_at',
        aliasedName,
        true,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _syncedAtMeta = const VerificationMeta(
    'syncedAt',
  );
  @override
  late final GeneratedColumn<DateTime> syncedAt = GeneratedColumn<DateTime>(
    'synced_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    satelliteId,
    name,
    displayName,
    nameNorm,
    logo,
    category,
    frequencyMhz,
    polarization,
    symbolRate,
    frequencyNote,
    access,
    provider,
    package,
    beam,
    country,
    frequencyChangedAt,
    syncedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'carriages';
  @override
  VerificationContext validateIntegrity(
    Insertable<StoredCarriage> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('satellite_id')) {
      context.handle(
        _satelliteIdMeta,
        satelliteId.isAcceptableOrUnknown(
          data['satellite_id']!,
          _satelliteIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_satelliteIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('display_name')) {
      context.handle(
        _displayNameMeta,
        displayName.isAcceptableOrUnknown(
          data['display_name']!,
          _displayNameMeta,
        ),
      );
    }
    if (data.containsKey('name_norm')) {
      context.handle(
        _nameNormMeta,
        nameNorm.isAcceptableOrUnknown(data['name_norm']!, _nameNormMeta),
      );
    } else if (isInserting) {
      context.missing(_nameNormMeta);
    }
    if (data.containsKey('logo')) {
      context.handle(
        _logoMeta,
        logo.isAcceptableOrUnknown(data['logo']!, _logoMeta),
      );
    }
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    }
    if (data.containsKey('frequency_mhz')) {
      context.handle(
        _frequencyMhzMeta,
        frequencyMhz.isAcceptableOrUnknown(
          data['frequency_mhz']!,
          _frequencyMhzMeta,
        ),
      );
    }
    if (data.containsKey('polarization')) {
      context.handle(
        _polarizationMeta,
        polarization.isAcceptableOrUnknown(
          data['polarization']!,
          _polarizationMeta,
        ),
      );
    }
    if (data.containsKey('symbol_rate')) {
      context.handle(
        _symbolRateMeta,
        symbolRate.isAcceptableOrUnknown(data['symbol_rate']!, _symbolRateMeta),
      );
    }
    if (data.containsKey('frequency_note')) {
      context.handle(
        _frequencyNoteMeta,
        frequencyNote.isAcceptableOrUnknown(
          data['frequency_note']!,
          _frequencyNoteMeta,
        ),
      );
    }
    if (data.containsKey('access')) {
      context.handle(
        _accessMeta,
        access.isAcceptableOrUnknown(data['access']!, _accessMeta),
      );
    }
    if (data.containsKey('provider')) {
      context.handle(
        _providerMeta,
        provider.isAcceptableOrUnknown(data['provider']!, _providerMeta),
      );
    }
    if (data.containsKey('package')) {
      context.handle(
        _packageMeta,
        package.isAcceptableOrUnknown(data['package']!, _packageMeta),
      );
    }
    if (data.containsKey('beam')) {
      context.handle(
        _beamMeta,
        beam.isAcceptableOrUnknown(data['beam']!, _beamMeta),
      );
    }
    if (data.containsKey('country')) {
      context.handle(
        _countryMeta,
        country.isAcceptableOrUnknown(data['country']!, _countryMeta),
      );
    }
    if (data.containsKey('frequency_changed_at')) {
      context.handle(
        _frequencyChangedAtMeta,
        frequencyChangedAt.isAcceptableOrUnknown(
          data['frequency_changed_at']!,
          _frequencyChangedAtMeta,
        ),
      );
    }
    if (data.containsKey('synced_at')) {
      context.handle(
        _syncedAtMeta,
        syncedAt.isAcceptableOrUnknown(data['synced_at']!, _syncedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_syncedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  StoredCarriage map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StoredCarriage(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      satelliteId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}satellite_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      displayName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}display_name'],
      ),
      nameNorm: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name_norm'],
      )!,
      logo: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}logo'],
      ),
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      ),
      frequencyMhz: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}frequency_mhz'],
      ),
      polarization: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}polarization'],
      ),
      symbolRate: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}symbol_rate'],
      ),
      frequencyNote: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}frequency_note'],
      ),
      access: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}access'],
      ),
      provider: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}provider'],
      ),
      package: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}package'],
      ),
      beam: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}beam'],
      ),
      country: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}country'],
      ),
      frequencyChangedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}frequency_changed_at'],
      ),
      syncedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}synced_at'],
      )!,
    );
  }

  @override
  $CarriagesTable createAlias(String alias) {
    return $CarriagesTable(attachedDatabase, alias);
  }
}

class StoredCarriage extends DataClass implements Insertable<StoredCarriage> {
  final int id;
  final int satelliteId;
  final String name;
  final String? displayName;
  final String nameNorm;
  final String? logo;
  final String? category;
  final int? frequencyMhz;
  final String? polarization;
  final int? symbolRate;
  final String? frequencyNote;

  /// Nullable as `SyncCarriage.access` is in the contract: an unknown access stays unknown.
  final String? access;
  final String? provider;
  final String? package;
  final String? beam;
  final String? country;
  final DateTime? frequencyChangedAt;
  final DateTime syncedAt;
  const StoredCarriage({
    required this.id,
    required this.satelliteId,
    required this.name,
    this.displayName,
    required this.nameNorm,
    this.logo,
    this.category,
    this.frequencyMhz,
    this.polarization,
    this.symbolRate,
    this.frequencyNote,
    this.access,
    this.provider,
    this.package,
    this.beam,
    this.country,
    this.frequencyChangedAt,
    required this.syncedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['satellite_id'] = Variable<int>(satelliteId);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || displayName != null) {
      map['display_name'] = Variable<String>(displayName);
    }
    map['name_norm'] = Variable<String>(nameNorm);
    if (!nullToAbsent || logo != null) {
      map['logo'] = Variable<String>(logo);
    }
    if (!nullToAbsent || category != null) {
      map['category'] = Variable<String>(category);
    }
    if (!nullToAbsent || frequencyMhz != null) {
      map['frequency_mhz'] = Variable<int>(frequencyMhz);
    }
    if (!nullToAbsent || polarization != null) {
      map['polarization'] = Variable<String>(polarization);
    }
    if (!nullToAbsent || symbolRate != null) {
      map['symbol_rate'] = Variable<int>(symbolRate);
    }
    if (!nullToAbsent || frequencyNote != null) {
      map['frequency_note'] = Variable<String>(frequencyNote);
    }
    if (!nullToAbsent || access != null) {
      map['access'] = Variable<String>(access);
    }
    if (!nullToAbsent || provider != null) {
      map['provider'] = Variable<String>(provider);
    }
    if (!nullToAbsent || package != null) {
      map['package'] = Variable<String>(package);
    }
    if (!nullToAbsent || beam != null) {
      map['beam'] = Variable<String>(beam);
    }
    if (!nullToAbsent || country != null) {
      map['country'] = Variable<String>(country);
    }
    if (!nullToAbsent || frequencyChangedAt != null) {
      map['frequency_changed_at'] = Variable<DateTime>(frequencyChangedAt);
    }
    map['synced_at'] = Variable<DateTime>(syncedAt);
    return map;
  }

  CarriagesCompanion toCompanion(bool nullToAbsent) {
    return CarriagesCompanion(
      id: Value(id),
      satelliteId: Value(satelliteId),
      name: Value(name),
      displayName: displayName == null && nullToAbsent
          ? const Value.absent()
          : Value(displayName),
      nameNorm: Value(nameNorm),
      logo: logo == null && nullToAbsent ? const Value.absent() : Value(logo),
      category: category == null && nullToAbsent
          ? const Value.absent()
          : Value(category),
      frequencyMhz: frequencyMhz == null && nullToAbsent
          ? const Value.absent()
          : Value(frequencyMhz),
      polarization: polarization == null && nullToAbsent
          ? const Value.absent()
          : Value(polarization),
      symbolRate: symbolRate == null && nullToAbsent
          ? const Value.absent()
          : Value(symbolRate),
      frequencyNote: frequencyNote == null && nullToAbsent
          ? const Value.absent()
          : Value(frequencyNote),
      access: access == null && nullToAbsent
          ? const Value.absent()
          : Value(access),
      provider: provider == null && nullToAbsent
          ? const Value.absent()
          : Value(provider),
      package: package == null && nullToAbsent
          ? const Value.absent()
          : Value(package),
      beam: beam == null && nullToAbsent ? const Value.absent() : Value(beam),
      country: country == null && nullToAbsent
          ? const Value.absent()
          : Value(country),
      frequencyChangedAt: frequencyChangedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(frequencyChangedAt),
      syncedAt: Value(syncedAt),
    );
  }

  factory StoredCarriage.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StoredCarriage(
      id: serializer.fromJson<int>(json['id']),
      satelliteId: serializer.fromJson<int>(json['satelliteId']),
      name: serializer.fromJson<String>(json['name']),
      displayName: serializer.fromJson<String?>(json['displayName']),
      nameNorm: serializer.fromJson<String>(json['nameNorm']),
      logo: serializer.fromJson<String?>(json['logo']),
      category: serializer.fromJson<String?>(json['category']),
      frequencyMhz: serializer.fromJson<int?>(json['frequencyMhz']),
      polarization: serializer.fromJson<String?>(json['polarization']),
      symbolRate: serializer.fromJson<int?>(json['symbolRate']),
      frequencyNote: serializer.fromJson<String?>(json['frequencyNote']),
      access: serializer.fromJson<String?>(json['access']),
      provider: serializer.fromJson<String?>(json['provider']),
      package: serializer.fromJson<String?>(json['package']),
      beam: serializer.fromJson<String?>(json['beam']),
      country: serializer.fromJson<String?>(json['country']),
      frequencyChangedAt: serializer.fromJson<DateTime?>(
        json['frequencyChangedAt'],
      ),
      syncedAt: serializer.fromJson<DateTime>(json['syncedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'satelliteId': serializer.toJson<int>(satelliteId),
      'name': serializer.toJson<String>(name),
      'displayName': serializer.toJson<String?>(displayName),
      'nameNorm': serializer.toJson<String>(nameNorm),
      'logo': serializer.toJson<String?>(logo),
      'category': serializer.toJson<String?>(category),
      'frequencyMhz': serializer.toJson<int?>(frequencyMhz),
      'polarization': serializer.toJson<String?>(polarization),
      'symbolRate': serializer.toJson<int?>(symbolRate),
      'frequencyNote': serializer.toJson<String?>(frequencyNote),
      'access': serializer.toJson<String?>(access),
      'provider': serializer.toJson<String?>(provider),
      'package': serializer.toJson<String?>(package),
      'beam': serializer.toJson<String?>(beam),
      'country': serializer.toJson<String?>(country),
      'frequencyChangedAt': serializer.toJson<DateTime?>(frequencyChangedAt),
      'syncedAt': serializer.toJson<DateTime>(syncedAt),
    };
  }

  StoredCarriage copyWith({
    int? id,
    int? satelliteId,
    String? name,
    Value<String?> displayName = const Value.absent(),
    String? nameNorm,
    Value<String?> logo = const Value.absent(),
    Value<String?> category = const Value.absent(),
    Value<int?> frequencyMhz = const Value.absent(),
    Value<String?> polarization = const Value.absent(),
    Value<int?> symbolRate = const Value.absent(),
    Value<String?> frequencyNote = const Value.absent(),
    Value<String?> access = const Value.absent(),
    Value<String?> provider = const Value.absent(),
    Value<String?> package = const Value.absent(),
    Value<String?> beam = const Value.absent(),
    Value<String?> country = const Value.absent(),
    Value<DateTime?> frequencyChangedAt = const Value.absent(),
    DateTime? syncedAt,
  }) => StoredCarriage(
    id: id ?? this.id,
    satelliteId: satelliteId ?? this.satelliteId,
    name: name ?? this.name,
    displayName: displayName.present ? displayName.value : this.displayName,
    nameNorm: nameNorm ?? this.nameNorm,
    logo: logo.present ? logo.value : this.logo,
    category: category.present ? category.value : this.category,
    frequencyMhz: frequencyMhz.present ? frequencyMhz.value : this.frequencyMhz,
    polarization: polarization.present ? polarization.value : this.polarization,
    symbolRate: symbolRate.present ? symbolRate.value : this.symbolRate,
    frequencyNote: frequencyNote.present
        ? frequencyNote.value
        : this.frequencyNote,
    access: access.present ? access.value : this.access,
    provider: provider.present ? provider.value : this.provider,
    package: package.present ? package.value : this.package,
    beam: beam.present ? beam.value : this.beam,
    country: country.present ? country.value : this.country,
    frequencyChangedAt: frequencyChangedAt.present
        ? frequencyChangedAt.value
        : this.frequencyChangedAt,
    syncedAt: syncedAt ?? this.syncedAt,
  );
  StoredCarriage copyWithCompanion(CarriagesCompanion data) {
    return StoredCarriage(
      id: data.id.present ? data.id.value : this.id,
      satelliteId: data.satelliteId.present
          ? data.satelliteId.value
          : this.satelliteId,
      name: data.name.present ? data.name.value : this.name,
      displayName: data.displayName.present
          ? data.displayName.value
          : this.displayName,
      nameNorm: data.nameNorm.present ? data.nameNorm.value : this.nameNorm,
      logo: data.logo.present ? data.logo.value : this.logo,
      category: data.category.present ? data.category.value : this.category,
      frequencyMhz: data.frequencyMhz.present
          ? data.frequencyMhz.value
          : this.frequencyMhz,
      polarization: data.polarization.present
          ? data.polarization.value
          : this.polarization,
      symbolRate: data.symbolRate.present
          ? data.symbolRate.value
          : this.symbolRate,
      frequencyNote: data.frequencyNote.present
          ? data.frequencyNote.value
          : this.frequencyNote,
      access: data.access.present ? data.access.value : this.access,
      provider: data.provider.present ? data.provider.value : this.provider,
      package: data.package.present ? data.package.value : this.package,
      beam: data.beam.present ? data.beam.value : this.beam,
      country: data.country.present ? data.country.value : this.country,
      frequencyChangedAt: data.frequencyChangedAt.present
          ? data.frequencyChangedAt.value
          : this.frequencyChangedAt,
      syncedAt: data.syncedAt.present ? data.syncedAt.value : this.syncedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StoredCarriage(')
          ..write('id: $id, ')
          ..write('satelliteId: $satelliteId, ')
          ..write('name: $name, ')
          ..write('displayName: $displayName, ')
          ..write('nameNorm: $nameNorm, ')
          ..write('logo: $logo, ')
          ..write('category: $category, ')
          ..write('frequencyMhz: $frequencyMhz, ')
          ..write('polarization: $polarization, ')
          ..write('symbolRate: $symbolRate, ')
          ..write('frequencyNote: $frequencyNote, ')
          ..write('access: $access, ')
          ..write('provider: $provider, ')
          ..write('package: $package, ')
          ..write('beam: $beam, ')
          ..write('country: $country, ')
          ..write('frequencyChangedAt: $frequencyChangedAt, ')
          ..write('syncedAt: $syncedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    satelliteId,
    name,
    displayName,
    nameNorm,
    logo,
    category,
    frequencyMhz,
    polarization,
    symbolRate,
    frequencyNote,
    access,
    provider,
    package,
    beam,
    country,
    frequencyChangedAt,
    syncedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StoredCarriage &&
          other.id == this.id &&
          other.satelliteId == this.satelliteId &&
          other.name == this.name &&
          other.displayName == this.displayName &&
          other.nameNorm == this.nameNorm &&
          other.logo == this.logo &&
          other.category == this.category &&
          other.frequencyMhz == this.frequencyMhz &&
          other.polarization == this.polarization &&
          other.symbolRate == this.symbolRate &&
          other.frequencyNote == this.frequencyNote &&
          other.access == this.access &&
          other.provider == this.provider &&
          other.package == this.package &&
          other.beam == this.beam &&
          other.country == this.country &&
          other.frequencyChangedAt == this.frequencyChangedAt &&
          other.syncedAt == this.syncedAt);
}

class CarriagesCompanion extends UpdateCompanion<StoredCarriage> {
  final Value<int> id;
  final Value<int> satelliteId;
  final Value<String> name;
  final Value<String?> displayName;
  final Value<String> nameNorm;
  final Value<String?> logo;
  final Value<String?> category;
  final Value<int?> frequencyMhz;
  final Value<String?> polarization;
  final Value<int?> symbolRate;
  final Value<String?> frequencyNote;
  final Value<String?> access;
  final Value<String?> provider;
  final Value<String?> package;
  final Value<String?> beam;
  final Value<String?> country;
  final Value<DateTime?> frequencyChangedAt;
  final Value<DateTime> syncedAt;
  const CarriagesCompanion({
    this.id = const Value.absent(),
    this.satelliteId = const Value.absent(),
    this.name = const Value.absent(),
    this.displayName = const Value.absent(),
    this.nameNorm = const Value.absent(),
    this.logo = const Value.absent(),
    this.category = const Value.absent(),
    this.frequencyMhz = const Value.absent(),
    this.polarization = const Value.absent(),
    this.symbolRate = const Value.absent(),
    this.frequencyNote = const Value.absent(),
    this.access = const Value.absent(),
    this.provider = const Value.absent(),
    this.package = const Value.absent(),
    this.beam = const Value.absent(),
    this.country = const Value.absent(),
    this.frequencyChangedAt = const Value.absent(),
    this.syncedAt = const Value.absent(),
  });
  CarriagesCompanion.insert({
    this.id = const Value.absent(),
    required int satelliteId,
    required String name,
    this.displayName = const Value.absent(),
    required String nameNorm,
    this.logo = const Value.absent(),
    this.category = const Value.absent(),
    this.frequencyMhz = const Value.absent(),
    this.polarization = const Value.absent(),
    this.symbolRate = const Value.absent(),
    this.frequencyNote = const Value.absent(),
    this.access = const Value.absent(),
    this.provider = const Value.absent(),
    this.package = const Value.absent(),
    this.beam = const Value.absent(),
    this.country = const Value.absent(),
    this.frequencyChangedAt = const Value.absent(),
    required DateTime syncedAt,
  }) : satelliteId = Value(satelliteId),
       name = Value(name),
       nameNorm = Value(nameNorm),
       syncedAt = Value(syncedAt);
  static Insertable<StoredCarriage> custom({
    Expression<int>? id,
    Expression<int>? satelliteId,
    Expression<String>? name,
    Expression<String>? displayName,
    Expression<String>? nameNorm,
    Expression<String>? logo,
    Expression<String>? category,
    Expression<int>? frequencyMhz,
    Expression<String>? polarization,
    Expression<int>? symbolRate,
    Expression<String>? frequencyNote,
    Expression<String>? access,
    Expression<String>? provider,
    Expression<String>? package,
    Expression<String>? beam,
    Expression<String>? country,
    Expression<DateTime>? frequencyChangedAt,
    Expression<DateTime>? syncedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (satelliteId != null) 'satellite_id': satelliteId,
      if (name != null) 'name': name,
      if (displayName != null) 'display_name': displayName,
      if (nameNorm != null) 'name_norm': nameNorm,
      if (logo != null) 'logo': logo,
      if (category != null) 'category': category,
      if (frequencyMhz != null) 'frequency_mhz': frequencyMhz,
      if (polarization != null) 'polarization': polarization,
      if (symbolRate != null) 'symbol_rate': symbolRate,
      if (frequencyNote != null) 'frequency_note': frequencyNote,
      if (access != null) 'access': access,
      if (provider != null) 'provider': provider,
      if (package != null) 'package': package,
      if (beam != null) 'beam': beam,
      if (country != null) 'country': country,
      if (frequencyChangedAt != null)
        'frequency_changed_at': frequencyChangedAt,
      if (syncedAt != null) 'synced_at': syncedAt,
    });
  }

  CarriagesCompanion copyWith({
    Value<int>? id,
    Value<int>? satelliteId,
    Value<String>? name,
    Value<String?>? displayName,
    Value<String>? nameNorm,
    Value<String?>? logo,
    Value<String?>? category,
    Value<int?>? frequencyMhz,
    Value<String?>? polarization,
    Value<int?>? symbolRate,
    Value<String?>? frequencyNote,
    Value<String?>? access,
    Value<String?>? provider,
    Value<String?>? package,
    Value<String?>? beam,
    Value<String?>? country,
    Value<DateTime?>? frequencyChangedAt,
    Value<DateTime>? syncedAt,
  }) {
    return CarriagesCompanion(
      id: id ?? this.id,
      satelliteId: satelliteId ?? this.satelliteId,
      name: name ?? this.name,
      displayName: displayName ?? this.displayName,
      nameNorm: nameNorm ?? this.nameNorm,
      logo: logo ?? this.logo,
      category: category ?? this.category,
      frequencyMhz: frequencyMhz ?? this.frequencyMhz,
      polarization: polarization ?? this.polarization,
      symbolRate: symbolRate ?? this.symbolRate,
      frequencyNote: frequencyNote ?? this.frequencyNote,
      access: access ?? this.access,
      provider: provider ?? this.provider,
      package: package ?? this.package,
      beam: beam ?? this.beam,
      country: country ?? this.country,
      frequencyChangedAt: frequencyChangedAt ?? this.frequencyChangedAt,
      syncedAt: syncedAt ?? this.syncedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (satelliteId.present) {
      map['satellite_id'] = Variable<int>(satelliteId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (displayName.present) {
      map['display_name'] = Variable<String>(displayName.value);
    }
    if (nameNorm.present) {
      map['name_norm'] = Variable<String>(nameNorm.value);
    }
    if (logo.present) {
      map['logo'] = Variable<String>(logo.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (frequencyMhz.present) {
      map['frequency_mhz'] = Variable<int>(frequencyMhz.value);
    }
    if (polarization.present) {
      map['polarization'] = Variable<String>(polarization.value);
    }
    if (symbolRate.present) {
      map['symbol_rate'] = Variable<int>(symbolRate.value);
    }
    if (frequencyNote.present) {
      map['frequency_note'] = Variable<String>(frequencyNote.value);
    }
    if (access.present) {
      map['access'] = Variable<String>(access.value);
    }
    if (provider.present) {
      map['provider'] = Variable<String>(provider.value);
    }
    if (package.present) {
      map['package'] = Variable<String>(package.value);
    }
    if (beam.present) {
      map['beam'] = Variable<String>(beam.value);
    }
    if (country.present) {
      map['country'] = Variable<String>(country.value);
    }
    if (frequencyChangedAt.present) {
      map['frequency_changed_at'] = Variable<DateTime>(
        frequencyChangedAt.value,
      );
    }
    if (syncedAt.present) {
      map['synced_at'] = Variable<DateTime>(syncedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CarriagesCompanion(')
          ..write('id: $id, ')
          ..write('satelliteId: $satelliteId, ')
          ..write('name: $name, ')
          ..write('displayName: $displayName, ')
          ..write('nameNorm: $nameNorm, ')
          ..write('logo: $logo, ')
          ..write('category: $category, ')
          ..write('frequencyMhz: $frequencyMhz, ')
          ..write('polarization: $polarization, ')
          ..write('symbolRate: $symbolRate, ')
          ..write('frequencyNote: $frequencyNote, ')
          ..write('access: $access, ')
          ..write('provider: $provider, ')
          ..write('package: $package, ')
          ..write('beam: $beam, ')
          ..write('country: $country, ')
          ..write('frequencyChangedAt: $frequencyChangedAt, ')
          ..write('syncedAt: $syncedAt')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $MatchesTable matches = $MatchesTable(this);
  late final $MatchWindowsTable matchWindows = $MatchWindowsTable(this);
  late final $CachedDocumentsTable cachedDocuments = $CachedDocumentsTable(
    this,
  );
  late final $AppSettingsTableTable appSettingsTable = $AppSettingsTableTable(
    this,
  );
  late final $FollowsTable follows = $FollowsTable(this);
  late final $SyncStateTable syncState = $SyncStateTable(this);
  late final $CarriagesTable carriages = $CarriagesTable(this);
  late final Index carriagesSatelliteIdx = Index(
    'carriages_satellite_idx',
    'CREATE INDEX carriages_satellite_idx ON carriages (satellite_id)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    matches,
    matchWindows,
    cachedDocuments,
    appSettingsTable,
    follows,
    syncState,
    carriages,
    carriagesSatelliteIdx,
  ];
}

typedef $$MatchesTableCreateCompanionBuilder = MatchesCompanion Function({
  Value<int> id,
  required String sport,
  Value<DateTime?> kickoffAt,
  required bool timeTbd,
  required String matchDate,
  required String status,
  required bool estimated,
  Value<String?> period,
  Value<String?> minute,
  Value<String?> scoreJson,
  Value<String?> statusLabel,
  required String competitionJson,
  required String homeJson,
  required String awayJson,
  required String broadcastJson,
  Value<String?> commentatorJson,
  required DateTime updatedAt,
});
typedef $$MatchesTableUpdateCompanionBuilder = MatchesCompanion Function({
  Value<int> id,
  Value<String> sport,
  Value<DateTime?> kickoffAt,
  Value<bool> timeTbd,
  Value<String> matchDate,
  Value<String> status,
  Value<bool> estimated,
  Value<String?> period,
  Value<String?> minute,
  Value<String?> scoreJson,
  Value<String?> statusLabel,
  Value<String> competitionJson,
  Value<String> homeJson,
  Value<String> awayJson,
  Value<String> broadcastJson,
  Value<String?> commentatorJson,
  Value<DateTime> updatedAt,
});

class $$MatchesTableFilterComposer
    extends Composer<_$AppDatabase, $MatchesTable> {
  $$MatchesTableFilterComposer({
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

  ColumnFilters<String> get sport => $composableBuilder(
    column: $table.sport,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get kickoffAt => $composableBuilder(
    column: $table.kickoffAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get timeTbd => $composableBuilder(
    column: $table.timeTbd,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get matchDate => $composableBuilder(
    column: $table.matchDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get estimated => $composableBuilder(
    column: $table.estimated,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get period => $composableBuilder(
    column: $table.period,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get minute => $composableBuilder(
    column: $table.minute,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get scoreJson => $composableBuilder(
    column: $table.scoreJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get statusLabel => $composableBuilder(
    column: $table.statusLabel,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get competitionJson => $composableBuilder(
    column: $table.competitionJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get homeJson => $composableBuilder(
    column: $table.homeJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get awayJson => $composableBuilder(
    column: $table.awayJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get broadcastJson => $composableBuilder(
    column: $table.broadcastJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get commentatorJson => $composableBuilder(
    column: $table.commentatorJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$MatchesTableOrderingComposer
    extends Composer<_$AppDatabase, $MatchesTable> {
  $$MatchesTableOrderingComposer({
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

  ColumnOrderings<String> get sport => $composableBuilder(
    column: $table.sport,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get kickoffAt => $composableBuilder(
    column: $table.kickoffAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get timeTbd => $composableBuilder(
    column: $table.timeTbd,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get matchDate => $composableBuilder(
    column: $table.matchDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get estimated => $composableBuilder(
    column: $table.estimated,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get period => $composableBuilder(
    column: $table.period,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get minute => $composableBuilder(
    column: $table.minute,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get scoreJson => $composableBuilder(
    column: $table.scoreJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get statusLabel => $composableBuilder(
    column: $table.statusLabel,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get competitionJson => $composableBuilder(
    column: $table.competitionJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get homeJson => $composableBuilder(
    column: $table.homeJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get awayJson => $composableBuilder(
    column: $table.awayJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get broadcastJson => $composableBuilder(
    column: $table.broadcastJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get commentatorJson => $composableBuilder(
    column: $table.commentatorJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$MatchesTableAnnotationComposer
    extends Composer<_$AppDatabase, $MatchesTable> {
  $$MatchesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get sport =>
      $composableBuilder(column: $table.sport, builder: (column) => column);

  GeneratedColumn<DateTime> get kickoffAt =>
      $composableBuilder(column: $table.kickoffAt, builder: (column) => column);

  GeneratedColumn<bool> get timeTbd =>
      $composableBuilder(column: $table.timeTbd, builder: (column) => column);

  GeneratedColumn<String> get matchDate =>
      $composableBuilder(column: $table.matchDate, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<bool> get estimated =>
      $composableBuilder(column: $table.estimated, builder: (column) => column);

  GeneratedColumn<String> get period =>
      $composableBuilder(column: $table.period, builder: (column) => column);

  GeneratedColumn<String> get minute =>
      $composableBuilder(column: $table.minute, builder: (column) => column);

  GeneratedColumn<String> get scoreJson =>
      $composableBuilder(column: $table.scoreJson, builder: (column) => column);

  GeneratedColumn<String> get statusLabel => $composableBuilder(
    column: $table.statusLabel,
    builder: (column) => column,
  );

  GeneratedColumn<String> get competitionJson => $composableBuilder(
    column: $table.competitionJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get homeJson =>
      $composableBuilder(column: $table.homeJson, builder: (column) => column);

  GeneratedColumn<String> get awayJson =>
      $composableBuilder(column: $table.awayJson, builder: (column) => column);

  GeneratedColumn<String> get broadcastJson => $composableBuilder(
    column: $table.broadcastJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get commentatorJson => $composableBuilder(
    column: $table.commentatorJson,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$MatchesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $MatchesTable,
          StoredMatch,
          $$MatchesTableFilterComposer,
          $$MatchesTableOrderingComposer,
          $$MatchesTableAnnotationComposer,
          $$MatchesTableCreateCompanionBuilder,
          $$MatchesTableUpdateCompanionBuilder,
          (
            StoredMatch,
            BaseReferences<_$AppDatabase, $MatchesTable, StoredMatch>,
          ),
          StoredMatch,
          PrefetchHooks Function()
        > {
  $$MatchesTableTableManager(_$AppDatabase db, $MatchesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MatchesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MatchesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MatchesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> sport = const Value.absent(),
                Value<DateTime?> kickoffAt = const Value.absent(),
                Value<bool> timeTbd = const Value.absent(),
                Value<String> matchDate = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<bool> estimated = const Value.absent(),
                Value<String?> period = const Value.absent(),
                Value<String?> minute = const Value.absent(),
                Value<String?> scoreJson = const Value.absent(),
                Value<String?> statusLabel = const Value.absent(),
                Value<String> competitionJson = const Value.absent(),
                Value<String> homeJson = const Value.absent(),
                Value<String> awayJson = const Value.absent(),
                Value<String> broadcastJson = const Value.absent(),
                Value<String?> commentatorJson = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
              }) => MatchesCompanion(
                id: id,
                sport: sport,
                kickoffAt: kickoffAt,
                timeTbd: timeTbd,
                matchDate: matchDate,
                status: status,
                estimated: estimated,
                period: period,
                minute: minute,
                scoreJson: scoreJson,
                statusLabel: statusLabel,
                competitionJson: competitionJson,
                homeJson: homeJson,
                awayJson: awayJson,
                broadcastJson: broadcastJson,
                commentatorJson: commentatorJson,
                updatedAt: updatedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String sport,
                Value<DateTime?> kickoffAt = const Value.absent(),
                required bool timeTbd,
                required String matchDate,
                required String status,
                required bool estimated,
                Value<String?> period = const Value.absent(),
                Value<String?> minute = const Value.absent(),
                Value<String?> scoreJson = const Value.absent(),
                Value<String?> statusLabel = const Value.absent(),
                required String competitionJson,
                required String homeJson,
                required String awayJson,
                required String broadcastJson,
                Value<String?> commentatorJson = const Value.absent(),
                required DateTime updatedAt,
              }) => MatchesCompanion.insert(
                id: id,
                sport: sport,
                kickoffAt: kickoffAt,
                timeTbd: timeTbd,
                matchDate: matchDate,
                status: status,
                estimated: estimated,
                period: period,
                minute: minute,
                scoreJson: scoreJson,
                statusLabel: statusLabel,
                competitionJson: competitionJson,
                homeJson: homeJson,
                awayJson: awayJson,
                broadcastJson: broadcastJson,
                commentatorJson: commentatorJson,
                updatedAt: updatedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$MatchesTable, StoredMatch>(table),
                  BaseReferences<_$AppDatabase, $MatchesTable, StoredMatch>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$MatchesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $MatchesTable,
      StoredMatch,
      $$MatchesTableFilterComposer,
      $$MatchesTableOrderingComposer,
      $$MatchesTableAnnotationComposer,
      $$MatchesTableCreateCompanionBuilder,
      $$MatchesTableUpdateCompanionBuilder,
      (StoredMatch, BaseReferences<_$AppDatabase, $MatchesTable, StoredMatch>),
      StoredMatch,
      PrefetchHooks Function()
    >;
typedef $$MatchWindowsTableCreateCompanionBuilder =
    MatchWindowsCompanion Function({
      required String day,
      Value<String?> etag,
      required DateTime fetchedAt,
      Value<int> rowid,
    });
typedef $$MatchWindowsTableUpdateCompanionBuilder =
    MatchWindowsCompanion Function({
      Value<String> day,
      Value<String?> etag,
      Value<DateTime> fetchedAt,
      Value<int> rowid,
    });

class $$MatchWindowsTableFilterComposer
    extends Composer<_$AppDatabase, $MatchWindowsTable> {
  $$MatchWindowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get etag => $composableBuilder(
    column: $table.etag,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get fetchedAt => $composableBuilder(
    column: $table.fetchedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$MatchWindowsTableOrderingComposer
    extends Composer<_$AppDatabase, $MatchWindowsTable> {
  $$MatchWindowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get etag => $composableBuilder(
    column: $table.etag,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get fetchedAt => $composableBuilder(
    column: $table.fetchedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$MatchWindowsTableAnnotationComposer
    extends Composer<_$AppDatabase, $MatchWindowsTable> {
  $$MatchWindowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get day =>
      $composableBuilder(column: $table.day, builder: (column) => column);

  GeneratedColumn<String> get etag =>
      $composableBuilder(column: $table.etag, builder: (column) => column);

  GeneratedColumn<DateTime> get fetchedAt =>
      $composableBuilder(column: $table.fetchedAt, builder: (column) => column);
}

class $$MatchWindowsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $MatchWindowsTable,
          StoredWindow,
          $$MatchWindowsTableFilterComposer,
          $$MatchWindowsTableOrderingComposer,
          $$MatchWindowsTableAnnotationComposer,
          $$MatchWindowsTableCreateCompanionBuilder,
          $$MatchWindowsTableUpdateCompanionBuilder,
          (
            StoredWindow,
            BaseReferences<_$AppDatabase, $MatchWindowsTable, StoredWindow>,
          ),
          StoredWindow,
          PrefetchHooks Function()
        > {
  $$MatchWindowsTableTableManager(_$AppDatabase db, $MatchWindowsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MatchWindowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MatchWindowsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MatchWindowsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> day = const Value.absent(),
                Value<String?> etag = const Value.absent(),
                Value<DateTime> fetchedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MatchWindowsCompanion(
                day: day,
                etag: etag,
                fetchedAt: fetchedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String day,
                Value<String?> etag = const Value.absent(),
                required DateTime fetchedAt,
                Value<int> rowid = const Value.absent(),
              }) => MatchWindowsCompanion.insert(
                day: day,
                etag: etag,
                fetchedAt: fetchedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$MatchWindowsTable, StoredWindow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $MatchWindowsTable,
                    StoredWindow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$MatchWindowsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $MatchWindowsTable,
      StoredWindow,
      $$MatchWindowsTableFilterComposer,
      $$MatchWindowsTableOrderingComposer,
      $$MatchWindowsTableAnnotationComposer,
      $$MatchWindowsTableCreateCompanionBuilder,
      $$MatchWindowsTableUpdateCompanionBuilder,
      (
        StoredWindow,
        BaseReferences<_$AppDatabase, $MatchWindowsTable, StoredWindow>,
      ),
      StoredWindow,
      PrefetchHooks Function()
    >;
typedef $$CachedDocumentsTableCreateCompanionBuilder =
    CachedDocumentsCompanion Function({
      required String key,
      Value<String?> etag,
      required String body,
      required DateTime fetchedAt,
      Value<int> rowid,
    });
typedef $$CachedDocumentsTableUpdateCompanionBuilder =
    CachedDocumentsCompanion Function({
      Value<String> key,
      Value<String?> etag,
      Value<String> body,
      Value<DateTime> fetchedAt,
      Value<int> rowid,
    });

class $$CachedDocumentsTableFilterComposer
    extends Composer<_$AppDatabase, $CachedDocumentsTable> {
  $$CachedDocumentsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get etag => $composableBuilder(
    column: $table.etag,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get fetchedAt => $composableBuilder(
    column: $table.fetchedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CachedDocumentsTableOrderingComposer
    extends Composer<_$AppDatabase, $CachedDocumentsTable> {
  $$CachedDocumentsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get etag => $composableBuilder(
    column: $table.etag,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get fetchedAt => $composableBuilder(
    column: $table.fetchedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CachedDocumentsTableAnnotationComposer
    extends Composer<_$AppDatabase, $CachedDocumentsTable> {
  $$CachedDocumentsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get etag =>
      $composableBuilder(column: $table.etag, builder: (column) => column);

  GeneratedColumn<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => column);

  GeneratedColumn<DateTime> get fetchedAt =>
      $composableBuilder(column: $table.fetchedAt, builder: (column) => column);
}

class $$CachedDocumentsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CachedDocumentsTable,
          StoredDocument,
          $$CachedDocumentsTableFilterComposer,
          $$CachedDocumentsTableOrderingComposer,
          $$CachedDocumentsTableAnnotationComposer,
          $$CachedDocumentsTableCreateCompanionBuilder,
          $$CachedDocumentsTableUpdateCompanionBuilder,
          (
            StoredDocument,
            BaseReferences<
              _$AppDatabase,
              $CachedDocumentsTable,
              StoredDocument
            >,
          ),
          StoredDocument,
          PrefetchHooks Function()
        > {
  $$CachedDocumentsTableTableManager(
    _$AppDatabase db,
    $CachedDocumentsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CachedDocumentsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CachedDocumentsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CachedDocumentsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<String?> etag = const Value.absent(),
                Value<String> body = const Value.absent(),
                Value<DateTime> fetchedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CachedDocumentsCompanion(
                key: key,
                etag: etag,
                body: body,
                fetchedAt: fetchedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String key,
                Value<String?> etag = const Value.absent(),
                required String body,
                required DateTime fetchedAt,
                Value<int> rowid = const Value.absent(),
              }) => CachedDocumentsCompanion.insert(
                key: key,
                etag: etag,
                body: body,
                fetchedAt: fetchedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CachedDocumentsTable, StoredDocument>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $CachedDocumentsTable,
                    StoredDocument
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CachedDocumentsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CachedDocumentsTable,
      StoredDocument,
      $$CachedDocumentsTableFilterComposer,
      $$CachedDocumentsTableOrderingComposer,
      $$CachedDocumentsTableAnnotationComposer,
      $$CachedDocumentsTableCreateCompanionBuilder,
      $$CachedDocumentsTableUpdateCompanionBuilder,
      (
        StoredDocument,
        BaseReferences<_$AppDatabase, $CachedDocumentsTable, StoredDocument>,
      ),
      StoredDocument,
      PrefetchHooks Function()
    >;
typedef $$AppSettingsTableTableCreateCompanionBuilder =
    AppSettingsTableCompanion Function({
      required String key,
      required String value,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$AppSettingsTableTableUpdateCompanionBuilder =
    AppSettingsTableCompanion Function({
      Value<String> key,
      Value<String> value,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$AppSettingsTableTableFilterComposer
    extends Composer<_$AppDatabase, $AppSettingsTableTable> {
  $$AppSettingsTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AppSettingsTableTableOrderingComposer
    extends Composer<_$AppDatabase, $AppSettingsTableTable> {
  $$AppSettingsTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AppSettingsTableTableAnnotationComposer
    extends Composer<_$AppDatabase, $AppSettingsTableTable> {
  $$AppSettingsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$AppSettingsTableTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AppSettingsTableTable,
          StoredSetting,
          $$AppSettingsTableTableFilterComposer,
          $$AppSettingsTableTableOrderingComposer,
          $$AppSettingsTableTableAnnotationComposer,
          $$AppSettingsTableTableCreateCompanionBuilder,
          $$AppSettingsTableTableUpdateCompanionBuilder,
          (
            StoredSetting,
            BaseReferences<
              _$AppDatabase,
              $AppSettingsTableTable,
              StoredSetting
            >,
          ),
          StoredSetting,
          PrefetchHooks Function()
        > {
  $$AppSettingsTableTableTableManager(
    _$AppDatabase db,
    $AppSettingsTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AppSettingsTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AppSettingsTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AppSettingsTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<String> value = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AppSettingsTableCompanion(
                key: key,
                value: value,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String key,
                required String value,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => AppSettingsTableCompanion.insert(
                key: key,
                value: value,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AppSettingsTableTable, StoredSetting>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $AppSettingsTableTable,
                    StoredSetting
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AppSettingsTableTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AppSettingsTableTable,
      StoredSetting,
      $$AppSettingsTableTableFilterComposer,
      $$AppSettingsTableTableOrderingComposer,
      $$AppSettingsTableTableAnnotationComposer,
      $$AppSettingsTableTableCreateCompanionBuilder,
      $$AppSettingsTableTableUpdateCompanionBuilder,
      (
        StoredSetting,
        BaseReferences<_$AppDatabase, $AppSettingsTableTable, StoredSetting>,
      ),
      StoredSetting,
      PrefetchHooks Function()
    >;
typedef $$FollowsTableCreateCompanionBuilder = FollowsCompanion Function({
  required String kind,
  required int targetId,
  required DateTime createdAt,
  Value<int> rowid,
});
typedef $$FollowsTableUpdateCompanionBuilder = FollowsCompanion Function({
  Value<String> kind,
  Value<int> targetId,
  Value<DateTime> createdAt,
  Value<int> rowid,
});

class $$FollowsTableFilterComposer
    extends Composer<_$AppDatabase, $FollowsTable> {
  $$FollowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get targetId => $composableBuilder(
    column: $table.targetId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FollowsTableOrderingComposer
    extends Composer<_$AppDatabase, $FollowsTable> {
  $$FollowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get targetId => $composableBuilder(
    column: $table.targetId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FollowsTableAnnotationComposer
    extends Composer<_$AppDatabase, $FollowsTable> {
  $$FollowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<int> get targetId =>
      $composableBuilder(column: $table.targetId, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$FollowsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $FollowsTable,
          StoredFollow,
          $$FollowsTableFilterComposer,
          $$FollowsTableOrderingComposer,
          $$FollowsTableAnnotationComposer,
          $$FollowsTableCreateCompanionBuilder,
          $$FollowsTableUpdateCompanionBuilder,
          (
            StoredFollow,
            BaseReferences<_$AppDatabase, $FollowsTable, StoredFollow>,
          ),
          StoredFollow,
          PrefetchHooks Function()
        > {
  $$FollowsTableTableManager(_$AppDatabase db, $FollowsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FollowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FollowsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FollowsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> kind = const Value.absent(),
                Value<int> targetId = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FollowsCompanion(
                kind: kind,
                targetId: targetId,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String kind,
                required int targetId,
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => FollowsCompanion.insert(
                kind: kind,
                targetId: targetId,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FollowsTable, StoredFollow>(table),
                  BaseReferences<_$AppDatabase, $FollowsTable, StoredFollow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FollowsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $FollowsTable,
      StoredFollow,
      $$FollowsTableFilterComposer,
      $$FollowsTableOrderingComposer,
      $$FollowsTableAnnotationComposer,
      $$FollowsTableCreateCompanionBuilder,
      $$FollowsTableUpdateCompanionBuilder,
      (
        StoredFollow,
        BaseReferences<_$AppDatabase, $FollowsTable, StoredFollow>,
      ),
      StoredFollow,
      PrefetchHooks Function()
    >;
typedef $$SyncStateTableCreateCompanionBuilder = SyncStateCompanion Function({
  required String key,
  required bool dirty,
  Value<String?> lastError,
  Value<DateTime?> attemptedAt,
  Value<int> rowid,
});
typedef $$SyncStateTableUpdateCompanionBuilder = SyncStateCompanion Function({
  Value<String> key,
  Value<bool> dirty,
  Value<String?> lastError,
  Value<DateTime?> attemptedAt,
  Value<int> rowid,
});

class $$SyncStateTableFilterComposer
    extends Composer<_$AppDatabase, $SyncStateTable> {
  $$SyncStateTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get dirty => $composableBuilder(
    column: $table.dirty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastError => $composableBuilder(
    column: $table.lastError,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get attemptedAt => $composableBuilder(
    column: $table.attemptedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SyncStateTableOrderingComposer
    extends Composer<_$AppDatabase, $SyncStateTable> {
  $$SyncStateTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get dirty => $composableBuilder(
    column: $table.dirty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastError => $composableBuilder(
    column: $table.lastError,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get attemptedAt => $composableBuilder(
    column: $table.attemptedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SyncStateTableAnnotationComposer
    extends Composer<_$AppDatabase, $SyncStateTable> {
  $$SyncStateTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<bool> get dirty =>
      $composableBuilder(column: $table.dirty, builder: (column) => column);

  GeneratedColumn<String> get lastError =>
      $composableBuilder(column: $table.lastError, builder: (column) => column);

  GeneratedColumn<DateTime> get attemptedAt => $composableBuilder(
    column: $table.attemptedAt,
    builder: (column) => column,
  );
}

class $$SyncStateTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SyncStateTable,
          StoredSyncState,
          $$SyncStateTableFilterComposer,
          $$SyncStateTableOrderingComposer,
          $$SyncStateTableAnnotationComposer,
          $$SyncStateTableCreateCompanionBuilder,
          $$SyncStateTableUpdateCompanionBuilder,
          (
            StoredSyncState,
            BaseReferences<_$AppDatabase, $SyncStateTable, StoredSyncState>,
          ),
          StoredSyncState,
          PrefetchHooks Function()
        > {
  $$SyncStateTableTableManager(_$AppDatabase db, $SyncStateTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncStateTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncStateTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncStateTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<bool> dirty = const Value.absent(),
                Value<String?> lastError = const Value.absent(),
                Value<DateTime?> attemptedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncStateCompanion(
                key: key,
                dirty: dirty,
                lastError: lastError,
                attemptedAt: attemptedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String key,
                required bool dirty,
                Value<String?> lastError = const Value.absent(),
                Value<DateTime?> attemptedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncStateCompanion.insert(
                key: key,
                dirty: dirty,
                lastError: lastError,
                attemptedAt: attemptedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SyncStateTable, StoredSyncState>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $SyncStateTable,
                    StoredSyncState
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SyncStateTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SyncStateTable,
      StoredSyncState,
      $$SyncStateTableFilterComposer,
      $$SyncStateTableOrderingComposer,
      $$SyncStateTableAnnotationComposer,
      $$SyncStateTableCreateCompanionBuilder,
      $$SyncStateTableUpdateCompanionBuilder,
      (
        StoredSyncState,
        BaseReferences<_$AppDatabase, $SyncStateTable, StoredSyncState>,
      ),
      StoredSyncState,
      PrefetchHooks Function()
    >;
typedef $$CarriagesTableCreateCompanionBuilder = CarriagesCompanion Function({
  Value<int> id,
  required int satelliteId,
  required String name,
  Value<String?> displayName,
  required String nameNorm,
  Value<String?> logo,
  Value<String?> category,
  Value<int?> frequencyMhz,
  Value<String?> polarization,
  Value<int?> symbolRate,
  Value<String?> frequencyNote,
  Value<String?> access,
  Value<String?> provider,
  Value<String?> package,
  Value<String?> beam,
  Value<String?> country,
  Value<DateTime?> frequencyChangedAt,
  required DateTime syncedAt,
});
typedef $$CarriagesTableUpdateCompanionBuilder = CarriagesCompanion Function({
  Value<int> id,
  Value<int> satelliteId,
  Value<String> name,
  Value<String?> displayName,
  Value<String> nameNorm,
  Value<String?> logo,
  Value<String?> category,
  Value<int?> frequencyMhz,
  Value<String?> polarization,
  Value<int?> symbolRate,
  Value<String?> frequencyNote,
  Value<String?> access,
  Value<String?> provider,
  Value<String?> package,
  Value<String?> beam,
  Value<String?> country,
  Value<DateTime?> frequencyChangedAt,
  Value<DateTime> syncedAt,
});

class $$CarriagesTableFilterComposer
    extends Composer<_$AppDatabase, $CarriagesTable> {
  $$CarriagesTableFilterComposer({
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

  ColumnFilters<int> get satelliteId => $composableBuilder(
    column: $table.satelliteId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get displayName => $composableBuilder(
    column: $table.displayName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nameNorm => $composableBuilder(
    column: $table.nameNorm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get logo => $composableBuilder(
    column: $table.logo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get frequencyMhz => $composableBuilder(
    column: $table.frequencyMhz,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get polarization => $composableBuilder(
    column: $table.polarization,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get symbolRate => $composableBuilder(
    column: $table.symbolRate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get frequencyNote => $composableBuilder(
    column: $table.frequencyNote,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get access => $composableBuilder(
    column: $table.access,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get provider => $composableBuilder(
    column: $table.provider,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get package => $composableBuilder(
    column: $table.package,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get beam => $composableBuilder(
    column: $table.beam,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get country => $composableBuilder(
    column: $table.country,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get frequencyChangedAt => $composableBuilder(
    column: $table.frequencyChangedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get syncedAt => $composableBuilder(
    column: $table.syncedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CarriagesTableOrderingComposer
    extends Composer<_$AppDatabase, $CarriagesTable> {
  $$CarriagesTableOrderingComposer({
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

  ColumnOrderings<int> get satelliteId => $composableBuilder(
    column: $table.satelliteId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get displayName => $composableBuilder(
    column: $table.displayName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nameNorm => $composableBuilder(
    column: $table.nameNorm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get logo => $composableBuilder(
    column: $table.logo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get frequencyMhz => $composableBuilder(
    column: $table.frequencyMhz,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get polarization => $composableBuilder(
    column: $table.polarization,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get symbolRate => $composableBuilder(
    column: $table.symbolRate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get frequencyNote => $composableBuilder(
    column: $table.frequencyNote,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get access => $composableBuilder(
    column: $table.access,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get provider => $composableBuilder(
    column: $table.provider,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get package => $composableBuilder(
    column: $table.package,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get beam => $composableBuilder(
    column: $table.beam,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get country => $composableBuilder(
    column: $table.country,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get frequencyChangedAt => $composableBuilder(
    column: $table.frequencyChangedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get syncedAt => $composableBuilder(
    column: $table.syncedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CarriagesTableAnnotationComposer
    extends Composer<_$AppDatabase, $CarriagesTable> {
  $$CarriagesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get satelliteId => $composableBuilder(
    column: $table.satelliteId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get displayName => $composableBuilder(
    column: $table.displayName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get nameNorm =>
      $composableBuilder(column: $table.nameNorm, builder: (column) => column);

  GeneratedColumn<String> get logo =>
      $composableBuilder(column: $table.logo, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<int> get frequencyMhz => $composableBuilder(
    column: $table.frequencyMhz,
    builder: (column) => column,
  );

  GeneratedColumn<String> get polarization => $composableBuilder(
    column: $table.polarization,
    builder: (column) => column,
  );

  GeneratedColumn<int> get symbolRate => $composableBuilder(
    column: $table.symbolRate,
    builder: (column) => column,
  );

  GeneratedColumn<String> get frequencyNote => $composableBuilder(
    column: $table.frequencyNote,
    builder: (column) => column,
  );

  GeneratedColumn<String> get access =>
      $composableBuilder(column: $table.access, builder: (column) => column);

  GeneratedColumn<String> get provider =>
      $composableBuilder(column: $table.provider, builder: (column) => column);

  GeneratedColumn<String> get package =>
      $composableBuilder(column: $table.package, builder: (column) => column);

  GeneratedColumn<String> get beam =>
      $composableBuilder(column: $table.beam, builder: (column) => column);

  GeneratedColumn<String> get country =>
      $composableBuilder(column: $table.country, builder: (column) => column);

  GeneratedColumn<DateTime> get frequencyChangedAt => $composableBuilder(
    column: $table.frequencyChangedAt,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get syncedAt =>
      $composableBuilder(column: $table.syncedAt, builder: (column) => column);
}

class $$CarriagesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CarriagesTable,
          StoredCarriage,
          $$CarriagesTableFilterComposer,
          $$CarriagesTableOrderingComposer,
          $$CarriagesTableAnnotationComposer,
          $$CarriagesTableCreateCompanionBuilder,
          $$CarriagesTableUpdateCompanionBuilder,
          (
            StoredCarriage,
            BaseReferences<_$AppDatabase, $CarriagesTable, StoredCarriage>,
          ),
          StoredCarriage,
          PrefetchHooks Function()
        > {
  $$CarriagesTableTableManager(_$AppDatabase db, $CarriagesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CarriagesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CarriagesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CarriagesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> satelliteId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> displayName = const Value.absent(),
                Value<String> nameNorm = const Value.absent(),
                Value<String?> logo = const Value.absent(),
                Value<String?> category = const Value.absent(),
                Value<int?> frequencyMhz = const Value.absent(),
                Value<String?> polarization = const Value.absent(),
                Value<int?> symbolRate = const Value.absent(),
                Value<String?> frequencyNote = const Value.absent(),
                Value<String?> access = const Value.absent(),
                Value<String?> provider = const Value.absent(),
                Value<String?> package = const Value.absent(),
                Value<String?> beam = const Value.absent(),
                Value<String?> country = const Value.absent(),
                Value<DateTime?> frequencyChangedAt = const Value.absent(),
                Value<DateTime> syncedAt = const Value.absent(),
              }) => CarriagesCompanion(
                id: id,
                satelliteId: satelliteId,
                name: name,
                displayName: displayName,
                nameNorm: nameNorm,
                logo: logo,
                category: category,
                frequencyMhz: frequencyMhz,
                polarization: polarization,
                symbolRate: symbolRate,
                frequencyNote: frequencyNote,
                access: access,
                provider: provider,
                package: package,
                beam: beam,
                country: country,
                frequencyChangedAt: frequencyChangedAt,
                syncedAt: syncedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int satelliteId,
                required String name,
                Value<String?> displayName = const Value.absent(),
                required String nameNorm,
                Value<String?> logo = const Value.absent(),
                Value<String?> category = const Value.absent(),
                Value<int?> frequencyMhz = const Value.absent(),
                Value<String?> polarization = const Value.absent(),
                Value<int?> symbolRate = const Value.absent(),
                Value<String?> frequencyNote = const Value.absent(),
                Value<String?> access = const Value.absent(),
                Value<String?> provider = const Value.absent(),
                Value<String?> package = const Value.absent(),
                Value<String?> beam = const Value.absent(),
                Value<String?> country = const Value.absent(),
                Value<DateTime?> frequencyChangedAt = const Value.absent(),
                required DateTime syncedAt,
              }) => CarriagesCompanion.insert(
                id: id,
                satelliteId: satelliteId,
                name: name,
                displayName: displayName,
                nameNorm: nameNorm,
                logo: logo,
                category: category,
                frequencyMhz: frequencyMhz,
                polarization: polarization,
                symbolRate: symbolRate,
                frequencyNote: frequencyNote,
                access: access,
                provider: provider,
                package: package,
                beam: beam,
                country: country,
                frequencyChangedAt: frequencyChangedAt,
                syncedAt: syncedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CarriagesTable, StoredCarriage>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $CarriagesTable,
                    StoredCarriage
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CarriagesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CarriagesTable,
      StoredCarriage,
      $$CarriagesTableFilterComposer,
      $$CarriagesTableOrderingComposer,
      $$CarriagesTableAnnotationComposer,
      $$CarriagesTableCreateCompanionBuilder,
      $$CarriagesTableUpdateCompanionBuilder,
      (
        StoredCarriage,
        BaseReferences<_$AppDatabase, $CarriagesTable, StoredCarriage>,
      ),
      StoredCarriage,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$MatchesTableTableManager get matches =>
      $$MatchesTableTableManager(_db, _db.matches);
  $$MatchWindowsTableTableManager get matchWindows =>
      $$MatchWindowsTableTableManager(_db, _db.matchWindows);
  $$CachedDocumentsTableTableManager get cachedDocuments =>
      $$CachedDocumentsTableTableManager(_db, _db.cachedDocuments);
  $$AppSettingsTableTableTableManager get appSettingsTable =>
      $$AppSettingsTableTableTableManager(_db, _db.appSettingsTable);
  $$FollowsTableTableManager get follows =>
      $$FollowsTableTableManager(_db, _db.follows);
  $$SyncStateTableTableManager get syncState =>
      $$SyncStateTableTableManager(_db, _db.syncState);
  $$CarriagesTableTableManager get carriages =>
      $$CarriagesTableTableManager(_db, _db.carriages);
}
