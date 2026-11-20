// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $AppPreferencesTable extends AppPreferences
    with TableInfo<$AppPreferencesTable, AppPreference> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AppPreferencesTable(this.attachedDatabase, [this._alias]);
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
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'app_preferences';
  @override
  VerificationContext validateIntegrity(
    Insertable<AppPreference> instance, {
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
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  AppPreference map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AppPreference(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $AppPreferencesTable createAlias(String alias) {
    return $AppPreferencesTable(attachedDatabase, alias);
  }
}

class AppPreference extends DataClass implements Insertable<AppPreference> {
  final String key;
  final String value;
  const AppPreference({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  AppPreferencesCompanion toCompanion(bool nullToAbsent) {
    return AppPreferencesCompanion(key: Value(key), value: Value(value));
  }

  factory AppPreference.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AppPreference(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
    };
  }

  AppPreference copyWith({String? key, String? value}) =>
      AppPreference(key: key ?? this.key, value: value ?? this.value);
  AppPreference copyWithCompanion(AppPreferencesCompanion data) {
    return AppPreference(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AppPreference(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AppPreference &&
          other.key == this.key &&
          other.value == this.value);
}

class AppPreferencesCompanion extends UpdateCompanion<AppPreference> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const AppPreferencesCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AppPreferencesCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<AppPreference> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AppPreferencesCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return AppPreferencesCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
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
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AppPreferencesCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalDailySchedulesTable extends LocalDailySchedules
    with TableInfo<$LocalDailySchedulesTable, LocalDailySchedule> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalDailySchedulesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _scheduleNumMeta = const VerificationMeta(
    'scheduleNum',
  );
  @override
  late final GeneratedColumn<int> scheduleNum = GeneratedColumn<int>(
    'schedule_num',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateKeyMeta = const VerificationMeta(
    'dateKey',
  );
  @override
  late final GeneratedColumn<String> dateKey = GeneratedColumn<String>(
    'date_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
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
    scheduleNum,
    title,
    dateKey,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_daily_schedules';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalDailySchedule> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('schedule_num')) {
      context.handle(
        _scheduleNumMeta,
        scheduleNum.isAcceptableOrUnknown(
          data['schedule_num']!,
          _scheduleNumMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_scheduleNumMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('date_key')) {
      context.handle(
        _dateKeyMeta,
        dateKey.isAcceptableOrUnknown(data['date_key']!, _dateKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_dateKeyMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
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
  LocalDailySchedule map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalDailySchedule(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      scheduleNum: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}schedule_num'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      dateKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}date_key'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $LocalDailySchedulesTable createAlias(String alias) {
    return $LocalDailySchedulesTable(attachedDatabase, alias);
  }
}

class LocalDailySchedule extends DataClass
    implements Insertable<LocalDailySchedule> {
  final String id;
  final int scheduleNum;
  final String title;
  final String dateKey;
  final DateTime createdAt;
  final DateTime updatedAt;
  const LocalDailySchedule({
    required this.id,
    required this.scheduleNum,
    required this.title,
    required this.dateKey,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['schedule_num'] = Variable<int>(scheduleNum);
    map['title'] = Variable<String>(title);
    map['date_key'] = Variable<String>(dateKey);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  LocalDailySchedulesCompanion toCompanion(bool nullToAbsent) {
    return LocalDailySchedulesCompanion(
      id: Value(id),
      scheduleNum: Value(scheduleNum),
      title: Value(title),
      dateKey: Value(dateKey),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory LocalDailySchedule.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalDailySchedule(
      id: serializer.fromJson<String>(json['id']),
      scheduleNum: serializer.fromJson<int>(json['scheduleNum']),
      title: serializer.fromJson<String>(json['title']),
      dateKey: serializer.fromJson<String>(json['dateKey']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'scheduleNum': serializer.toJson<int>(scheduleNum),
      'title': serializer.toJson<String>(title),
      'dateKey': serializer.toJson<String>(dateKey),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  LocalDailySchedule copyWith({
    String? id,
    int? scheduleNum,
    String? title,
    String? dateKey,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => LocalDailySchedule(
    id: id ?? this.id,
    scheduleNum: scheduleNum ?? this.scheduleNum,
    title: title ?? this.title,
    dateKey: dateKey ?? this.dateKey,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  LocalDailySchedule copyWithCompanion(LocalDailySchedulesCompanion data) {
    return LocalDailySchedule(
      id: data.id.present ? data.id.value : this.id,
      scheduleNum: data.scheduleNum.present
          ? data.scheduleNum.value
          : this.scheduleNum,
      title: data.title.present ? data.title.value : this.title,
      dateKey: data.dateKey.present ? data.dateKey.value : this.dateKey,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalDailySchedule(')
          ..write('id: $id, ')
          ..write('scheduleNum: $scheduleNum, ')
          ..write('title: $title, ')
          ..write('dateKey: $dateKey, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, scheduleNum, title, dateKey, createdAt, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalDailySchedule &&
          other.id == this.id &&
          other.scheduleNum == this.scheduleNum &&
          other.title == this.title &&
          other.dateKey == this.dateKey &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class LocalDailySchedulesCompanion extends UpdateCompanion<LocalDailySchedule> {
  final Value<String> id;
  final Value<int> scheduleNum;
  final Value<String> title;
  final Value<String> dateKey;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const LocalDailySchedulesCompanion({
    this.id = const Value.absent(),
    this.scheduleNum = const Value.absent(),
    this.title = const Value.absent(),
    this.dateKey = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalDailySchedulesCompanion.insert({
    required String id,
    required int scheduleNum,
    required String title,
    required String dateKey,
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       scheduleNum = Value(scheduleNum),
       title = Value(title),
       dateKey = Value(dateKey),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<LocalDailySchedule> custom({
    Expression<String>? id,
    Expression<int>? scheduleNum,
    Expression<String>? title,
    Expression<String>? dateKey,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (scheduleNum != null) 'schedule_num': scheduleNum,
      if (title != null) 'title': title,
      if (dateKey != null) 'date_key': dateKey,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalDailySchedulesCompanion copyWith({
    Value<String>? id,
    Value<int>? scheduleNum,
    Value<String>? title,
    Value<String>? dateKey,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return LocalDailySchedulesCompanion(
      id: id ?? this.id,
      scheduleNum: scheduleNum ?? this.scheduleNum,
      title: title ?? this.title,
      dateKey: dateKey ?? this.dateKey,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (scheduleNum.present) {
      map['schedule_num'] = Variable<int>(scheduleNum.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (dateKey.present) {
      map['date_key'] = Variable<String>(dateKey.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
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
    return (StringBuffer('LocalDailySchedulesCompanion(')
          ..write('id: $id, ')
          ..write('scheduleNum: $scheduleNum, ')
          ..write('title: $title, ')
          ..write('dateKey: $dateKey, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalScheduleTemplatesTable extends LocalScheduleTemplates
    with TableInfo<$LocalScheduleTemplatesTable, LocalScheduleTemplate> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalScheduleTemplatesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _dateKeyMeta = const VerificationMeta(
    'dateKey',
  );
  @override
  late final GeneratedColumn<String> dateKey = GeneratedColumn<String>(
    'date_key',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _taskIdMeta = const VerificationMeta('taskId');
  @override
  late final GeneratedColumn<String> taskId = GeneratedColumn<String>(
    'task_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _startTimeMeta = const VerificationMeta(
    'startTime',
  );
  @override
  late final GeneratedColumn<String> startTime = GeneratedColumn<String>(
    'start_time',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endTimeMeta = const VerificationMeta(
    'endTime',
  );
  @override
  late final GeneratedColumn<String> endTime = GeneratedColumn<String>(
    'end_time',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _recurrenceRulesMeta = const VerificationMeta(
    'recurrenceRules',
  );
  @override
  late final GeneratedColumn<String> recurrenceRules = GeneratedColumn<String>(
    'recurrence_rules',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _timezonePolicyMeta = const VerificationMeta(
    'timezonePolicy',
  );
  @override
  late final GeneratedColumn<String> timezonePolicy = GeneratedColumn<String>(
    'timezone_policy',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    dateKey,
    taskId,
    startTime,
    endTime,
    recurrenceRules,
    timezonePolicy,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_schedule_templates';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalScheduleTemplate> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    }
    if (data.containsKey('date_key')) {
      context.handle(
        _dateKeyMeta,
        dateKey.isAcceptableOrUnknown(data['date_key']!, _dateKeyMeta),
      );
    }
    if (data.containsKey('task_id')) {
      context.handle(
        _taskIdMeta,
        taskId.isAcceptableOrUnknown(data['task_id']!, _taskIdMeta),
      );
    }
    if (data.containsKey('start_time')) {
      context.handle(
        _startTimeMeta,
        startTime.isAcceptableOrUnknown(data['start_time']!, _startTimeMeta),
      );
    } else if (isInserting) {
      context.missing(_startTimeMeta);
    }
    if (data.containsKey('end_time')) {
      context.handle(
        _endTimeMeta,
        endTime.isAcceptableOrUnknown(data['end_time']!, _endTimeMeta),
      );
    } else if (isInserting) {
      context.missing(_endTimeMeta);
    }
    if (data.containsKey('recurrence_rules')) {
      context.handle(
        _recurrenceRulesMeta,
        recurrenceRules.isAcceptableOrUnknown(
          data['recurrence_rules']!,
          _recurrenceRulesMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_recurrenceRulesMeta);
    }
    if (data.containsKey('timezone_policy')) {
      context.handle(
        _timezonePolicyMeta,
        timezonePolicy.isAcceptableOrUnknown(
          data['timezone_policy']!,
          _timezonePolicyMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_timezonePolicyMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocalScheduleTemplate map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalScheduleTemplate(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      dateKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}date_key'],
      ),
      taskId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}task_id'],
      ),
      startTime: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}start_time'],
      )!,
      endTime: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}end_time'],
      )!,
      recurrenceRules: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}recurrence_rules'],
      )!,
      timezonePolicy: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}timezone_policy'],
      )!,
    );
  }

  @override
  $LocalScheduleTemplatesTable createAlias(String alias) {
    return $LocalScheduleTemplatesTable(attachedDatabase, alias);
  }
}

class LocalScheduleTemplate extends DataClass
    implements Insertable<LocalScheduleTemplate> {
  final String id;
  final String name;
  final String? dateKey;
  final String? taskId;
  final String startTime;
  final String endTime;
  final String recurrenceRules;
  final String timezonePolicy;
  const LocalScheduleTemplate({
    required this.id,
    required this.name,
    this.dateKey,
    this.taskId,
    required this.startTime,
    required this.endTime,
    required this.recurrenceRules,
    required this.timezonePolicy,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || dateKey != null) {
      map['date_key'] = Variable<String>(dateKey);
    }
    if (!nullToAbsent || taskId != null) {
      map['task_id'] = Variable<String>(taskId);
    }
    map['start_time'] = Variable<String>(startTime);
    map['end_time'] = Variable<String>(endTime);
    map['recurrence_rules'] = Variable<String>(recurrenceRules);
    map['timezone_policy'] = Variable<String>(timezonePolicy);
    return map;
  }

  LocalScheduleTemplatesCompanion toCompanion(bool nullToAbsent) {
    return LocalScheduleTemplatesCompanion(
      id: Value(id),
      name: Value(name),
      dateKey: dateKey == null && nullToAbsent
          ? const Value.absent()
          : Value(dateKey),
      taskId: taskId == null && nullToAbsent
          ? const Value.absent()
          : Value(taskId),
      startTime: Value(startTime),
      endTime: Value(endTime),
      recurrenceRules: Value(recurrenceRules),
      timezonePolicy: Value(timezonePolicy),
    );
  }

  factory LocalScheduleTemplate.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalScheduleTemplate(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      dateKey: serializer.fromJson<String?>(json['dateKey']),
      taskId: serializer.fromJson<String?>(json['taskId']),
      startTime: serializer.fromJson<String>(json['startTime']),
      endTime: serializer.fromJson<String>(json['endTime']),
      recurrenceRules: serializer.fromJson<String>(json['recurrenceRules']),
      timezonePolicy: serializer.fromJson<String>(json['timezonePolicy']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'dateKey': serializer.toJson<String?>(dateKey),
      'taskId': serializer.toJson<String?>(taskId),
      'startTime': serializer.toJson<String>(startTime),
      'endTime': serializer.toJson<String>(endTime),
      'recurrenceRules': serializer.toJson<String>(recurrenceRules),
      'timezonePolicy': serializer.toJson<String>(timezonePolicy),
    };
  }

  LocalScheduleTemplate copyWith({
    String? id,
    String? name,
    Value<String?> dateKey = const Value.absent(),
    Value<String?> taskId = const Value.absent(),
    String? startTime,
    String? endTime,
    String? recurrenceRules,
    String? timezonePolicy,
  }) => LocalScheduleTemplate(
    id: id ?? this.id,
    name: name ?? this.name,
    dateKey: dateKey.present ? dateKey.value : this.dateKey,
    taskId: taskId.present ? taskId.value : this.taskId,
    startTime: startTime ?? this.startTime,
    endTime: endTime ?? this.endTime,
    recurrenceRules: recurrenceRules ?? this.recurrenceRules,
    timezonePolicy: timezonePolicy ?? this.timezonePolicy,
  );
  LocalScheduleTemplate copyWithCompanion(
    LocalScheduleTemplatesCompanion data,
  ) {
    return LocalScheduleTemplate(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      dateKey: data.dateKey.present ? data.dateKey.value : this.dateKey,
      taskId: data.taskId.present ? data.taskId.value : this.taskId,
      startTime: data.startTime.present ? data.startTime.value : this.startTime,
      endTime: data.endTime.present ? data.endTime.value : this.endTime,
      recurrenceRules: data.recurrenceRules.present
          ? data.recurrenceRules.value
          : this.recurrenceRules,
      timezonePolicy: data.timezonePolicy.present
          ? data.timezonePolicy.value
          : this.timezonePolicy,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalScheduleTemplate(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('dateKey: $dateKey, ')
          ..write('taskId: $taskId, ')
          ..write('startTime: $startTime, ')
          ..write('endTime: $endTime, ')
          ..write('recurrenceRules: $recurrenceRules, ')
          ..write('timezonePolicy: $timezonePolicy')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    dateKey,
    taskId,
    startTime,
    endTime,
    recurrenceRules,
    timezonePolicy,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalScheduleTemplate &&
          other.id == this.id &&
          other.name == this.name &&
          other.dateKey == this.dateKey &&
          other.taskId == this.taskId &&
          other.startTime == this.startTime &&
          other.endTime == this.endTime &&
          other.recurrenceRules == this.recurrenceRules &&
          other.timezonePolicy == this.timezonePolicy);
}

class LocalScheduleTemplatesCompanion
    extends UpdateCompanion<LocalScheduleTemplate> {
  final Value<String> id;
  final Value<String> name;
  final Value<String?> dateKey;
  final Value<String?> taskId;
  final Value<String> startTime;
  final Value<String> endTime;
  final Value<String> recurrenceRules;
  final Value<String> timezonePolicy;
  final Value<int> rowid;
  const LocalScheduleTemplatesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.dateKey = const Value.absent(),
    this.taskId = const Value.absent(),
    this.startTime = const Value.absent(),
    this.endTime = const Value.absent(),
    this.recurrenceRules = const Value.absent(),
    this.timezonePolicy = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalScheduleTemplatesCompanion.insert({
    required String id,
    this.name = const Value.absent(),
    this.dateKey = const Value.absent(),
    this.taskId = const Value.absent(),
    required String startTime,
    required String endTime,
    required String recurrenceRules,
    required String timezonePolicy,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       startTime = Value(startTime),
       endTime = Value(endTime),
       recurrenceRules = Value(recurrenceRules),
       timezonePolicy = Value(timezonePolicy);
  static Insertable<LocalScheduleTemplate> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? dateKey,
    Expression<String>? taskId,
    Expression<String>? startTime,
    Expression<String>? endTime,
    Expression<String>? recurrenceRules,
    Expression<String>? timezonePolicy,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (dateKey != null) 'date_key': dateKey,
      if (taskId != null) 'task_id': taskId,
      if (startTime != null) 'start_time': startTime,
      if (endTime != null) 'end_time': endTime,
      if (recurrenceRules != null) 'recurrence_rules': recurrenceRules,
      if (timezonePolicy != null) 'timezone_policy': timezonePolicy,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalScheduleTemplatesCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String?>? dateKey,
    Value<String?>? taskId,
    Value<String>? startTime,
    Value<String>? endTime,
    Value<String>? recurrenceRules,
    Value<String>? timezonePolicy,
    Value<int>? rowid,
  }) {
    return LocalScheduleTemplatesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      dateKey: dateKey ?? this.dateKey,
      taskId: taskId ?? this.taskId,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      recurrenceRules: recurrenceRules ?? this.recurrenceRules,
      timezonePolicy: timezonePolicy ?? this.timezonePolicy,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (dateKey.present) {
      map['date_key'] = Variable<String>(dateKey.value);
    }
    if (taskId.present) {
      map['task_id'] = Variable<String>(taskId.value);
    }
    if (startTime.present) {
      map['start_time'] = Variable<String>(startTime.value);
    }
    if (endTime.present) {
      map['end_time'] = Variable<String>(endTime.value);
    }
    if (recurrenceRules.present) {
      map['recurrence_rules'] = Variable<String>(recurrenceRules.value);
    }
    if (timezonePolicy.present) {
      map['timezone_policy'] = Variable<String>(timezonePolicy.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalScheduleTemplatesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('dateKey: $dateKey, ')
          ..write('taskId: $taskId, ')
          ..write('startTime: $startTime, ')
          ..write('endTime: $endTime, ')
          ..write('recurrenceRules: $recurrenceRules, ')
          ..write('timezonePolicy: $timezonePolicy, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalTasksTable extends LocalTasks
    with TableInfo<$LocalTasksTable, LocalTask> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalTasksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _templateIdMeta = const VerificationMeta(
    'templateId',
  );
  @override
  late final GeneratedColumn<String> templateId = GeneratedColumn<String>(
    'template_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES local_schedule_templates (id)',
    ),
  );
  static const VerificationMeta _dailyScheduleIdMeta = const VerificationMeta(
    'dailyScheduleId',
  );
  @override
  late final GeneratedColumn<String> dailyScheduleId = GeneratedColumn<String>(
    'daily_schedule_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES local_daily_schedules (id)',
    ),
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 1,
      maxTextLength: 255,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _descriptionMeta = const VerificationMeta(
    'description',
  );
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _taskTypeMeta = const VerificationMeta(
    'taskType',
  );
  @override
  late final GeneratedColumn<String> taskType = GeneratedColumn<String>(
    'task_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('time'),
  );
  static const VerificationMeta _restrictedAppsMeta = const VerificationMeta(
    'restrictedApps',
  );
  @override
  late final GeneratedColumn<String> restrictedApps = GeneratedColumn<String>(
    'restricted_apps',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _permittedAppsMeta = const VerificationMeta(
    'permittedApps',
  );
  @override
  late final GeneratedColumn<String> permittedApps = GeneratedColumn<String>(
    'permitted_apps',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _movementConfigMeta = const VerificationMeta(
    'movementConfig',
  );
  @override
  late final GeneratedColumn<String> movementConfig = GeneratedColumn<String>(
    'movement_config',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _startTimeMeta = const VerificationMeta(
    'startTime',
  );
  @override
  late final GeneratedColumn<String> startTime = GeneratedColumn<String>(
    'start_time',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _durationMinutesMeta = const VerificationMeta(
    'durationMinutes',
  );
  @override
  late final GeneratedColumn<int> durationMinutes = GeneratedColumn<int>(
    'duration_minutes',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _targetStepsMeta = const VerificationMeta(
    'targetSteps',
  );
  @override
  late final GeneratedColumn<int> targetSteps = GeneratedColumn<int>(
    'target_steps',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _enforceWithTimeMeta = const VerificationMeta(
    'enforceWithTime',
  );
  @override
  late final GeneratedColumn<bool> enforceWithTime = GeneratedColumn<bool>(
    'enforce_with_time',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("enforce_with_time" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _isArchivedMeta = const VerificationMeta(
    'isArchived',
  );
  @override
  late final GeneratedColumn<bool> isArchived = GeneratedColumn<bool>(
    'is_archived',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_archived" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _syncedMeta = const VerificationMeta('synced');
  @override
  late final GeneratedColumn<bool> synced = GeneratedColumn<bool>(
    'synced',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("synced" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _overrideCountMeta = const VerificationMeta(
    'overrideCount',
  );
  @override
  late final GeneratedColumn<int> overrideCount = GeneratedColumn<int>(
    'override_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('PENDING'),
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
    templateId,
    dailyScheduleId,
    title,
    description,
    taskType,
    restrictedApps,
    permittedApps,
    movementConfig,
    startTime,
    durationMinutes,
    targetSteps,
    enforceWithTime,
    isArchived,
    synced,
    overrideCount,
    status,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_tasks';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalTask> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('template_id')) {
      context.handle(
        _templateIdMeta,
        templateId.isAcceptableOrUnknown(data['template_id']!, _templateIdMeta),
      );
    }
    if (data.containsKey('daily_schedule_id')) {
      context.handle(
        _dailyScheduleIdMeta,
        dailyScheduleId.isAcceptableOrUnknown(
          data['daily_schedule_id']!,
          _dailyScheduleIdMeta,
        ),
      );
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('description')) {
      context.handle(
        _descriptionMeta,
        description.isAcceptableOrUnknown(
          data['description']!,
          _descriptionMeta,
        ),
      );
    }
    if (data.containsKey('task_type')) {
      context.handle(
        _taskTypeMeta,
        taskType.isAcceptableOrUnknown(data['task_type']!, _taskTypeMeta),
      );
    }
    if (data.containsKey('restricted_apps')) {
      context.handle(
        _restrictedAppsMeta,
        restrictedApps.isAcceptableOrUnknown(
          data['restricted_apps']!,
          _restrictedAppsMeta,
        ),
      );
    }
    if (data.containsKey('permitted_apps')) {
      context.handle(
        _permittedAppsMeta,
        permittedApps.isAcceptableOrUnknown(
          data['permitted_apps']!,
          _permittedAppsMeta,
        ),
      );
    }
    if (data.containsKey('movement_config')) {
      context.handle(
        _movementConfigMeta,
        movementConfig.isAcceptableOrUnknown(
          data['movement_config']!,
          _movementConfigMeta,
        ),
      );
    }
    if (data.containsKey('start_time')) {
      context.handle(
        _startTimeMeta,
        startTime.isAcceptableOrUnknown(data['start_time']!, _startTimeMeta),
      );
    }
    if (data.containsKey('duration_minutes')) {
      context.handle(
        _durationMinutesMeta,
        durationMinutes.isAcceptableOrUnknown(
          data['duration_minutes']!,
          _durationMinutesMeta,
        ),
      );
    }
    if (data.containsKey('target_steps')) {
      context.handle(
        _targetStepsMeta,
        targetSteps.isAcceptableOrUnknown(
          data['target_steps']!,
          _targetStepsMeta,
        ),
      );
    }
    if (data.containsKey('enforce_with_time')) {
      context.handle(
        _enforceWithTimeMeta,
        enforceWithTime.isAcceptableOrUnknown(
          data['enforce_with_time']!,
          _enforceWithTimeMeta,
        ),
      );
    }
    if (data.containsKey('is_archived')) {
      context.handle(
        _isArchivedMeta,
        isArchived.isAcceptableOrUnknown(data['is_archived']!, _isArchivedMeta),
      );
    }
    if (data.containsKey('synced')) {
      context.handle(
        _syncedMeta,
        synced.isAcceptableOrUnknown(data['synced']!, _syncedMeta),
      );
    }
    if (data.containsKey('override_count')) {
      context.handle(
        _overrideCountMeta,
        overrideCount.isAcceptableOrUnknown(
          data['override_count']!,
          _overrideCountMeta,
        ),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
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
  LocalTask map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalTask(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      templateId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}template_id'],
      ),
      dailyScheduleId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}daily_schedule_id'],
      ),
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      description: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description'],
      )!,
      taskType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}task_type'],
      )!,
      restrictedApps: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}restricted_apps'],
      )!,
      permittedApps: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}permitted_apps'],
      )!,
      movementConfig: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}movement_config'],
      ),
      startTime: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}start_time'],
      ),
      durationMinutes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_minutes'],
      ),
      targetSteps: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}target_steps'],
      ),
      enforceWithTime: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}enforce_with_time'],
      )!,
      isArchived: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_archived'],
      )!,
      synced: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}synced'],
      )!,
      overrideCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}override_count'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $LocalTasksTable createAlias(String alias) {
    return $LocalTasksTable(attachedDatabase, alias);
  }
}

class LocalTask extends DataClass implements Insertable<LocalTask> {
  final String id;
  final String? templateId;
  final String? dailyScheduleId;
  final String title;
  final String description;
  final String taskType;
  final String restrictedApps;
  final String permittedApps;
  final String? movementConfig;
  final String? startTime;
  final int? durationMinutes;
  final int? targetSteps;
  final bool enforceWithTime;
  final bool isArchived;
  final bool synced;
  final int overrideCount;
  final String status;
  final DateTime createdAt;
  final DateTime updatedAt;
  const LocalTask({
    required this.id,
    this.templateId,
    this.dailyScheduleId,
    required this.title,
    required this.description,
    required this.taskType,
    required this.restrictedApps,
    required this.permittedApps,
    this.movementConfig,
    this.startTime,
    this.durationMinutes,
    this.targetSteps,
    required this.enforceWithTime,
    required this.isArchived,
    required this.synced,
    required this.overrideCount,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || templateId != null) {
      map['template_id'] = Variable<String>(templateId);
    }
    if (!nullToAbsent || dailyScheduleId != null) {
      map['daily_schedule_id'] = Variable<String>(dailyScheduleId);
    }
    map['title'] = Variable<String>(title);
    map['description'] = Variable<String>(description);
    map['task_type'] = Variable<String>(taskType);
    map['restricted_apps'] = Variable<String>(restrictedApps);
    map['permitted_apps'] = Variable<String>(permittedApps);
    if (!nullToAbsent || movementConfig != null) {
      map['movement_config'] = Variable<String>(movementConfig);
    }
    if (!nullToAbsent || startTime != null) {
      map['start_time'] = Variable<String>(startTime);
    }
    if (!nullToAbsent || durationMinutes != null) {
      map['duration_minutes'] = Variable<int>(durationMinutes);
    }
    if (!nullToAbsent || targetSteps != null) {
      map['target_steps'] = Variable<int>(targetSteps);
    }
    map['enforce_with_time'] = Variable<bool>(enforceWithTime);
    map['is_archived'] = Variable<bool>(isArchived);
    map['synced'] = Variable<bool>(synced);
    map['override_count'] = Variable<int>(overrideCount);
    map['status'] = Variable<String>(status);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  LocalTasksCompanion toCompanion(bool nullToAbsent) {
    return LocalTasksCompanion(
      id: Value(id),
      templateId: templateId == null && nullToAbsent
          ? const Value.absent()
          : Value(templateId),
      dailyScheduleId: dailyScheduleId == null && nullToAbsent
          ? const Value.absent()
          : Value(dailyScheduleId),
      title: Value(title),
      description: Value(description),
      taskType: Value(taskType),
      restrictedApps: Value(restrictedApps),
      permittedApps: Value(permittedApps),
      movementConfig: movementConfig == null && nullToAbsent
          ? const Value.absent()
          : Value(movementConfig),
      startTime: startTime == null && nullToAbsent
          ? const Value.absent()
          : Value(startTime),
      durationMinutes: durationMinutes == null && nullToAbsent
          ? const Value.absent()
          : Value(durationMinutes),
      targetSteps: targetSteps == null && nullToAbsent
          ? const Value.absent()
          : Value(targetSteps),
      enforceWithTime: Value(enforceWithTime),
      isArchived: Value(isArchived),
      synced: Value(synced),
      overrideCount: Value(overrideCount),
      status: Value(status),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory LocalTask.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalTask(
      id: serializer.fromJson<String>(json['id']),
      templateId: serializer.fromJson<String?>(json['templateId']),
      dailyScheduleId: serializer.fromJson<String?>(json['dailyScheduleId']),
      title: serializer.fromJson<String>(json['title']),
      description: serializer.fromJson<String>(json['description']),
      taskType: serializer.fromJson<String>(json['taskType']),
      restrictedApps: serializer.fromJson<String>(json['restrictedApps']),
      permittedApps: serializer.fromJson<String>(json['permittedApps']),
      movementConfig: serializer.fromJson<String?>(json['movementConfig']),
      startTime: serializer.fromJson<String?>(json['startTime']),
      durationMinutes: serializer.fromJson<int?>(json['durationMinutes']),
      targetSteps: serializer.fromJson<int?>(json['targetSteps']),
      enforceWithTime: serializer.fromJson<bool>(json['enforceWithTime']),
      isArchived: serializer.fromJson<bool>(json['isArchived']),
      synced: serializer.fromJson<bool>(json['synced']),
      overrideCount: serializer.fromJson<int>(json['overrideCount']),
      status: serializer.fromJson<String>(json['status']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'templateId': serializer.toJson<String?>(templateId),
      'dailyScheduleId': serializer.toJson<String?>(dailyScheduleId),
      'title': serializer.toJson<String>(title),
      'description': serializer.toJson<String>(description),
      'taskType': serializer.toJson<String>(taskType),
      'restrictedApps': serializer.toJson<String>(restrictedApps),
      'permittedApps': serializer.toJson<String>(permittedApps),
      'movementConfig': serializer.toJson<String?>(movementConfig),
      'startTime': serializer.toJson<String?>(startTime),
      'durationMinutes': serializer.toJson<int?>(durationMinutes),
      'targetSteps': serializer.toJson<int?>(targetSteps),
      'enforceWithTime': serializer.toJson<bool>(enforceWithTime),
      'isArchived': serializer.toJson<bool>(isArchived),
      'synced': serializer.toJson<bool>(synced),
      'overrideCount': serializer.toJson<int>(overrideCount),
      'status': serializer.toJson<String>(status),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  LocalTask copyWith({
    String? id,
    Value<String?> templateId = const Value.absent(),
    Value<String?> dailyScheduleId = const Value.absent(),
    String? title,
    String? description,
    String? taskType,
    String? restrictedApps,
    String? permittedApps,
    Value<String?> movementConfig = const Value.absent(),
    Value<String?> startTime = const Value.absent(),
    Value<int?> durationMinutes = const Value.absent(),
    Value<int?> targetSteps = const Value.absent(),
    bool? enforceWithTime,
    bool? isArchived,
    bool? synced,
    int? overrideCount,
    String? status,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => LocalTask(
    id: id ?? this.id,
    templateId: templateId.present ? templateId.value : this.templateId,
    dailyScheduleId: dailyScheduleId.present
        ? dailyScheduleId.value
        : this.dailyScheduleId,
    title: title ?? this.title,
    description: description ?? this.description,
    taskType: taskType ?? this.taskType,
    restrictedApps: restrictedApps ?? this.restrictedApps,
    permittedApps: permittedApps ?? this.permittedApps,
    movementConfig: movementConfig.present
        ? movementConfig.value
        : this.movementConfig,
    startTime: startTime.present ? startTime.value : this.startTime,
    durationMinutes: durationMinutes.present
        ? durationMinutes.value
        : this.durationMinutes,
    targetSteps: targetSteps.present ? targetSteps.value : this.targetSteps,
    enforceWithTime: enforceWithTime ?? this.enforceWithTime,
    isArchived: isArchived ?? this.isArchived,
    synced: synced ?? this.synced,
    overrideCount: overrideCount ?? this.overrideCount,
    status: status ?? this.status,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  LocalTask copyWithCompanion(LocalTasksCompanion data) {
    return LocalTask(
      id: data.id.present ? data.id.value : this.id,
      templateId: data.templateId.present
          ? data.templateId.value
          : this.templateId,
      dailyScheduleId: data.dailyScheduleId.present
          ? data.dailyScheduleId.value
          : this.dailyScheduleId,
      title: data.title.present ? data.title.value : this.title,
      description: data.description.present
          ? data.description.value
          : this.description,
      taskType: data.taskType.present ? data.taskType.value : this.taskType,
      restrictedApps: data.restrictedApps.present
          ? data.restrictedApps.value
          : this.restrictedApps,
      permittedApps: data.permittedApps.present
          ? data.permittedApps.value
          : this.permittedApps,
      movementConfig: data.movementConfig.present
          ? data.movementConfig.value
          : this.movementConfig,
      startTime: data.startTime.present ? data.startTime.value : this.startTime,
      durationMinutes: data.durationMinutes.present
          ? data.durationMinutes.value
          : this.durationMinutes,
      targetSteps: data.targetSteps.present
          ? data.targetSteps.value
          : this.targetSteps,
      enforceWithTime: data.enforceWithTime.present
          ? data.enforceWithTime.value
          : this.enforceWithTime,
      isArchived: data.isArchived.present
          ? data.isArchived.value
          : this.isArchived,
      synced: data.synced.present ? data.synced.value : this.synced,
      overrideCount: data.overrideCount.present
          ? data.overrideCount.value
          : this.overrideCount,
      status: data.status.present ? data.status.value : this.status,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalTask(')
          ..write('id: $id, ')
          ..write('templateId: $templateId, ')
          ..write('dailyScheduleId: $dailyScheduleId, ')
          ..write('title: $title, ')
          ..write('description: $description, ')
          ..write('taskType: $taskType, ')
          ..write('restrictedApps: $restrictedApps, ')
          ..write('permittedApps: $permittedApps, ')
          ..write('movementConfig: $movementConfig, ')
          ..write('startTime: $startTime, ')
          ..write('durationMinutes: $durationMinutes, ')
          ..write('targetSteps: $targetSteps, ')
          ..write('enforceWithTime: $enforceWithTime, ')
          ..write('isArchived: $isArchived, ')
          ..write('synced: $synced, ')
          ..write('overrideCount: $overrideCount, ')
          ..write('status: $status, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    templateId,
    dailyScheduleId,
    title,
    description,
    taskType,
    restrictedApps,
    permittedApps,
    movementConfig,
    startTime,
    durationMinutes,
    targetSteps,
    enforceWithTime,
    isArchived,
    synced,
    overrideCount,
    status,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalTask &&
          other.id == this.id &&
          other.templateId == this.templateId &&
          other.dailyScheduleId == this.dailyScheduleId &&
          other.title == this.title &&
          other.description == this.description &&
          other.taskType == this.taskType &&
          other.restrictedApps == this.restrictedApps &&
          other.permittedApps == this.permittedApps &&
          other.movementConfig == this.movementConfig &&
          other.startTime == this.startTime &&
          other.durationMinutes == this.durationMinutes &&
          other.targetSteps == this.targetSteps &&
          other.enforceWithTime == this.enforceWithTime &&
          other.isArchived == this.isArchived &&
          other.synced == this.synced &&
          other.overrideCount == this.overrideCount &&
          other.status == this.status &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class LocalTasksCompanion extends UpdateCompanion<LocalTask> {
  final Value<String> id;
  final Value<String?> templateId;
  final Value<String?> dailyScheduleId;
  final Value<String> title;
  final Value<String> description;
  final Value<String> taskType;
  final Value<String> restrictedApps;
  final Value<String> permittedApps;
  final Value<String?> movementConfig;
  final Value<String?> startTime;
  final Value<int?> durationMinutes;
  final Value<int?> targetSteps;
  final Value<bool> enforceWithTime;
  final Value<bool> isArchived;
  final Value<bool> synced;
  final Value<int> overrideCount;
  final Value<String> status;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const LocalTasksCompanion({
    this.id = const Value.absent(),
    this.templateId = const Value.absent(),
    this.dailyScheduleId = const Value.absent(),
    this.title = const Value.absent(),
    this.description = const Value.absent(),
    this.taskType = const Value.absent(),
    this.restrictedApps = const Value.absent(),
    this.permittedApps = const Value.absent(),
    this.movementConfig = const Value.absent(),
    this.startTime = const Value.absent(),
    this.durationMinutes = const Value.absent(),
    this.targetSteps = const Value.absent(),
    this.enforceWithTime = const Value.absent(),
    this.isArchived = const Value.absent(),
    this.synced = const Value.absent(),
    this.overrideCount = const Value.absent(),
    this.status = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalTasksCompanion.insert({
    required String id,
    this.templateId = const Value.absent(),
    this.dailyScheduleId = const Value.absent(),
    required String title,
    this.description = const Value.absent(),
    this.taskType = const Value.absent(),
    this.restrictedApps = const Value.absent(),
    this.permittedApps = const Value.absent(),
    this.movementConfig = const Value.absent(),
    this.startTime = const Value.absent(),
    this.durationMinutes = const Value.absent(),
    this.targetSteps = const Value.absent(),
    this.enforceWithTime = const Value.absent(),
    this.isArchived = const Value.absent(),
    this.synced = const Value.absent(),
    this.overrideCount = const Value.absent(),
    this.status = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       title = Value(title),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<LocalTask> custom({
    Expression<String>? id,
    Expression<String>? templateId,
    Expression<String>? dailyScheduleId,
    Expression<String>? title,
    Expression<String>? description,
    Expression<String>? taskType,
    Expression<String>? restrictedApps,
    Expression<String>? permittedApps,
    Expression<String>? movementConfig,
    Expression<String>? startTime,
    Expression<int>? durationMinutes,
    Expression<int>? targetSteps,
    Expression<bool>? enforceWithTime,
    Expression<bool>? isArchived,
    Expression<bool>? synced,
    Expression<int>? overrideCount,
    Expression<String>? status,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (templateId != null) 'template_id': templateId,
      if (dailyScheduleId != null) 'daily_schedule_id': dailyScheduleId,
      if (title != null) 'title': title,
      if (description != null) 'description': description,
      if (taskType != null) 'task_type': taskType,
      if (restrictedApps != null) 'restricted_apps': restrictedApps,
      if (permittedApps != null) 'permitted_apps': permittedApps,
      if (movementConfig != null) 'movement_config': movementConfig,
      if (startTime != null) 'start_time': startTime,
      if (durationMinutes != null) 'duration_minutes': durationMinutes,
      if (targetSteps != null) 'target_steps': targetSteps,
      if (enforceWithTime != null) 'enforce_with_time': enforceWithTime,
      if (isArchived != null) 'is_archived': isArchived,
      if (synced != null) 'synced': synced,
      if (overrideCount != null) 'override_count': overrideCount,
      if (status != null) 'status': status,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalTasksCompanion copyWith({
    Value<String>? id,
    Value<String?>? templateId,
    Value<String?>? dailyScheduleId,
    Value<String>? title,
    Value<String>? description,
    Value<String>? taskType,
    Value<String>? restrictedApps,
    Value<String>? permittedApps,
    Value<String?>? movementConfig,
    Value<String?>? startTime,
    Value<int?>? durationMinutes,
    Value<int?>? targetSteps,
    Value<bool>? enforceWithTime,
    Value<bool>? isArchived,
    Value<bool>? synced,
    Value<int>? overrideCount,
    Value<String>? status,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return LocalTasksCompanion(
      id: id ?? this.id,
      templateId: templateId ?? this.templateId,
      dailyScheduleId: dailyScheduleId ?? this.dailyScheduleId,
      title: title ?? this.title,
      description: description ?? this.description,
      taskType: taskType ?? this.taskType,
      restrictedApps: restrictedApps ?? this.restrictedApps,
      permittedApps: permittedApps ?? this.permittedApps,
      movementConfig: movementConfig ?? this.movementConfig,
      startTime: startTime ?? this.startTime,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      targetSteps: targetSteps ?? this.targetSteps,
      enforceWithTime: enforceWithTime ?? this.enforceWithTime,
      isArchived: isArchived ?? this.isArchived,
      synced: synced ?? this.synced,
      overrideCount: overrideCount ?? this.overrideCount,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (templateId.present) {
      map['template_id'] = Variable<String>(templateId.value);
    }
    if (dailyScheduleId.present) {
      map['daily_schedule_id'] = Variable<String>(dailyScheduleId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (taskType.present) {
      map['task_type'] = Variable<String>(taskType.value);
    }
    if (restrictedApps.present) {
      map['restricted_apps'] = Variable<String>(restrictedApps.value);
    }
    if (permittedApps.present) {
      map['permitted_apps'] = Variable<String>(permittedApps.value);
    }
    if (movementConfig.present) {
      map['movement_config'] = Variable<String>(movementConfig.value);
    }
    if (startTime.present) {
      map['start_time'] = Variable<String>(startTime.value);
    }
    if (durationMinutes.present) {
      map['duration_minutes'] = Variable<int>(durationMinutes.value);
    }
    if (targetSteps.present) {
      map['target_steps'] = Variable<int>(targetSteps.value);
    }
    if (enforceWithTime.present) {
      map['enforce_with_time'] = Variable<bool>(enforceWithTime.value);
    }
    if (isArchived.present) {
      map['is_archived'] = Variable<bool>(isArchived.value);
    }
    if (synced.present) {
      map['synced'] = Variable<bool>(synced.value);
    }
    if (overrideCount.present) {
      map['override_count'] = Variable<int>(overrideCount.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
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
    return (StringBuffer('LocalTasksCompanion(')
          ..write('id: $id, ')
          ..write('templateId: $templateId, ')
          ..write('dailyScheduleId: $dailyScheduleId, ')
          ..write('title: $title, ')
          ..write('description: $description, ')
          ..write('taskType: $taskType, ')
          ..write('restrictedApps: $restrictedApps, ')
          ..write('permittedApps: $permittedApps, ')
          ..write('movementConfig: $movementConfig, ')
          ..write('startTime: $startTime, ')
          ..write('durationMinutes: $durationMinutes, ')
          ..write('targetSteps: $targetSteps, ')
          ..write('enforceWithTime: $enforceWithTime, ')
          ..write('isArchived: $isArchived, ')
          ..write('synced: $synced, ')
          ..write('overrideCount: $overrideCount, ')
          ..write('status: $status, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalOverridesTable extends LocalOverrides
    with TableInfo<$LocalOverridesTable, LocalOverride> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalOverridesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _taskIdMeta = const VerificationMeta('taskId');
  @override
  late final GeneratedColumn<String> taskId = GeneratedColumn<String>(
    'task_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES local_tasks (id)',
    ),
  );
  static const VerificationMeta _reasonMeta = const VerificationMeta('reason');
  @override
  late final GeneratedColumn<String> reason = GeneratedColumn<String>(
    'reason',
    aliasedName,
    false,
    type: DriftSqlType.string,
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
  List<GeneratedColumn> get $columns => [id, taskId, reason, createdAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_overrides';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalOverride> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('task_id')) {
      context.handle(
        _taskIdMeta,
        taskId.isAcceptableOrUnknown(data['task_id']!, _taskIdMeta),
      );
    } else if (isInserting) {
      context.missing(_taskIdMeta);
    }
    if (data.containsKey('reason')) {
      context.handle(
        _reasonMeta,
        reason.isAcceptableOrUnknown(data['reason']!, _reasonMeta),
      );
    } else if (isInserting) {
      context.missing(_reasonMeta);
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
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocalOverride map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalOverride(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      taskId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}task_id'],
      )!,
      reason: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reason'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $LocalOverridesTable createAlias(String alias) {
    return $LocalOverridesTable(attachedDatabase, alias);
  }
}

class LocalOverride extends DataClass implements Insertable<LocalOverride> {
  final String id;
  final String taskId;
  final String reason;
  final DateTime createdAt;
  const LocalOverride({
    required this.id,
    required this.taskId,
    required this.reason,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['task_id'] = Variable<String>(taskId);
    map['reason'] = Variable<String>(reason);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  LocalOverridesCompanion toCompanion(bool nullToAbsent) {
    return LocalOverridesCompanion(
      id: Value(id),
      taskId: Value(taskId),
      reason: Value(reason),
      createdAt: Value(createdAt),
    );
  }

  factory LocalOverride.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalOverride(
      id: serializer.fromJson<String>(json['id']),
      taskId: serializer.fromJson<String>(json['taskId']),
      reason: serializer.fromJson<String>(json['reason']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'taskId': serializer.toJson<String>(taskId),
      'reason': serializer.toJson<String>(reason),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  LocalOverride copyWith({
    String? id,
    String? taskId,
    String? reason,
    DateTime? createdAt,
  }) => LocalOverride(
    id: id ?? this.id,
    taskId: taskId ?? this.taskId,
    reason: reason ?? this.reason,
    createdAt: createdAt ?? this.createdAt,
  );
  LocalOverride copyWithCompanion(LocalOverridesCompanion data) {
    return LocalOverride(
      id: data.id.present ? data.id.value : this.id,
      taskId: data.taskId.present ? data.taskId.value : this.taskId,
      reason: data.reason.present ? data.reason.value : this.reason,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalOverride(')
          ..write('id: $id, ')
          ..write('taskId: $taskId, ')
          ..write('reason: $reason, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, taskId, reason, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalOverride &&
          other.id == this.id &&
          other.taskId == this.taskId &&
          other.reason == this.reason &&
          other.createdAt == this.createdAt);
}

class LocalOverridesCompanion extends UpdateCompanion<LocalOverride> {
  final Value<String> id;
  final Value<String> taskId;
  final Value<String> reason;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const LocalOverridesCompanion({
    this.id = const Value.absent(),
    this.taskId = const Value.absent(),
    this.reason = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalOverridesCompanion.insert({
    required String id,
    required String taskId,
    required String reason,
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       taskId = Value(taskId),
       reason = Value(reason),
       createdAt = Value(createdAt);
  static Insertable<LocalOverride> custom({
    Expression<String>? id,
    Expression<String>? taskId,
    Expression<String>? reason,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (taskId != null) 'task_id': taskId,
      if (reason != null) 'reason': reason,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalOverridesCompanion copyWith({
    Value<String>? id,
    Value<String>? taskId,
    Value<String>? reason,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return LocalOverridesCompanion(
      id: id ?? this.id,
      taskId: taskId ?? this.taskId,
      reason: reason ?? this.reason,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (taskId.present) {
      map['task_id'] = Variable<String>(taskId.value);
    }
    if (reason.present) {
      map['reason'] = Variable<String>(reason.value);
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
    return (StringBuffer('LocalOverridesCompanion(')
          ..write('id: $id, ')
          ..write('taskId: $taskId, ')
          ..write('reason: $reason, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalScheduleOccurrencesTable extends LocalScheduleOccurrences
    with TableInfo<$LocalScheduleOccurrencesTable, LocalScheduleOccurrence> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalScheduleOccurrencesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _templateIdMeta = const VerificationMeta(
    'templateId',
  );
  @override
  late final GeneratedColumn<String> templateId = GeneratedColumn<String>(
    'template_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES local_schedule_templates (id)',
    ),
  );
  static const VerificationMeta _scheduledDateMeta = const VerificationMeta(
    'scheduledDate',
  );
  @override
  late final GeneratedColumn<DateTime> scheduledDate =
      GeneratedColumn<DateTime>(
        'scheduled_date',
        aliasedName,
        false,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _actualStartTimeMeta = const VerificationMeta(
    'actualStartTime',
  );
  @override
  late final GeneratedColumn<DateTime> actualStartTime =
      GeneratedColumn<DateTime>(
        'actual_start_time',
        aliasedName,
        true,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _actualEndTimeMeta = const VerificationMeta(
    'actualEndTime',
  );
  @override
  late final GeneratedColumn<DateTime> actualEndTime =
      GeneratedColumn<DateTime>(
        'actual_end_time',
        aliasedName,
        true,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('pending'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    templateId,
    scheduledDate,
    actualStartTime,
    actualEndTime,
    status,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_schedule_occurrences';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalScheduleOccurrence> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('template_id')) {
      context.handle(
        _templateIdMeta,
        templateId.isAcceptableOrUnknown(data['template_id']!, _templateIdMeta),
      );
    } else if (isInserting) {
      context.missing(_templateIdMeta);
    }
    if (data.containsKey('scheduled_date')) {
      context.handle(
        _scheduledDateMeta,
        scheduledDate.isAcceptableOrUnknown(
          data['scheduled_date']!,
          _scheduledDateMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_scheduledDateMeta);
    }
    if (data.containsKey('actual_start_time')) {
      context.handle(
        _actualStartTimeMeta,
        actualStartTime.isAcceptableOrUnknown(
          data['actual_start_time']!,
          _actualStartTimeMeta,
        ),
      );
    }
    if (data.containsKey('actual_end_time')) {
      context.handle(
        _actualEndTimeMeta,
        actualEndTime.isAcceptableOrUnknown(
          data['actual_end_time']!,
          _actualEndTimeMeta,
        ),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocalScheduleOccurrence map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalScheduleOccurrence(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      templateId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}template_id'],
      )!,
      scheduledDate: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}scheduled_date'],
      )!,
      actualStartTime: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}actual_start_time'],
      ),
      actualEndTime: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}actual_end_time'],
      ),
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
    );
  }

  @override
  $LocalScheduleOccurrencesTable createAlias(String alias) {
    return $LocalScheduleOccurrencesTable(attachedDatabase, alias);
  }
}

class LocalScheduleOccurrence extends DataClass
    implements Insertable<LocalScheduleOccurrence> {
  final String id;
  final String templateId;
  final DateTime scheduledDate;
  final DateTime? actualStartTime;
  final DateTime? actualEndTime;
  final String status;
  const LocalScheduleOccurrence({
    required this.id,
    required this.templateId,
    required this.scheduledDate,
    this.actualStartTime,
    this.actualEndTime,
    required this.status,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['template_id'] = Variable<String>(templateId);
    map['scheduled_date'] = Variable<DateTime>(scheduledDate);
    if (!nullToAbsent || actualStartTime != null) {
      map['actual_start_time'] = Variable<DateTime>(actualStartTime);
    }
    if (!nullToAbsent || actualEndTime != null) {
      map['actual_end_time'] = Variable<DateTime>(actualEndTime);
    }
    map['status'] = Variable<String>(status);
    return map;
  }

  LocalScheduleOccurrencesCompanion toCompanion(bool nullToAbsent) {
    return LocalScheduleOccurrencesCompanion(
      id: Value(id),
      templateId: Value(templateId),
      scheduledDate: Value(scheduledDate),
      actualStartTime: actualStartTime == null && nullToAbsent
          ? const Value.absent()
          : Value(actualStartTime),
      actualEndTime: actualEndTime == null && nullToAbsent
          ? const Value.absent()
          : Value(actualEndTime),
      status: Value(status),
    );
  }

  factory LocalScheduleOccurrence.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalScheduleOccurrence(
      id: serializer.fromJson<String>(json['id']),
      templateId: serializer.fromJson<String>(json['templateId']),
      scheduledDate: serializer.fromJson<DateTime>(json['scheduledDate']),
      actualStartTime: serializer.fromJson<DateTime?>(json['actualStartTime']),
      actualEndTime: serializer.fromJson<DateTime?>(json['actualEndTime']),
      status: serializer.fromJson<String>(json['status']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'templateId': serializer.toJson<String>(templateId),
      'scheduledDate': serializer.toJson<DateTime>(scheduledDate),
      'actualStartTime': serializer.toJson<DateTime?>(actualStartTime),
      'actualEndTime': serializer.toJson<DateTime?>(actualEndTime),
      'status': serializer.toJson<String>(status),
    };
  }

  LocalScheduleOccurrence copyWith({
    String? id,
    String? templateId,
    DateTime? scheduledDate,
    Value<DateTime?> actualStartTime = const Value.absent(),
    Value<DateTime?> actualEndTime = const Value.absent(),
    String? status,
  }) => LocalScheduleOccurrence(
    id: id ?? this.id,
    templateId: templateId ?? this.templateId,
    scheduledDate: scheduledDate ?? this.scheduledDate,
    actualStartTime: actualStartTime.present
        ? actualStartTime.value
        : this.actualStartTime,
    actualEndTime: actualEndTime.present
        ? actualEndTime.value
        : this.actualEndTime,
    status: status ?? this.status,
  );
  LocalScheduleOccurrence copyWithCompanion(
    LocalScheduleOccurrencesCompanion data,
  ) {
    return LocalScheduleOccurrence(
      id: data.id.present ? data.id.value : this.id,
      templateId: data.templateId.present
          ? data.templateId.value
          : this.templateId,
      scheduledDate: data.scheduledDate.present
          ? data.scheduledDate.value
          : this.scheduledDate,
      actualStartTime: data.actualStartTime.present
          ? data.actualStartTime.value
          : this.actualStartTime,
      actualEndTime: data.actualEndTime.present
          ? data.actualEndTime.value
          : this.actualEndTime,
      status: data.status.present ? data.status.value : this.status,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalScheduleOccurrence(')
          ..write('id: $id, ')
          ..write('templateId: $templateId, ')
          ..write('scheduledDate: $scheduledDate, ')
          ..write('actualStartTime: $actualStartTime, ')
          ..write('actualEndTime: $actualEndTime, ')
          ..write('status: $status')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    templateId,
    scheduledDate,
    actualStartTime,
    actualEndTime,
    status,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalScheduleOccurrence &&
          other.id == this.id &&
          other.templateId == this.templateId &&
          other.scheduledDate == this.scheduledDate &&
          other.actualStartTime == this.actualStartTime &&
          other.actualEndTime == this.actualEndTime &&
          other.status == this.status);
}

class LocalScheduleOccurrencesCompanion
    extends UpdateCompanion<LocalScheduleOccurrence> {
  final Value<String> id;
  final Value<String> templateId;
  final Value<DateTime> scheduledDate;
  final Value<DateTime?> actualStartTime;
  final Value<DateTime?> actualEndTime;
  final Value<String> status;
  final Value<int> rowid;
  const LocalScheduleOccurrencesCompanion({
    this.id = const Value.absent(),
    this.templateId = const Value.absent(),
    this.scheduledDate = const Value.absent(),
    this.actualStartTime = const Value.absent(),
    this.actualEndTime = const Value.absent(),
    this.status = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalScheduleOccurrencesCompanion.insert({
    required String id,
    required String templateId,
    required DateTime scheduledDate,
    this.actualStartTime = const Value.absent(),
    this.actualEndTime = const Value.absent(),
    this.status = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       templateId = Value(templateId),
       scheduledDate = Value(scheduledDate);
  static Insertable<LocalScheduleOccurrence> custom({
    Expression<String>? id,
    Expression<String>? templateId,
    Expression<DateTime>? scheduledDate,
    Expression<DateTime>? actualStartTime,
    Expression<DateTime>? actualEndTime,
    Expression<String>? status,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (templateId != null) 'template_id': templateId,
      if (scheduledDate != null) 'scheduled_date': scheduledDate,
      if (actualStartTime != null) 'actual_start_time': actualStartTime,
      if (actualEndTime != null) 'actual_end_time': actualEndTime,
      if (status != null) 'status': status,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalScheduleOccurrencesCompanion copyWith({
    Value<String>? id,
    Value<String>? templateId,
    Value<DateTime>? scheduledDate,
    Value<DateTime?>? actualStartTime,
    Value<DateTime?>? actualEndTime,
    Value<String>? status,
    Value<int>? rowid,
  }) {
    return LocalScheduleOccurrencesCompanion(
      id: id ?? this.id,
      templateId: templateId ?? this.templateId,
      scheduledDate: scheduledDate ?? this.scheduledDate,
      actualStartTime: actualStartTime ?? this.actualStartTime,
      actualEndTime: actualEndTime ?? this.actualEndTime,
      status: status ?? this.status,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (templateId.present) {
      map['template_id'] = Variable<String>(templateId.value);
    }
    if (scheduledDate.present) {
      map['scheduled_date'] = Variable<DateTime>(scheduledDate.value);
    }
    if (actualStartTime.present) {
      map['actual_start_time'] = Variable<DateTime>(actualStartTime.value);
    }
    if (actualEndTime.present) {
      map['actual_end_time'] = Variable<DateTime>(actualEndTime.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalScheduleOccurrencesCompanion(')
          ..write('id: $id, ')
          ..write('templateId: $templateId, ')
          ..write('scheduledDate: $scheduledDate, ')
          ..write('actualStartTime: $actualStartTime, ')
          ..write('actualEndTime: $actualEndTime, ')
          ..write('status: $status, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalCompletionRecordsTable extends LocalCompletionRecords
    with TableInfo<$LocalCompletionRecordsTable, LocalCompletionRecord> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalCompletionRecordsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _occurrenceIdMeta = const VerificationMeta(
    'occurrenceId',
  );
  @override
  late final GeneratedColumn<String> occurrenceId = GeneratedColumn<String>(
    'occurrence_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES local_schedule_occurrences (id)',
    ),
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
  static const VerificationMeta _isVerifiedBySystemMeta =
      const VerificationMeta('isVerifiedBySystem');
  @override
  late final GeneratedColumn<bool> isVerifiedBySystem = GeneratedColumn<bool>(
    'is_verified_by_system',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_verified_by_system" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _recordedAtMeta = const VerificationMeta(
    'recordedAt',
  );
  @override
  late final GeneratedColumn<DateTime> recordedAt = GeneratedColumn<DateTime>(
    'recorded_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    occurrenceId,
    status,
    isVerifiedBySystem,
    recordedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_completion_records';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalCompletionRecord> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('occurrence_id')) {
      context.handle(
        _occurrenceIdMeta,
        occurrenceId.isAcceptableOrUnknown(
          data['occurrence_id']!,
          _occurrenceIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_occurrenceIdMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('is_verified_by_system')) {
      context.handle(
        _isVerifiedBySystemMeta,
        isVerifiedBySystem.isAcceptableOrUnknown(
          data['is_verified_by_system']!,
          _isVerifiedBySystemMeta,
        ),
      );
    }
    if (data.containsKey('recorded_at')) {
      context.handle(
        _recordedAtMeta,
        recordedAt.isAcceptableOrUnknown(data['recorded_at']!, _recordedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_recordedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocalCompletionRecord map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalCompletionRecord(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      occurrenceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}occurrence_id'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      isVerifiedBySystem: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_verified_by_system'],
      )!,
      recordedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}recorded_at'],
      )!,
    );
  }

  @override
  $LocalCompletionRecordsTable createAlias(String alias) {
    return $LocalCompletionRecordsTable(attachedDatabase, alias);
  }
}

class LocalCompletionRecord extends DataClass
    implements Insertable<LocalCompletionRecord> {
  final String id;
  final String occurrenceId;
  final String status;
  final bool isVerifiedBySystem;
  final DateTime recordedAt;
  const LocalCompletionRecord({
    required this.id,
    required this.occurrenceId,
    required this.status,
    required this.isVerifiedBySystem,
    required this.recordedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['occurrence_id'] = Variable<String>(occurrenceId);
    map['status'] = Variable<String>(status);
    map['is_verified_by_system'] = Variable<bool>(isVerifiedBySystem);
    map['recorded_at'] = Variable<DateTime>(recordedAt);
    return map;
  }

  LocalCompletionRecordsCompanion toCompanion(bool nullToAbsent) {
    return LocalCompletionRecordsCompanion(
      id: Value(id),
      occurrenceId: Value(occurrenceId),
      status: Value(status),
      isVerifiedBySystem: Value(isVerifiedBySystem),
      recordedAt: Value(recordedAt),
    );
  }

  factory LocalCompletionRecord.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalCompletionRecord(
      id: serializer.fromJson<String>(json['id']),
      occurrenceId: serializer.fromJson<String>(json['occurrenceId']),
      status: serializer.fromJson<String>(json['status']),
      isVerifiedBySystem: serializer.fromJson<bool>(json['isVerifiedBySystem']),
      recordedAt: serializer.fromJson<DateTime>(json['recordedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'occurrenceId': serializer.toJson<String>(occurrenceId),
      'status': serializer.toJson<String>(status),
      'isVerifiedBySystem': serializer.toJson<bool>(isVerifiedBySystem),
      'recordedAt': serializer.toJson<DateTime>(recordedAt),
    };
  }

  LocalCompletionRecord copyWith({
    String? id,
    String? occurrenceId,
    String? status,
    bool? isVerifiedBySystem,
    DateTime? recordedAt,
  }) => LocalCompletionRecord(
    id: id ?? this.id,
    occurrenceId: occurrenceId ?? this.occurrenceId,
    status: status ?? this.status,
    isVerifiedBySystem: isVerifiedBySystem ?? this.isVerifiedBySystem,
    recordedAt: recordedAt ?? this.recordedAt,
  );
  LocalCompletionRecord copyWithCompanion(
    LocalCompletionRecordsCompanion data,
  ) {
    return LocalCompletionRecord(
      id: data.id.present ? data.id.value : this.id,
      occurrenceId: data.occurrenceId.present
          ? data.occurrenceId.value
          : this.occurrenceId,
      status: data.status.present ? data.status.value : this.status,
      isVerifiedBySystem: data.isVerifiedBySystem.present
          ? data.isVerifiedBySystem.value
          : this.isVerifiedBySystem,
      recordedAt: data.recordedAt.present
          ? data.recordedAt.value
          : this.recordedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalCompletionRecord(')
          ..write('id: $id, ')
          ..write('occurrenceId: $occurrenceId, ')
          ..write('status: $status, ')
          ..write('isVerifiedBySystem: $isVerifiedBySystem, ')
          ..write('recordedAt: $recordedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, occurrenceId, status, isVerifiedBySystem, recordedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalCompletionRecord &&
          other.id == this.id &&
          other.occurrenceId == this.occurrenceId &&
          other.status == this.status &&
          other.isVerifiedBySystem == this.isVerifiedBySystem &&
          other.recordedAt == this.recordedAt);
}

class LocalCompletionRecordsCompanion
    extends UpdateCompanion<LocalCompletionRecord> {
  final Value<String> id;
  final Value<String> occurrenceId;
  final Value<String> status;
  final Value<bool> isVerifiedBySystem;
  final Value<DateTime> recordedAt;
  final Value<int> rowid;
  const LocalCompletionRecordsCompanion({
    this.id = const Value.absent(),
    this.occurrenceId = const Value.absent(),
    this.status = const Value.absent(),
    this.isVerifiedBySystem = const Value.absent(),
    this.recordedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalCompletionRecordsCompanion.insert({
    required String id,
    required String occurrenceId,
    required String status,
    this.isVerifiedBySystem = const Value.absent(),
    required DateTime recordedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       occurrenceId = Value(occurrenceId),
       status = Value(status),
       recordedAt = Value(recordedAt);
  static Insertable<LocalCompletionRecord> custom({
    Expression<String>? id,
    Expression<String>? occurrenceId,
    Expression<String>? status,
    Expression<bool>? isVerifiedBySystem,
    Expression<DateTime>? recordedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (occurrenceId != null) 'occurrence_id': occurrenceId,
      if (status != null) 'status': status,
      if (isVerifiedBySystem != null)
        'is_verified_by_system': isVerifiedBySystem,
      if (recordedAt != null) 'recorded_at': recordedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalCompletionRecordsCompanion copyWith({
    Value<String>? id,
    Value<String>? occurrenceId,
    Value<String>? status,
    Value<bool>? isVerifiedBySystem,
    Value<DateTime>? recordedAt,
    Value<int>? rowid,
  }) {
    return LocalCompletionRecordsCompanion(
      id: id ?? this.id,
      occurrenceId: occurrenceId ?? this.occurrenceId,
      status: status ?? this.status,
      isVerifiedBySystem: isVerifiedBySystem ?? this.isVerifiedBySystem,
      recordedAt: recordedAt ?? this.recordedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (occurrenceId.present) {
      map['occurrence_id'] = Variable<String>(occurrenceId.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (isVerifiedBySystem.present) {
      map['is_verified_by_system'] = Variable<bool>(isVerifiedBySystem.value);
    }
    if (recordedAt.present) {
      map['recorded_at'] = Variable<DateTime>(recordedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalCompletionRecordsCompanion(')
          ..write('id: $id, ')
          ..write('occurrenceId: $occurrenceId, ')
          ..write('status: $status, ')
          ..write('isVerifiedBySystem: $isVerifiedBySystem, ')
          ..write('recordedAt: $recordedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalOverrideRecordsTable extends LocalOverrideRecords
    with TableInfo<$LocalOverrideRecordsTable, LocalOverrideRecord> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalOverrideRecordsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _occurrenceIdMeta = const VerificationMeta(
    'occurrenceId',
  );
  @override
  late final GeneratedColumn<String> occurrenceId = GeneratedColumn<String>(
    'occurrence_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _taskIdMeta = const VerificationMeta('taskId');
  @override
  late final GeneratedColumn<String> taskId = GeneratedColumn<String>(
    'task_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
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
  static const VerificationMeta _expiresAtMeta = const VerificationMeta(
    'expiresAt',
  );
  @override
  late final GeneratedColumn<DateTime> expiresAt = GeneratedColumn<DateTime>(
    'expires_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _localDayKeyMeta = const VerificationMeta(
    'localDayKey',
  );
  @override
  late final GeneratedColumn<String> localDayKey = GeneratedColumn<String>(
    'local_day_key',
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
    requiredDuringInsert: false,
    defaultValue: const Constant('active'),
  );
  static const VerificationMeta _isEmergencyMeta = const VerificationMeta(
    'isEmergency',
  );
  @override
  late final GeneratedColumn<bool> isEmergency = GeneratedColumn<bool>(
    'is_emergency',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_emergency" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _reasonMeta = const VerificationMeta('reason');
  @override
  late final GeneratedColumn<String> reason = GeneratedColumn<String>(
    'reason',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    occurrenceId,
    taskId,
    createdAt,
    expiresAt,
    localDayKey,
    status,
    isEmergency,
    reason,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_override_records';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalOverrideRecord> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('occurrence_id')) {
      context.handle(
        _occurrenceIdMeta,
        occurrenceId.isAcceptableOrUnknown(
          data['occurrence_id']!,
          _occurrenceIdMeta,
        ),
      );
    }
    if (data.containsKey('task_id')) {
      context.handle(
        _taskIdMeta,
        taskId.isAcceptableOrUnknown(data['task_id']!, _taskIdMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('expires_at')) {
      context.handle(
        _expiresAtMeta,
        expiresAt.isAcceptableOrUnknown(data['expires_at']!, _expiresAtMeta),
      );
    } else if (isInserting) {
      context.missing(_expiresAtMeta);
    }
    if (data.containsKey('local_day_key')) {
      context.handle(
        _localDayKeyMeta,
        localDayKey.isAcceptableOrUnknown(
          data['local_day_key']!,
          _localDayKeyMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_localDayKeyMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('is_emergency')) {
      context.handle(
        _isEmergencyMeta,
        isEmergency.isAcceptableOrUnknown(
          data['is_emergency']!,
          _isEmergencyMeta,
        ),
      );
    }
    if (data.containsKey('reason')) {
      context.handle(
        _reasonMeta,
        reason.isAcceptableOrUnknown(data['reason']!, _reasonMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocalOverrideRecord map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalOverrideRecord(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      occurrenceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}occurrence_id'],
      ),
      taskId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}task_id'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      expiresAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}expires_at'],
      )!,
      localDayKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}local_day_key'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      isEmergency: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_emergency'],
      )!,
      reason: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reason'],
      )!,
    );
  }

  @override
  $LocalOverrideRecordsTable createAlias(String alias) {
    return $LocalOverrideRecordsTable(attachedDatabase, alias);
  }
}

class LocalOverrideRecord extends DataClass
    implements Insertable<LocalOverrideRecord> {
  final String id;
  final String? occurrenceId;
  final String? taskId;
  final DateTime createdAt;
  final DateTime expiresAt;
  final String localDayKey;
  final String status;
  final bool isEmergency;
  final String reason;
  const LocalOverrideRecord({
    required this.id,
    this.occurrenceId,
    this.taskId,
    required this.createdAt,
    required this.expiresAt,
    required this.localDayKey,
    required this.status,
    required this.isEmergency,
    required this.reason,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || occurrenceId != null) {
      map['occurrence_id'] = Variable<String>(occurrenceId);
    }
    if (!nullToAbsent || taskId != null) {
      map['task_id'] = Variable<String>(taskId);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    map['expires_at'] = Variable<DateTime>(expiresAt);
    map['local_day_key'] = Variable<String>(localDayKey);
    map['status'] = Variable<String>(status);
    map['is_emergency'] = Variable<bool>(isEmergency);
    map['reason'] = Variable<String>(reason);
    return map;
  }

  LocalOverrideRecordsCompanion toCompanion(bool nullToAbsent) {
    return LocalOverrideRecordsCompanion(
      id: Value(id),
      occurrenceId: occurrenceId == null && nullToAbsent
          ? const Value.absent()
          : Value(occurrenceId),
      taskId: taskId == null && nullToAbsent
          ? const Value.absent()
          : Value(taskId),
      createdAt: Value(createdAt),
      expiresAt: Value(expiresAt),
      localDayKey: Value(localDayKey),
      status: Value(status),
      isEmergency: Value(isEmergency),
      reason: Value(reason),
    );
  }

  factory LocalOverrideRecord.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalOverrideRecord(
      id: serializer.fromJson<String>(json['id']),
      occurrenceId: serializer.fromJson<String?>(json['occurrenceId']),
      taskId: serializer.fromJson<String?>(json['taskId']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      expiresAt: serializer.fromJson<DateTime>(json['expiresAt']),
      localDayKey: serializer.fromJson<String>(json['localDayKey']),
      status: serializer.fromJson<String>(json['status']),
      isEmergency: serializer.fromJson<bool>(json['isEmergency']),
      reason: serializer.fromJson<String>(json['reason']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'occurrenceId': serializer.toJson<String?>(occurrenceId),
      'taskId': serializer.toJson<String?>(taskId),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'expiresAt': serializer.toJson<DateTime>(expiresAt),
      'localDayKey': serializer.toJson<String>(localDayKey),
      'status': serializer.toJson<String>(status),
      'isEmergency': serializer.toJson<bool>(isEmergency),
      'reason': serializer.toJson<String>(reason),
    };
  }

  LocalOverrideRecord copyWith({
    String? id,
    Value<String?> occurrenceId = const Value.absent(),
    Value<String?> taskId = const Value.absent(),
    DateTime? createdAt,
    DateTime? expiresAt,
    String? localDayKey,
    String? status,
    bool? isEmergency,
    String? reason,
  }) => LocalOverrideRecord(
    id: id ?? this.id,
    occurrenceId: occurrenceId.present ? occurrenceId.value : this.occurrenceId,
    taskId: taskId.present ? taskId.value : this.taskId,
    createdAt: createdAt ?? this.createdAt,
    expiresAt: expiresAt ?? this.expiresAt,
    localDayKey: localDayKey ?? this.localDayKey,
    status: status ?? this.status,
    isEmergency: isEmergency ?? this.isEmergency,
    reason: reason ?? this.reason,
  );
  LocalOverrideRecord copyWithCompanion(LocalOverrideRecordsCompanion data) {
    return LocalOverrideRecord(
      id: data.id.present ? data.id.value : this.id,
      occurrenceId: data.occurrenceId.present
          ? data.occurrenceId.value
          : this.occurrenceId,
      taskId: data.taskId.present ? data.taskId.value : this.taskId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      expiresAt: data.expiresAt.present ? data.expiresAt.value : this.expiresAt,
      localDayKey: data.localDayKey.present
          ? data.localDayKey.value
          : this.localDayKey,
      status: data.status.present ? data.status.value : this.status,
      isEmergency: data.isEmergency.present
          ? data.isEmergency.value
          : this.isEmergency,
      reason: data.reason.present ? data.reason.value : this.reason,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalOverrideRecord(')
          ..write('id: $id, ')
          ..write('occurrenceId: $occurrenceId, ')
          ..write('taskId: $taskId, ')
          ..write('createdAt: $createdAt, ')
          ..write('expiresAt: $expiresAt, ')
          ..write('localDayKey: $localDayKey, ')
          ..write('status: $status, ')
          ..write('isEmergency: $isEmergency, ')
          ..write('reason: $reason')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    occurrenceId,
    taskId,
    createdAt,
    expiresAt,
    localDayKey,
    status,
    isEmergency,
    reason,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalOverrideRecord &&
          other.id == this.id &&
          other.occurrenceId == this.occurrenceId &&
          other.taskId == this.taskId &&
          other.createdAt == this.createdAt &&
          other.expiresAt == this.expiresAt &&
          other.localDayKey == this.localDayKey &&
          other.status == this.status &&
          other.isEmergency == this.isEmergency &&
          other.reason == this.reason);
}

class LocalOverrideRecordsCompanion
    extends UpdateCompanion<LocalOverrideRecord> {
  final Value<String> id;
  final Value<String?> occurrenceId;
  final Value<String?> taskId;
  final Value<DateTime> createdAt;
  final Value<DateTime> expiresAt;
  final Value<String> localDayKey;
  final Value<String> status;
  final Value<bool> isEmergency;
  final Value<String> reason;
  final Value<int> rowid;
  const LocalOverrideRecordsCompanion({
    this.id = const Value.absent(),
    this.occurrenceId = const Value.absent(),
    this.taskId = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.expiresAt = const Value.absent(),
    this.localDayKey = const Value.absent(),
    this.status = const Value.absent(),
    this.isEmergency = const Value.absent(),
    this.reason = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalOverrideRecordsCompanion.insert({
    required String id,
    this.occurrenceId = const Value.absent(),
    this.taskId = const Value.absent(),
    required DateTime createdAt,
    required DateTime expiresAt,
    required String localDayKey,
    this.status = const Value.absent(),
    this.isEmergency = const Value.absent(),
    this.reason = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       createdAt = Value(createdAt),
       expiresAt = Value(expiresAt),
       localDayKey = Value(localDayKey);
  static Insertable<LocalOverrideRecord> custom({
    Expression<String>? id,
    Expression<String>? occurrenceId,
    Expression<String>? taskId,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? expiresAt,
    Expression<String>? localDayKey,
    Expression<String>? status,
    Expression<bool>? isEmergency,
    Expression<String>? reason,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (occurrenceId != null) 'occurrence_id': occurrenceId,
      if (taskId != null) 'task_id': taskId,
      if (createdAt != null) 'created_at': createdAt,
      if (expiresAt != null) 'expires_at': expiresAt,
      if (localDayKey != null) 'local_day_key': localDayKey,
      if (status != null) 'status': status,
      if (isEmergency != null) 'is_emergency': isEmergency,
      if (reason != null) 'reason': reason,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalOverrideRecordsCompanion copyWith({
    Value<String>? id,
    Value<String?>? occurrenceId,
    Value<String?>? taskId,
    Value<DateTime>? createdAt,
    Value<DateTime>? expiresAt,
    Value<String>? localDayKey,
    Value<String>? status,
    Value<bool>? isEmergency,
    Value<String>? reason,
    Value<int>? rowid,
  }) {
    return LocalOverrideRecordsCompanion(
      id: id ?? this.id,
      occurrenceId: occurrenceId ?? this.occurrenceId,
      taskId: taskId ?? this.taskId,
      createdAt: createdAt ?? this.createdAt,
      expiresAt: expiresAt ?? this.expiresAt,
      localDayKey: localDayKey ?? this.localDayKey,
      status: status ?? this.status,
      isEmergency: isEmergency ?? this.isEmergency,
      reason: reason ?? this.reason,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (occurrenceId.present) {
      map['occurrence_id'] = Variable<String>(occurrenceId.value);
    }
    if (taskId.present) {
      map['task_id'] = Variable<String>(taskId.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (expiresAt.present) {
      map['expires_at'] = Variable<DateTime>(expiresAt.value);
    }
    if (localDayKey.present) {
      map['local_day_key'] = Variable<String>(localDayKey.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (isEmergency.present) {
      map['is_emergency'] = Variable<bool>(isEmergency.value);
    }
    if (reason.present) {
      map['reason'] = Variable<String>(reason.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalOverrideRecordsCompanion(')
          ..write('id: $id, ')
          ..write('occurrenceId: $occurrenceId, ')
          ..write('taskId: $taskId, ')
          ..write('createdAt: $createdAt, ')
          ..write('expiresAt: $expiresAt, ')
          ..write('localDayKey: $localDayKey, ')
          ..write('status: $status, ')
          ..write('isEmergency: $isEmergency, ')
          ..write('reason: $reason, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalSyncQueueTable extends LocalSyncQueue
    with TableInfo<$LocalSyncQueueTable, LocalSyncQueueData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalSyncQueueTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entityIdMeta = const VerificationMeta(
    'entityId',
  );
  @override
  late final GeneratedColumn<String> entityId = GeneratedColumn<String>(
    'entity_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entityTypeMeta = const VerificationMeta(
    'entityType',
  );
  @override
  late final GeneratedColumn<String> entityType = GeneratedColumn<String>(
    'entity_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _actionMeta = const VerificationMeta('action');
  @override
  late final GeneratedColumn<String> action = GeneratedColumn<String>(
    'action',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _baseVersionMeta = const VerificationMeta(
    'baseVersion',
  );
  @override
  late final GeneratedColumn<int> baseVersion = GeneratedColumn<int>(
    'base_version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _payloadMeta = const VerificationMeta(
    'payload',
  );
  @override
  late final GeneratedColumn<String> payload = GeneratedColumn<String>(
    'payload',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _retryCountMeta = const VerificationMeta(
    'retryCount',
  );
  @override
  late final GeneratedColumn<int> retryCount = GeneratedColumn<int>(
    'retry_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastAttemptAtMeta = const VerificationMeta(
    'lastAttemptAt',
  );
  @override
  late final GeneratedColumn<DateTime> lastAttemptAt =
      GeneratedColumn<DateTime>(
        'last_attempt_at',
        aliasedName,
        true,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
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
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('PENDING'),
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
  List<GeneratedColumn> get $columns => [
    id,
    entityId,
    entityType,
    action,
    baseVersion,
    payload,
    retryCount,
    lastAttemptAt,
    lastError,
    status,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_sync_queue';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalSyncQueueData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('entity_id')) {
      context.handle(
        _entityIdMeta,
        entityId.isAcceptableOrUnknown(data['entity_id']!, _entityIdMeta),
      );
    } else if (isInserting) {
      context.missing(_entityIdMeta);
    }
    if (data.containsKey('entity_type')) {
      context.handle(
        _entityTypeMeta,
        entityType.isAcceptableOrUnknown(data['entity_type']!, _entityTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_entityTypeMeta);
    }
    if (data.containsKey('action')) {
      context.handle(
        _actionMeta,
        action.isAcceptableOrUnknown(data['action']!, _actionMeta),
      );
    } else if (isInserting) {
      context.missing(_actionMeta);
    }
    if (data.containsKey('base_version')) {
      context.handle(
        _baseVersionMeta,
        baseVersion.isAcceptableOrUnknown(
          data['base_version']!,
          _baseVersionMeta,
        ),
      );
    }
    if (data.containsKey('payload')) {
      context.handle(
        _payloadMeta,
        payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta),
      );
    } else if (isInserting) {
      context.missing(_payloadMeta);
    }
    if (data.containsKey('retry_count')) {
      context.handle(
        _retryCountMeta,
        retryCount.isAcceptableOrUnknown(data['retry_count']!, _retryCountMeta),
      );
    }
    if (data.containsKey('last_attempt_at')) {
      context.handle(
        _lastAttemptAtMeta,
        lastAttemptAt.isAcceptableOrUnknown(
          data['last_attempt_at']!,
          _lastAttemptAtMeta,
        ),
      );
    }
    if (data.containsKey('last_error')) {
      context.handle(
        _lastErrorMeta,
        lastError.isAcceptableOrUnknown(data['last_error']!, _lastErrorMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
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
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocalSyncQueueData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalSyncQueueData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      entityId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity_id'],
      )!,
      entityType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity_type'],
      )!,
      action: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}action'],
      )!,
      baseVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}base_version'],
      )!,
      payload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload'],
      )!,
      retryCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}retry_count'],
      )!,
      lastAttemptAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}last_attempt_at'],
      ),
      lastError: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_error'],
      ),
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $LocalSyncQueueTable createAlias(String alias) {
    return $LocalSyncQueueTable(attachedDatabase, alias);
  }
}

class LocalSyncQueueData extends DataClass
    implements Insertable<LocalSyncQueueData> {
  final String id;
  final String entityId;
  final String entityType;
  final String action;
  final int baseVersion;
  final String payload;
  final int retryCount;
  final DateTime? lastAttemptAt;
  final String? lastError;
  final String status;
  final DateTime createdAt;
  const LocalSyncQueueData({
    required this.id,
    required this.entityId,
    required this.entityType,
    required this.action,
    required this.baseVersion,
    required this.payload,
    required this.retryCount,
    this.lastAttemptAt,
    this.lastError,
    required this.status,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['entity_id'] = Variable<String>(entityId);
    map['entity_type'] = Variable<String>(entityType);
    map['action'] = Variable<String>(action);
    map['base_version'] = Variable<int>(baseVersion);
    map['payload'] = Variable<String>(payload);
    map['retry_count'] = Variable<int>(retryCount);
    if (!nullToAbsent || lastAttemptAt != null) {
      map['last_attempt_at'] = Variable<DateTime>(lastAttemptAt);
    }
    if (!nullToAbsent || lastError != null) {
      map['last_error'] = Variable<String>(lastError);
    }
    map['status'] = Variable<String>(status);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  LocalSyncQueueCompanion toCompanion(bool nullToAbsent) {
    return LocalSyncQueueCompanion(
      id: Value(id),
      entityId: Value(entityId),
      entityType: Value(entityType),
      action: Value(action),
      baseVersion: Value(baseVersion),
      payload: Value(payload),
      retryCount: Value(retryCount),
      lastAttemptAt: lastAttemptAt == null && nullToAbsent
          ? const Value.absent()
          : Value(lastAttemptAt),
      lastError: lastError == null && nullToAbsent
          ? const Value.absent()
          : Value(lastError),
      status: Value(status),
      createdAt: Value(createdAt),
    );
  }

  factory LocalSyncQueueData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalSyncQueueData(
      id: serializer.fromJson<String>(json['id']),
      entityId: serializer.fromJson<String>(json['entityId']),
      entityType: serializer.fromJson<String>(json['entityType']),
      action: serializer.fromJson<String>(json['action']),
      baseVersion: serializer.fromJson<int>(json['baseVersion']),
      payload: serializer.fromJson<String>(json['payload']),
      retryCount: serializer.fromJson<int>(json['retryCount']),
      lastAttemptAt: serializer.fromJson<DateTime?>(json['lastAttemptAt']),
      lastError: serializer.fromJson<String?>(json['lastError']),
      status: serializer.fromJson<String>(json['status']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'entityId': serializer.toJson<String>(entityId),
      'entityType': serializer.toJson<String>(entityType),
      'action': serializer.toJson<String>(action),
      'baseVersion': serializer.toJson<int>(baseVersion),
      'payload': serializer.toJson<String>(payload),
      'retryCount': serializer.toJson<int>(retryCount),
      'lastAttemptAt': serializer.toJson<DateTime?>(lastAttemptAt),
      'lastError': serializer.toJson<String?>(lastError),
      'status': serializer.toJson<String>(status),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  LocalSyncQueueData copyWith({
    String? id,
    String? entityId,
    String? entityType,
    String? action,
    int? baseVersion,
    String? payload,
    int? retryCount,
    Value<DateTime?> lastAttemptAt = const Value.absent(),
    Value<String?> lastError = const Value.absent(),
    String? status,
    DateTime? createdAt,
  }) => LocalSyncQueueData(
    id: id ?? this.id,
    entityId: entityId ?? this.entityId,
    entityType: entityType ?? this.entityType,
    action: action ?? this.action,
    baseVersion: baseVersion ?? this.baseVersion,
    payload: payload ?? this.payload,
    retryCount: retryCount ?? this.retryCount,
    lastAttemptAt: lastAttemptAt.present
        ? lastAttemptAt.value
        : this.lastAttemptAt,
    lastError: lastError.present ? lastError.value : this.lastError,
    status: status ?? this.status,
    createdAt: createdAt ?? this.createdAt,
  );
  LocalSyncQueueData copyWithCompanion(LocalSyncQueueCompanion data) {
    return LocalSyncQueueData(
      id: data.id.present ? data.id.value : this.id,
      entityId: data.entityId.present ? data.entityId.value : this.entityId,
      entityType: data.entityType.present
          ? data.entityType.value
          : this.entityType,
      action: data.action.present ? data.action.value : this.action,
      baseVersion: data.baseVersion.present
          ? data.baseVersion.value
          : this.baseVersion,
      payload: data.payload.present ? data.payload.value : this.payload,
      retryCount: data.retryCount.present
          ? data.retryCount.value
          : this.retryCount,
      lastAttemptAt: data.lastAttemptAt.present
          ? data.lastAttemptAt.value
          : this.lastAttemptAt,
      lastError: data.lastError.present ? data.lastError.value : this.lastError,
      status: data.status.present ? data.status.value : this.status,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalSyncQueueData(')
          ..write('id: $id, ')
          ..write('entityId: $entityId, ')
          ..write('entityType: $entityType, ')
          ..write('action: $action, ')
          ..write('baseVersion: $baseVersion, ')
          ..write('payload: $payload, ')
          ..write('retryCount: $retryCount, ')
          ..write('lastAttemptAt: $lastAttemptAt, ')
          ..write('lastError: $lastError, ')
          ..write('status: $status, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    entityId,
    entityType,
    action,
    baseVersion,
    payload,
    retryCount,
    lastAttemptAt,
    lastError,
    status,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalSyncQueueData &&
          other.id == this.id &&
          other.entityId == this.entityId &&
          other.entityType == this.entityType &&
          other.action == this.action &&
          other.baseVersion == this.baseVersion &&
          other.payload == this.payload &&
          other.retryCount == this.retryCount &&
          other.lastAttemptAt == this.lastAttemptAt &&
          other.lastError == this.lastError &&
          other.status == this.status &&
          other.createdAt == this.createdAt);
}

class LocalSyncQueueCompanion extends UpdateCompanion<LocalSyncQueueData> {
  final Value<String> id;
  final Value<String> entityId;
  final Value<String> entityType;
  final Value<String> action;
  final Value<int> baseVersion;
  final Value<String> payload;
  final Value<int> retryCount;
  final Value<DateTime?> lastAttemptAt;
  final Value<String?> lastError;
  final Value<String> status;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const LocalSyncQueueCompanion({
    this.id = const Value.absent(),
    this.entityId = const Value.absent(),
    this.entityType = const Value.absent(),
    this.action = const Value.absent(),
    this.baseVersion = const Value.absent(),
    this.payload = const Value.absent(),
    this.retryCount = const Value.absent(),
    this.lastAttemptAt = const Value.absent(),
    this.lastError = const Value.absent(),
    this.status = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalSyncQueueCompanion.insert({
    required String id,
    required String entityId,
    required String entityType,
    required String action,
    this.baseVersion = const Value.absent(),
    required String payload,
    this.retryCount = const Value.absent(),
    this.lastAttemptAt = const Value.absent(),
    this.lastError = const Value.absent(),
    this.status = const Value.absent(),
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       entityId = Value(entityId),
       entityType = Value(entityType),
       action = Value(action),
       payload = Value(payload),
       createdAt = Value(createdAt);
  static Insertable<LocalSyncQueueData> custom({
    Expression<String>? id,
    Expression<String>? entityId,
    Expression<String>? entityType,
    Expression<String>? action,
    Expression<int>? baseVersion,
    Expression<String>? payload,
    Expression<int>? retryCount,
    Expression<DateTime>? lastAttemptAt,
    Expression<String>? lastError,
    Expression<String>? status,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (entityId != null) 'entity_id': entityId,
      if (entityType != null) 'entity_type': entityType,
      if (action != null) 'action': action,
      if (baseVersion != null) 'base_version': baseVersion,
      if (payload != null) 'payload': payload,
      if (retryCount != null) 'retry_count': retryCount,
      if (lastAttemptAt != null) 'last_attempt_at': lastAttemptAt,
      if (lastError != null) 'last_error': lastError,
      if (status != null) 'status': status,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalSyncQueueCompanion copyWith({
    Value<String>? id,
    Value<String>? entityId,
    Value<String>? entityType,
    Value<String>? action,
    Value<int>? baseVersion,
    Value<String>? payload,
    Value<int>? retryCount,
    Value<DateTime?>? lastAttemptAt,
    Value<String?>? lastError,
    Value<String>? status,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return LocalSyncQueueCompanion(
      id: id ?? this.id,
      entityId: entityId ?? this.entityId,
      entityType: entityType ?? this.entityType,
      action: action ?? this.action,
      baseVersion: baseVersion ?? this.baseVersion,
      payload: payload ?? this.payload,
      retryCount: retryCount ?? this.retryCount,
      lastAttemptAt: lastAttemptAt ?? this.lastAttemptAt,
      lastError: lastError ?? this.lastError,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (entityId.present) {
      map['entity_id'] = Variable<String>(entityId.value);
    }
    if (entityType.present) {
      map['entity_type'] = Variable<String>(entityType.value);
    }
    if (action.present) {
      map['action'] = Variable<String>(action.value);
    }
    if (baseVersion.present) {
      map['base_version'] = Variable<int>(baseVersion.value);
    }
    if (payload.present) {
      map['payload'] = Variable<String>(payload.value);
    }
    if (retryCount.present) {
      map['retry_count'] = Variable<int>(retryCount.value);
    }
    if (lastAttemptAt.present) {
      map['last_attempt_at'] = Variable<DateTime>(lastAttemptAt.value);
    }
    if (lastError.present) {
      map['last_error'] = Variable<String>(lastError.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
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
    return (StringBuffer('LocalSyncQueueCompanion(')
          ..write('id: $id, ')
          ..write('entityId: $entityId, ')
          ..write('entityType: $entityType, ')
          ..write('action: $action, ')
          ..write('baseVersion: $baseVersion, ')
          ..write('payload: $payload, ')
          ..write('retryCount: $retryCount, ')
          ..write('lastAttemptAt: $lastAttemptAt, ')
          ..write('lastError: $lastError, ')
          ..write('status: $status, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalRestrictionEventsTable extends LocalRestrictionEvents
    with TableInfo<$LocalRestrictionEventsTable, LocalRestrictionEvent> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalRestrictionEventsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _taskIdMeta = const VerificationMeta('taskId');
  @override
  late final GeneratedColumn<String> taskId = GeneratedColumn<String>(
    'task_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _occurrenceIdMeta = const VerificationMeta(
    'occurrenceId',
  );
  @override
  late final GeneratedColumn<String> occurrenceId = GeneratedColumn<String>(
    'occurrence_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _eventTypeMeta = const VerificationMeta(
    'eventType',
  );
  @override
  late final GeneratedColumn<String> eventType = GeneratedColumn<String>(
    'event_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _outcomeMeta = const VerificationMeta(
    'outcome',
  );
  @override
  late final GeneratedColumn<String> outcome = GeneratedColumn<String>(
    'outcome',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _reasonMeta = const VerificationMeta('reason');
  @override
  late final GeneratedColumn<String> reason = GeneratedColumn<String>(
    'reason',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _restrictedCountMeta = const VerificationMeta(
    'restrictedCount',
  );
  @override
  late final GeneratedColumn<int> restrictedCount = GeneratedColumn<int>(
    'restricted_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _localDayKeyMeta = const VerificationMeta(
    'localDayKey',
  );
  @override
  late final GeneratedColumn<String> localDayKey = GeneratedColumn<String>(
    'local_day_key',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _occurredAtMeta = const VerificationMeta(
    'occurredAt',
  );
  @override
  late final GeneratedColumn<DateTime> occurredAt = GeneratedColumn<DateTime>(
    'occurred_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _syncedMeta = const VerificationMeta('synced');
  @override
  late final GeneratedColumn<bool> synced = GeneratedColumn<bool>(
    'synced',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("synced" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    taskId,
    occurrenceId,
    eventType,
    outcome,
    reason,
    restrictedCount,
    localDayKey,
    occurredAt,
    synced,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_restriction_events';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalRestrictionEvent> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('task_id')) {
      context.handle(
        _taskIdMeta,
        taskId.isAcceptableOrUnknown(data['task_id']!, _taskIdMeta),
      );
    }
    if (data.containsKey('occurrence_id')) {
      context.handle(
        _occurrenceIdMeta,
        occurrenceId.isAcceptableOrUnknown(
          data['occurrence_id']!,
          _occurrenceIdMeta,
        ),
      );
    }
    if (data.containsKey('event_type')) {
      context.handle(
        _eventTypeMeta,
        eventType.isAcceptableOrUnknown(data['event_type']!, _eventTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_eventTypeMeta);
    }
    if (data.containsKey('outcome')) {
      context.handle(
        _outcomeMeta,
        outcome.isAcceptableOrUnknown(data['outcome']!, _outcomeMeta),
      );
    } else if (isInserting) {
      context.missing(_outcomeMeta);
    }
    if (data.containsKey('reason')) {
      context.handle(
        _reasonMeta,
        reason.isAcceptableOrUnknown(data['reason']!, _reasonMeta),
      );
    } else if (isInserting) {
      context.missing(_reasonMeta);
    }
    if (data.containsKey('restricted_count')) {
      context.handle(
        _restrictedCountMeta,
        restrictedCount.isAcceptableOrUnknown(
          data['restricted_count']!,
          _restrictedCountMeta,
        ),
      );
    }
    if (data.containsKey('local_day_key')) {
      context.handle(
        _localDayKeyMeta,
        localDayKey.isAcceptableOrUnknown(
          data['local_day_key']!,
          _localDayKeyMeta,
        ),
      );
    }
    if (data.containsKey('occurred_at')) {
      context.handle(
        _occurredAtMeta,
        occurredAt.isAcceptableOrUnknown(data['occurred_at']!, _occurredAtMeta),
      );
    } else if (isInserting) {
      context.missing(_occurredAtMeta);
    }
    if (data.containsKey('synced')) {
      context.handle(
        _syncedMeta,
        synced.isAcceptableOrUnknown(data['synced']!, _syncedMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocalRestrictionEvent map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalRestrictionEvent(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      taskId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}task_id'],
      ),
      occurrenceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}occurrence_id'],
      ),
      eventType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}event_type'],
      )!,
      outcome: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}outcome'],
      )!,
      reason: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reason'],
      )!,
      restrictedCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}restricted_count'],
      )!,
      localDayKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}local_day_key'],
      ),
      occurredAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}occurred_at'],
      )!,
      synced: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}synced'],
      )!,
    );
  }

  @override
  $LocalRestrictionEventsTable createAlias(String alias) {
    return $LocalRestrictionEventsTable(attachedDatabase, alias);
  }
}

class LocalRestrictionEvent extends DataClass
    implements Insertable<LocalRestrictionEvent> {
  final String id;
  final String? taskId;
  final String? occurrenceId;
  final String eventType;
  final String outcome;
  final String reason;
  final int restrictedCount;
  final String? localDayKey;
  final DateTime occurredAt;
  final bool synced;
  const LocalRestrictionEvent({
    required this.id,
    this.taskId,
    this.occurrenceId,
    required this.eventType,
    required this.outcome,
    required this.reason,
    required this.restrictedCount,
    this.localDayKey,
    required this.occurredAt,
    required this.synced,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || taskId != null) {
      map['task_id'] = Variable<String>(taskId);
    }
    if (!nullToAbsent || occurrenceId != null) {
      map['occurrence_id'] = Variable<String>(occurrenceId);
    }
    map['event_type'] = Variable<String>(eventType);
    map['outcome'] = Variable<String>(outcome);
    map['reason'] = Variable<String>(reason);
    map['restricted_count'] = Variable<int>(restrictedCount);
    if (!nullToAbsent || localDayKey != null) {
      map['local_day_key'] = Variable<String>(localDayKey);
    }
    map['occurred_at'] = Variable<DateTime>(occurredAt);
    map['synced'] = Variable<bool>(synced);
    return map;
  }

  LocalRestrictionEventsCompanion toCompanion(bool nullToAbsent) {
    return LocalRestrictionEventsCompanion(
      id: Value(id),
      taskId: taskId == null && nullToAbsent
          ? const Value.absent()
          : Value(taskId),
      occurrenceId: occurrenceId == null && nullToAbsent
          ? const Value.absent()
          : Value(occurrenceId),
      eventType: Value(eventType),
      outcome: Value(outcome),
      reason: Value(reason),
      restrictedCount: Value(restrictedCount),
      localDayKey: localDayKey == null && nullToAbsent
          ? const Value.absent()
          : Value(localDayKey),
      occurredAt: Value(occurredAt),
      synced: Value(synced),
    );
  }

  factory LocalRestrictionEvent.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalRestrictionEvent(
      id: serializer.fromJson<String>(json['id']),
      taskId: serializer.fromJson<String?>(json['taskId']),
      occurrenceId: serializer.fromJson<String?>(json['occurrenceId']),
      eventType: serializer.fromJson<String>(json['eventType']),
      outcome: serializer.fromJson<String>(json['outcome']),
      reason: serializer.fromJson<String>(json['reason']),
      restrictedCount: serializer.fromJson<int>(json['restrictedCount']),
      localDayKey: serializer.fromJson<String?>(json['localDayKey']),
      occurredAt: serializer.fromJson<DateTime>(json['occurredAt']),
      synced: serializer.fromJson<bool>(json['synced']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'taskId': serializer.toJson<String?>(taskId),
      'occurrenceId': serializer.toJson<String?>(occurrenceId),
      'eventType': serializer.toJson<String>(eventType),
      'outcome': serializer.toJson<String>(outcome),
      'reason': serializer.toJson<String>(reason),
      'restrictedCount': serializer.toJson<int>(restrictedCount),
      'localDayKey': serializer.toJson<String?>(localDayKey),
      'occurredAt': serializer.toJson<DateTime>(occurredAt),
      'synced': serializer.toJson<bool>(synced),
    };
  }

  LocalRestrictionEvent copyWith({
    String? id,
    Value<String?> taskId = const Value.absent(),
    Value<String?> occurrenceId = const Value.absent(),
    String? eventType,
    String? outcome,
    String? reason,
    int? restrictedCount,
    Value<String?> localDayKey = const Value.absent(),
    DateTime? occurredAt,
    bool? synced,
  }) => LocalRestrictionEvent(
    id: id ?? this.id,
    taskId: taskId.present ? taskId.value : this.taskId,
    occurrenceId: occurrenceId.present ? occurrenceId.value : this.occurrenceId,
    eventType: eventType ?? this.eventType,
    outcome: outcome ?? this.outcome,
    reason: reason ?? this.reason,
    restrictedCount: restrictedCount ?? this.restrictedCount,
    localDayKey: localDayKey.present ? localDayKey.value : this.localDayKey,
    occurredAt: occurredAt ?? this.occurredAt,
    synced: synced ?? this.synced,
  );
  LocalRestrictionEvent copyWithCompanion(
    LocalRestrictionEventsCompanion data,
  ) {
    return LocalRestrictionEvent(
      id: data.id.present ? data.id.value : this.id,
      taskId: data.taskId.present ? data.taskId.value : this.taskId,
      occurrenceId: data.occurrenceId.present
          ? data.occurrenceId.value
          : this.occurrenceId,
      eventType: data.eventType.present ? data.eventType.value : this.eventType,
      outcome: data.outcome.present ? data.outcome.value : this.outcome,
      reason: data.reason.present ? data.reason.value : this.reason,
      restrictedCount: data.restrictedCount.present
          ? data.restrictedCount.value
          : this.restrictedCount,
      localDayKey: data.localDayKey.present
          ? data.localDayKey.value
          : this.localDayKey,
      occurredAt: data.occurredAt.present
          ? data.occurredAt.value
          : this.occurredAt,
      synced: data.synced.present ? data.synced.value : this.synced,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalRestrictionEvent(')
          ..write('id: $id, ')
          ..write('taskId: $taskId, ')
          ..write('occurrenceId: $occurrenceId, ')
          ..write('eventType: $eventType, ')
          ..write('outcome: $outcome, ')
          ..write('reason: $reason, ')
          ..write('restrictedCount: $restrictedCount, ')
          ..write('localDayKey: $localDayKey, ')
          ..write('occurredAt: $occurredAt, ')
          ..write('synced: $synced')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    taskId,
    occurrenceId,
    eventType,
    outcome,
    reason,
    restrictedCount,
    localDayKey,
    occurredAt,
    synced,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalRestrictionEvent &&
          other.id == this.id &&
          other.taskId == this.taskId &&
          other.occurrenceId == this.occurrenceId &&
          other.eventType == this.eventType &&
          other.outcome == this.outcome &&
          other.reason == this.reason &&
          other.restrictedCount == this.restrictedCount &&
          other.localDayKey == this.localDayKey &&
          other.occurredAt == this.occurredAt &&
          other.synced == this.synced);
}

class LocalRestrictionEventsCompanion
    extends UpdateCompanion<LocalRestrictionEvent> {
  final Value<String> id;
  final Value<String?> taskId;
  final Value<String?> occurrenceId;
  final Value<String> eventType;
  final Value<String> outcome;
  final Value<String> reason;
  final Value<int> restrictedCount;
  final Value<String?> localDayKey;
  final Value<DateTime> occurredAt;
  final Value<bool> synced;
  final Value<int> rowid;
  const LocalRestrictionEventsCompanion({
    this.id = const Value.absent(),
    this.taskId = const Value.absent(),
    this.occurrenceId = const Value.absent(),
    this.eventType = const Value.absent(),
    this.outcome = const Value.absent(),
    this.reason = const Value.absent(),
    this.restrictedCount = const Value.absent(),
    this.localDayKey = const Value.absent(),
    this.occurredAt = const Value.absent(),
    this.synced = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalRestrictionEventsCompanion.insert({
    required String id,
    this.taskId = const Value.absent(),
    this.occurrenceId = const Value.absent(),
    required String eventType,
    required String outcome,
    required String reason,
    this.restrictedCount = const Value.absent(),
    this.localDayKey = const Value.absent(),
    required DateTime occurredAt,
    this.synced = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       eventType = Value(eventType),
       outcome = Value(outcome),
       reason = Value(reason),
       occurredAt = Value(occurredAt);
  static Insertable<LocalRestrictionEvent> custom({
    Expression<String>? id,
    Expression<String>? taskId,
    Expression<String>? occurrenceId,
    Expression<String>? eventType,
    Expression<String>? outcome,
    Expression<String>? reason,
    Expression<int>? restrictedCount,
    Expression<String>? localDayKey,
    Expression<DateTime>? occurredAt,
    Expression<bool>? synced,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (taskId != null) 'task_id': taskId,
      if (occurrenceId != null) 'occurrence_id': occurrenceId,
      if (eventType != null) 'event_type': eventType,
      if (outcome != null) 'outcome': outcome,
      if (reason != null) 'reason': reason,
      if (restrictedCount != null) 'restricted_count': restrictedCount,
      if (localDayKey != null) 'local_day_key': localDayKey,
      if (occurredAt != null) 'occurred_at': occurredAt,
      if (synced != null) 'synced': synced,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalRestrictionEventsCompanion copyWith({
    Value<String>? id,
    Value<String?>? taskId,
    Value<String?>? occurrenceId,
    Value<String>? eventType,
    Value<String>? outcome,
    Value<String>? reason,
    Value<int>? restrictedCount,
    Value<String?>? localDayKey,
    Value<DateTime>? occurredAt,
    Value<bool>? synced,
    Value<int>? rowid,
  }) {
    return LocalRestrictionEventsCompanion(
      id: id ?? this.id,
      taskId: taskId ?? this.taskId,
      occurrenceId: occurrenceId ?? this.occurrenceId,
      eventType: eventType ?? this.eventType,
      outcome: outcome ?? this.outcome,
      reason: reason ?? this.reason,
      restrictedCount: restrictedCount ?? this.restrictedCount,
      localDayKey: localDayKey ?? this.localDayKey,
      occurredAt: occurredAt ?? this.occurredAt,
      synced: synced ?? this.synced,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (taskId.present) {
      map['task_id'] = Variable<String>(taskId.value);
    }
    if (occurrenceId.present) {
      map['occurrence_id'] = Variable<String>(occurrenceId.value);
    }
    if (eventType.present) {
      map['event_type'] = Variable<String>(eventType.value);
    }
    if (outcome.present) {
      map['outcome'] = Variable<String>(outcome.value);
    }
    if (reason.present) {
      map['reason'] = Variable<String>(reason.value);
    }
    if (restrictedCount.present) {
      map['restricted_count'] = Variable<int>(restrictedCount.value);
    }
    if (localDayKey.present) {
      map['local_day_key'] = Variable<String>(localDayKey.value);
    }
    if (occurredAt.present) {
      map['occurred_at'] = Variable<DateTime>(occurredAt.value);
    }
    if (synced.present) {
      map['synced'] = Variable<bool>(synced.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalRestrictionEventsCompanion(')
          ..write('id: $id, ')
          ..write('taskId: $taskId, ')
          ..write('occurrenceId: $occurrenceId, ')
          ..write('eventType: $eventType, ')
          ..write('outcome: $outcome, ')
          ..write('reason: $reason, ')
          ..write('restrictedCount: $restrictedCount, ')
          ..write('localDayKey: $localDayKey, ')
          ..write('occurredAt: $occurredAt, ')
          ..write('synced: $synced, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $AppPreferencesTable appPreferences = $AppPreferencesTable(this);
  late final $LocalDailySchedulesTable localDailySchedules =
      $LocalDailySchedulesTable(this);
  late final $LocalScheduleTemplatesTable localScheduleTemplates =
      $LocalScheduleTemplatesTable(this);
  late final $LocalTasksTable localTasks = $LocalTasksTable(this);
  late final $LocalOverridesTable localOverrides = $LocalOverridesTable(this);
  late final $LocalScheduleOccurrencesTable localScheduleOccurrences =
      $LocalScheduleOccurrencesTable(this);
  late final $LocalCompletionRecordsTable localCompletionRecords =
      $LocalCompletionRecordsTable(this);
  late final $LocalOverrideRecordsTable localOverrideRecords =
      $LocalOverrideRecordsTable(this);
  late final $LocalSyncQueueTable localSyncQueue = $LocalSyncQueueTable(this);
  late final $LocalRestrictionEventsTable localRestrictionEvents =
      $LocalRestrictionEventsTable(this);
  late final Index dailySchedulesDateKey = Index(
    'daily_schedules_date_key',
    'CREATE INDEX daily_schedules_date_key ON local_daily_schedules (date_key)',
  );
  late final Index tasksTemplateId = Index(
    'tasks_template_id',
    'CREATE INDEX tasks_template_id ON local_tasks (template_id)',
  );
  late final Index tasksDailyScheduleId = Index(
    'tasks_daily_schedule_id',
    'CREATE INDEX tasks_daily_schedule_id ON local_tasks (daily_schedule_id)',
  );
  late final Index scheduleTemplatesDateKey = Index(
    'schedule_templates_date_key',
    'CREATE INDEX schedule_templates_date_key ON local_schedule_templates (date_key)',
  );
  late final Index scheduleTemplatesTaskId = Index(
    'schedule_templates_task_id',
    'CREATE INDEX schedule_templates_task_id ON local_schedule_templates (task_id)',
  );
  late final Index scheduleOccurrencesScheduledDateStart = Index(
    'schedule_occurrences_scheduled_date_start',
    'CREATE INDEX schedule_occurrences_scheduled_date_start ON local_schedule_occurrences (scheduled_date, actual_start_time)',
  );
  late final Index scheduleOccurrencesTemplateDateStatus = Index(
    'schedule_occurrences_template_date_status',
    'CREATE INDEX schedule_occurrences_template_date_status ON local_schedule_occurrences (template_id, scheduled_date, status)',
  );
  late final Index completionRecordsOccurrenceRecorded = Index(
    'completion_records_occurrence_recorded',
    'CREATE INDEX completion_records_occurrence_recorded ON local_completion_records (occurrence_id, recorded_at)',
  );
  late final Index overrideRecordsDayCreated = Index(
    'override_records_day_created',
    'CREATE INDEX override_records_day_created ON local_override_records (local_day_key, created_at)',
  );
  late final Index overrideRecordsStatusExpiry = Index(
    'override_records_status_expiry',
    'CREATE INDEX override_records_status_expiry ON local_override_records (status, expires_at)',
  );
  late final Index syncQueueStatusCreated = Index(
    'sync_queue_status_created',
    'CREATE INDEX sync_queue_status_created ON local_sync_queue (status, created_at)',
  );
  late final Index syncQueueStatusEntityCreated = Index(
    'sync_queue_status_entity_created',
    'CREATE INDEX sync_queue_status_entity_created ON local_sync_queue (status, entity_id, created_at)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    appPreferences,
    localDailySchedules,
    localScheduleTemplates,
    localTasks,
    localOverrides,
    localScheduleOccurrences,
    localCompletionRecords,
    localOverrideRecords,
    localSyncQueue,
    localRestrictionEvents,
    dailySchedulesDateKey,
    tasksTemplateId,
    tasksDailyScheduleId,
    scheduleTemplatesDateKey,
    scheduleTemplatesTaskId,
    scheduleOccurrencesScheduledDateStart,
    scheduleOccurrencesTemplateDateStatus,
    completionRecordsOccurrenceRecorded,
    overrideRecordsDayCreated,
    overrideRecordsStatusExpiry,
    syncQueueStatusCreated,
    syncQueueStatusEntityCreated,
  ];
}

typedef $$AppPreferencesTableCreateCompanionBuilder =
    AppPreferencesCompanion Function({
      required String key,
      required String value,
      Value<int> rowid,
    });
typedef $$AppPreferencesTableUpdateCompanionBuilder =
    AppPreferencesCompanion Function({
      Value<String> key,
      Value<String> value,
      Value<int> rowid,
    });

class $$AppPreferencesTableFilterComposer
    extends Composer<_$AppDatabase, $AppPreferencesTable> {
  $$AppPreferencesTableFilterComposer({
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
}

class $$AppPreferencesTableOrderingComposer
    extends Composer<_$AppDatabase, $AppPreferencesTable> {
  $$AppPreferencesTableOrderingComposer({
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
}

class $$AppPreferencesTableAnnotationComposer
    extends Composer<_$AppDatabase, $AppPreferencesTable> {
  $$AppPreferencesTableAnnotationComposer({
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
}

class $$AppPreferencesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AppPreferencesTable,
          AppPreference,
          $$AppPreferencesTableFilterComposer,
          $$AppPreferencesTableOrderingComposer,
          $$AppPreferencesTableAnnotationComposer,
          $$AppPreferencesTableCreateCompanionBuilder,
          $$AppPreferencesTableUpdateCompanionBuilder,
          (
            AppPreference,
            BaseReferences<_$AppDatabase, $AppPreferencesTable, AppPreference>,
          ),
          AppPreference,
          PrefetchHooks Function()
        > {
  $$AppPreferencesTableTableManager(
    _$AppDatabase db,
    $AppPreferencesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AppPreferencesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AppPreferencesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AppPreferencesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> key = const Value.absent(),
            Value<String> value = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => AppPreferencesCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback:
              ({
                required String key,
                required String value,
                Value<int> rowid = const Value.absent(),
              }) => AppPreferencesCompanion.insert(
                key: key,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AppPreferencesTable, AppPreference>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $AppPreferencesTable,
                    AppPreference
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AppPreferencesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AppPreferencesTable,
      AppPreference,
      $$AppPreferencesTableFilterComposer,
      $$AppPreferencesTableOrderingComposer,
      $$AppPreferencesTableAnnotationComposer,
      $$AppPreferencesTableCreateCompanionBuilder,
      $$AppPreferencesTableUpdateCompanionBuilder,
      (
        AppPreference,
        BaseReferences<_$AppDatabase, $AppPreferencesTable, AppPreference>,
      ),
      AppPreference,
      PrefetchHooks Function()
    >;
typedef $$LocalDailySchedulesTableCreateCompanionBuilder =
    LocalDailySchedulesCompanion Function({
      required String id,
      required int scheduleNum,
      required String title,
      required String dateKey,
      required DateTime createdAt,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$LocalDailySchedulesTableUpdateCompanionBuilder =
    LocalDailySchedulesCompanion Function({
      Value<String> id,
      Value<int> scheduleNum,
      Value<String> title,
      Value<String> dateKey,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

final class $$LocalDailySchedulesTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $LocalDailySchedulesTable,
          LocalDailySchedule
        > {
  $$LocalDailySchedulesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static MultiTypedResultKey<$LocalTasksTable, List<LocalTask>>
  _localTasksRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.localTasks,
    aliasName: 'local_daily_schedules__id__local_tasks__daily_schedule_id',
  );

  $$LocalTasksTableProcessedTableManager get localTasksRefs {
    final manager = $$LocalTasksTableTableManager($_db, $_db.localTasks).filter(
      (f) => f.dailyScheduleId.id.sqlEquals($_itemColumn<String>('id')!),
    );

    final cache = $_typedResult.readTableOrNull(_localTasksRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$LocalDailySchedulesTableFilterComposer
    extends Composer<_$AppDatabase, $LocalDailySchedulesTable> {
  $$LocalDailySchedulesTableFilterComposer({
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

  ColumnFilters<int> get scheduleNum => $composableBuilder(
    column: $table.scheduleNum,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dateKey => $composableBuilder(
    column: $table.dateKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> localTasksRefs(
    Expression<bool> Function($$LocalTasksTableFilterComposer f) f,
  ) {
    final $$LocalTasksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.localTasks,
      getReferencedColumn: (t) => t.dailyScheduleId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LocalTasksTableFilterComposer(
            $db: $db,
            $table: $db.localTasks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$LocalDailySchedulesTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalDailySchedulesTable> {
  $$LocalDailySchedulesTableOrderingComposer({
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

  ColumnOrderings<int> get scheduleNum => $composableBuilder(
    column: $table.scheduleNum,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dateKey => $composableBuilder(
    column: $table.dateKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalDailySchedulesTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalDailySchedulesTable> {
  $$LocalDailySchedulesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get scheduleNum => $composableBuilder(
    column: $table.scheduleNum,
    builder: (column) => column,
  );

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get dateKey =>
      $composableBuilder(column: $table.dateKey, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  Expression<T> localTasksRefs<T extends Object>(
    Expression<T> Function($$LocalTasksTableAnnotationComposer a) f,
  ) {
    final $$LocalTasksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.localTasks,
      getReferencedColumn: (t) => t.dailyScheduleId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LocalTasksTableAnnotationComposer(
            $db: $db,
            $table: $db.localTasks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$LocalDailySchedulesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalDailySchedulesTable,
          LocalDailySchedule,
          $$LocalDailySchedulesTableFilterComposer,
          $$LocalDailySchedulesTableOrderingComposer,
          $$LocalDailySchedulesTableAnnotationComposer,
          $$LocalDailySchedulesTableCreateCompanionBuilder,
          $$LocalDailySchedulesTableUpdateCompanionBuilder,
          (LocalDailySchedule, $$LocalDailySchedulesTableReferences),
          LocalDailySchedule,
          PrefetchHooks Function({bool localTasksRefs})
        > {
  $$LocalDailySchedulesTableTableManager(
    _$AppDatabase db,
    $LocalDailySchedulesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalDailySchedulesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalDailySchedulesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$LocalDailySchedulesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<int> scheduleNum = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> dateKey = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalDailySchedulesCompanion(
                id: id,
                scheduleNum: scheduleNum,
                title: title,
                dateKey: dateKey,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required int scheduleNum,
                required String title,
                required String dateKey,
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => LocalDailySchedulesCompanion.insert(
                id: id,
                scheduleNum: scheduleNum,
                title: title,
                dateKey: dateKey,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocalDailySchedulesTable, LocalDailySchedule>(
                    table,
                  ),
                  $$LocalDailySchedulesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({localTasksRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (localTasksRefs) db.localTasks],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (localTasksRefs)
                    await $_getPrefetchedData<
                      LocalDailySchedule,
                      $LocalDailySchedulesTable,
                      LocalTask
                    >(
                      currentTable: table,
                      referencedTable: $$LocalDailySchedulesTableReferences
                          ._localTasksRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$LocalDailySchedulesTableReferences(
                            db,
                            table,
                            p0,
                          ).localTasksRefs,
                      referencedItemsForCurrentItem: (item, referencedItems) =>
                          referencedItems.where(
                            (e) => e.dailyScheduleId == item.id,
                          ),
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$LocalDailySchedulesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalDailySchedulesTable,
      LocalDailySchedule,
      $$LocalDailySchedulesTableFilterComposer,
      $$LocalDailySchedulesTableOrderingComposer,
      $$LocalDailySchedulesTableAnnotationComposer,
      $$LocalDailySchedulesTableCreateCompanionBuilder,
      $$LocalDailySchedulesTableUpdateCompanionBuilder,
      (LocalDailySchedule, $$LocalDailySchedulesTableReferences),
      LocalDailySchedule,
      PrefetchHooks Function({bool localTasksRefs})
    >;
typedef $$LocalScheduleTemplatesTableCreateCompanionBuilder =
    LocalScheduleTemplatesCompanion Function({
      required String id,
      Value<String> name,
      Value<String?> dateKey,
      Value<String?> taskId,
      required String startTime,
      required String endTime,
      required String recurrenceRules,
      required String timezonePolicy,
      Value<int> rowid,
    });
typedef $$LocalScheduleTemplatesTableUpdateCompanionBuilder =
    LocalScheduleTemplatesCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String?> dateKey,
      Value<String?> taskId,
      Value<String> startTime,
      Value<String> endTime,
      Value<String> recurrenceRules,
      Value<String> timezonePolicy,
      Value<int> rowid,
    });

final class $$LocalScheduleTemplatesTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $LocalScheduleTemplatesTable,
          LocalScheduleTemplate
        > {
  $$LocalScheduleTemplatesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static MultiTypedResultKey<$LocalTasksTable, List<LocalTask>>
  _localTasksRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.localTasks,
    aliasName: 'local_schedule_templates__id__local_tasks__template_id',
  );

  $$LocalTasksTableProcessedTableManager get localTasksRefs {
    final manager = $$LocalTasksTableTableManager(
      $_db,
      $_db.localTasks,
    ).filter((f) => f.templateId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_localTasksRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<
    $LocalScheduleOccurrencesTable,
    List<LocalScheduleOccurrence>
  >
  _localScheduleOccurrencesRefsTable(
    _$AppDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.localScheduleOccurrences,
    aliasName:
        'local_schedule_templates__id__local_schedule_occurrences__template_id',
  );

  $$LocalScheduleOccurrencesTableProcessedTableManager
  get localScheduleOccurrencesRefs {
    final manager = $$LocalScheduleOccurrencesTableTableManager(
      $_db,
      $_db.localScheduleOccurrences,
    ).filter((f) => f.templateId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _localScheduleOccurrencesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$LocalScheduleTemplatesTableFilterComposer
    extends Composer<_$AppDatabase, $LocalScheduleTemplatesTable> {
  $$LocalScheduleTemplatesTableFilterComposer({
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

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dateKey => $composableBuilder(
    column: $table.dateKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get taskId => $composableBuilder(
    column: $table.taskId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get startTime => $composableBuilder(
    column: $table.startTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get endTime => $composableBuilder(
    column: $table.endTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get recurrenceRules => $composableBuilder(
    column: $table.recurrenceRules,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get timezonePolicy => $composableBuilder(
    column: $table.timezonePolicy,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> localTasksRefs(
    Expression<bool> Function($$LocalTasksTableFilterComposer f) f,
  ) {
    final $$LocalTasksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.localTasks,
      getReferencedColumn: (t) => t.templateId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LocalTasksTableFilterComposer(
            $db: $db,
            $table: $db.localTasks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> localScheduleOccurrencesRefs(
    Expression<bool> Function($$LocalScheduleOccurrencesTableFilterComposer f)
    f,
  ) {
    final $$LocalScheduleOccurrencesTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.localScheduleOccurrences,
          getReferencedColumn: (t) => t.templateId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$LocalScheduleOccurrencesTableFilterComposer(
                $db: $db,
                $table: $db.localScheduleOccurrences,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$LocalScheduleTemplatesTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalScheduleTemplatesTable> {
  $$LocalScheduleTemplatesTableOrderingComposer({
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

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dateKey => $composableBuilder(
    column: $table.dateKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get taskId => $composableBuilder(
    column: $table.taskId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get startTime => $composableBuilder(
    column: $table.startTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get endTime => $composableBuilder(
    column: $table.endTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get recurrenceRules => $composableBuilder(
    column: $table.recurrenceRules,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get timezonePolicy => $composableBuilder(
    column: $table.timezonePolicy,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalScheduleTemplatesTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalScheduleTemplatesTable> {
  $$LocalScheduleTemplatesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get dateKey =>
      $composableBuilder(column: $table.dateKey, builder: (column) => column);

  GeneratedColumn<String> get taskId =>
      $composableBuilder(column: $table.taskId, builder: (column) => column);

  GeneratedColumn<String> get startTime =>
      $composableBuilder(column: $table.startTime, builder: (column) => column);

  GeneratedColumn<String> get endTime =>
      $composableBuilder(column: $table.endTime, builder: (column) => column);

  GeneratedColumn<String> get recurrenceRules => $composableBuilder(
    column: $table.recurrenceRules,
    builder: (column) => column,
  );

  GeneratedColumn<String> get timezonePolicy => $composableBuilder(
    column: $table.timezonePolicy,
    builder: (column) => column,
  );

  Expression<T> localTasksRefs<T extends Object>(
    Expression<T> Function($$LocalTasksTableAnnotationComposer a) f,
  ) {
    final $$LocalTasksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.localTasks,
      getReferencedColumn: (t) => t.templateId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LocalTasksTableAnnotationComposer(
            $db: $db,
            $table: $db.localTasks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> localScheduleOccurrencesRefs<T extends Object>(
    Expression<T> Function($$LocalScheduleOccurrencesTableAnnotationComposer a)
    f,
  ) {
    final $$LocalScheduleOccurrencesTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.localScheduleOccurrences,
          getReferencedColumn: (t) => t.templateId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$LocalScheduleOccurrencesTableAnnotationComposer(
                $db: $db,
                $table: $db.localScheduleOccurrences,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$LocalScheduleTemplatesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalScheduleTemplatesTable,
          LocalScheduleTemplate,
          $$LocalScheduleTemplatesTableFilterComposer,
          $$LocalScheduleTemplatesTableOrderingComposer,
          $$LocalScheduleTemplatesTableAnnotationComposer,
          $$LocalScheduleTemplatesTableCreateCompanionBuilder,
          $$LocalScheduleTemplatesTableUpdateCompanionBuilder,
          (LocalScheduleTemplate, $$LocalScheduleTemplatesTableReferences),
          LocalScheduleTemplate,
          PrefetchHooks Function({
            bool localTasksRefs,
            bool localScheduleOccurrencesRefs,
          })
        > {
  $$LocalScheduleTemplatesTableTableManager(
    _$AppDatabase db,
    $LocalScheduleTemplatesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalScheduleTemplatesTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$LocalScheduleTemplatesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$LocalScheduleTemplatesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> dateKey = const Value.absent(),
                Value<String?> taskId = const Value.absent(),
                Value<String> startTime = const Value.absent(),
                Value<String> endTime = const Value.absent(),
                Value<String> recurrenceRules = const Value.absent(),
                Value<String> timezonePolicy = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalScheduleTemplatesCompanion(
                id: id,
                name: name,
                dateKey: dateKey,
                taskId: taskId,
                startTime: startTime,
                endTime: endTime,
                recurrenceRules: recurrenceRules,
                timezonePolicy: timezonePolicy,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String> name = const Value.absent(),
                Value<String?> dateKey = const Value.absent(),
                Value<String?> taskId = const Value.absent(),
                required String startTime,
                required String endTime,
                required String recurrenceRules,
                required String timezonePolicy,
                Value<int> rowid = const Value.absent(),
              }) => LocalScheduleTemplatesCompanion.insert(
                id: id,
                name: name,
                dateKey: dateKey,
                taskId: taskId,
                startTime: startTime,
                endTime: endTime,
                recurrenceRules: recurrenceRules,
                timezonePolicy: timezonePolicy,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $LocalScheduleTemplatesTable,
                    LocalScheduleTemplate
                  >(table),
                  $$LocalScheduleTemplatesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({localTasksRefs = false, localScheduleOccurrencesRefs = false}) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (localTasksRefs) db.localTasks,
                    if (localScheduleOccurrencesRefs)
                      db.localScheduleOccurrences,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (localTasksRefs)
                        await $_getPrefetchedData<
                          LocalScheduleTemplate,
                          $LocalScheduleTemplatesTable,
                          LocalTask
                        >(
                          currentTable: table,
                          referencedTable:
                              $$LocalScheduleTemplatesTableReferences
                                  ._localTasksRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$LocalScheduleTemplatesTableReferences(
                                db,
                                table,
                                p0,
                              ).localTasksRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.templateId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (localScheduleOccurrencesRefs)
                        await $_getPrefetchedData<
                          LocalScheduleTemplate,
                          $LocalScheduleTemplatesTable,
                          LocalScheduleOccurrence
                        >(
                          currentTable: table,
                          referencedTable:
                              $$LocalScheduleTemplatesTableReferences
                                  ._localScheduleOccurrencesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$LocalScheduleTemplatesTableReferences(
                                db,
                                table,
                                p0,
                              ).localScheduleOccurrencesRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.templateId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$LocalScheduleTemplatesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalScheduleTemplatesTable,
      LocalScheduleTemplate,
      $$LocalScheduleTemplatesTableFilterComposer,
      $$LocalScheduleTemplatesTableOrderingComposer,
      $$LocalScheduleTemplatesTableAnnotationComposer,
      $$LocalScheduleTemplatesTableCreateCompanionBuilder,
      $$LocalScheduleTemplatesTableUpdateCompanionBuilder,
      (LocalScheduleTemplate, $$LocalScheduleTemplatesTableReferences),
      LocalScheduleTemplate,
      PrefetchHooks Function({
        bool localTasksRefs,
        bool localScheduleOccurrencesRefs,
      })
    >;
typedef $$LocalTasksTableCreateCompanionBuilder = LocalTasksCompanion Function({
  required String id,
  Value<String?> templateId,
  Value<String?> dailyScheduleId,
  required String title,
  Value<String> description,
  Value<String> taskType,
  Value<String> restrictedApps,
  Value<String> permittedApps,
  Value<String?> movementConfig,
  Value<String?> startTime,
  Value<int?> durationMinutes,
  Value<int?> targetSteps,
  Value<bool> enforceWithTime,
  Value<bool> isArchived,
  Value<bool> synced,
  Value<int> overrideCount,
  Value<String> status,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$LocalTasksTableUpdateCompanionBuilder = LocalTasksCompanion Function({
  Value<String> id,
  Value<String?> templateId,
  Value<String?> dailyScheduleId,
  Value<String> title,
  Value<String> description,
  Value<String> taskType,
  Value<String> restrictedApps,
  Value<String> permittedApps,
  Value<String?> movementConfig,
  Value<String?> startTime,
  Value<int?> durationMinutes,
  Value<int?> targetSteps,
  Value<bool> enforceWithTime,
  Value<bool> isArchived,
  Value<bool> synced,
  Value<int> overrideCount,
  Value<String> status,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

final class $$LocalTasksTableReferences
    extends BaseReferences<_$AppDatabase, $LocalTasksTable, LocalTask> {
  $$LocalTasksTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $LocalScheduleTemplatesTable _templateIdTable(_$AppDatabase db) => db
      .localScheduleTemplates
      .createAlias('local_tasks__template_id__local_schedule_templates__id');

  $$LocalScheduleTemplatesTableProcessedTableManager? get templateId {
    final $_column = $_itemColumn<String>('template_id');
    if ($_column == null) return null;
    final manager = $$LocalScheduleTemplatesTableTableManager(
      $_db,
      $_db.localScheduleTemplates,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_templateIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $LocalDailySchedulesTable _dailyScheduleIdTable(_$AppDatabase db) => db
      .localDailySchedules
      .createAlias('local_tasks__daily_schedule_id__local_daily_schedules__id');

  $$LocalDailySchedulesTableProcessedTableManager? get dailyScheduleId {
    final $_column = $_itemColumn<String>('daily_schedule_id');
    if ($_column == null) return null;
    final manager = $$LocalDailySchedulesTableTableManager(
      $_db,
      $_db.localDailySchedules,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_dailyScheduleIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$LocalOverridesTable, List<LocalOverride>>
  _localOverridesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.localOverrides,
    aliasName: 'local_tasks__id__local_overrides__task_id',
  );

  $$LocalOverridesTableProcessedTableManager get localOverridesRefs {
    final manager = $$LocalOverridesTableTableManager(
      $_db,
      $_db.localOverrides,
    ).filter((f) => f.taskId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_localOverridesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$LocalTasksTableFilterComposer
    extends Composer<_$AppDatabase, $LocalTasksTable> {
  $$LocalTasksTableFilterComposer({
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

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get taskType => $composableBuilder(
    column: $table.taskType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get restrictedApps => $composableBuilder(
    column: $table.restrictedApps,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get permittedApps => $composableBuilder(
    column: $table.permittedApps,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get movementConfig => $composableBuilder(
    column: $table.movementConfig,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get startTime => $composableBuilder(
    column: $table.startTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMinutes => $composableBuilder(
    column: $table.durationMinutes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get targetSteps => $composableBuilder(
    column: $table.targetSteps,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get enforceWithTime => $composableBuilder(
    column: $table.enforceWithTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isArchived => $composableBuilder(
    column: $table.isArchived,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get synced => $composableBuilder(
    column: $table.synced,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get overrideCount => $composableBuilder(
    column: $table.overrideCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$LocalScheduleTemplatesTableFilterComposer get templateId {
    final $$LocalScheduleTemplatesTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.templateId,
          referencedTable: $db.localScheduleTemplates,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$LocalScheduleTemplatesTableFilterComposer(
                $db: $db,
                $table: $db.localScheduleTemplates,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }

  $$LocalDailySchedulesTableFilterComposer get dailyScheduleId {
    final $$LocalDailySchedulesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.dailyScheduleId,
      referencedTable: $db.localDailySchedules,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LocalDailySchedulesTableFilterComposer(
            $db: $db,
            $table: $db.localDailySchedules,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> localOverridesRefs(
    Expression<bool> Function($$LocalOverridesTableFilterComposer f) f,
  ) {
    final $$LocalOverridesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.localOverrides,
      getReferencedColumn: (t) => t.taskId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LocalOverridesTableFilterComposer(
            $db: $db,
            $table: $db.localOverrides,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$LocalTasksTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalTasksTable> {
  $$LocalTasksTableOrderingComposer({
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

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get taskType => $composableBuilder(
    column: $table.taskType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get restrictedApps => $composableBuilder(
    column: $table.restrictedApps,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get permittedApps => $composableBuilder(
    column: $table.permittedApps,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get movementConfig => $composableBuilder(
    column: $table.movementConfig,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get startTime => $composableBuilder(
    column: $table.startTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMinutes => $composableBuilder(
    column: $table.durationMinutes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get targetSteps => $composableBuilder(
    column: $table.targetSteps,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get enforceWithTime => $composableBuilder(
    column: $table.enforceWithTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isArchived => $composableBuilder(
    column: $table.isArchived,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get synced => $composableBuilder(
    column: $table.synced,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get overrideCount => $composableBuilder(
    column: $table.overrideCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$LocalScheduleTemplatesTableOrderingComposer get templateId {
    final $$LocalScheduleTemplatesTableOrderingComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.templateId,
          referencedTable: $db.localScheduleTemplates,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$LocalScheduleTemplatesTableOrderingComposer(
                $db: $db,
                $table: $db.localScheduleTemplates,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }

  $$LocalDailySchedulesTableOrderingComposer get dailyScheduleId {
    final $$LocalDailySchedulesTableOrderingComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.dailyScheduleId,
          referencedTable: $db.localDailySchedules,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$LocalDailySchedulesTableOrderingComposer(
                $db: $db,
                $table: $db.localDailySchedules,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$LocalTasksTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalTasksTable> {
  $$LocalTasksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => column,
  );

  GeneratedColumn<String> get taskType =>
      $composableBuilder(column: $table.taskType, builder: (column) => column);

  GeneratedColumn<String> get restrictedApps => $composableBuilder(
    column: $table.restrictedApps,
    builder: (column) => column,
  );

  GeneratedColumn<String> get permittedApps => $composableBuilder(
    column: $table.permittedApps,
    builder: (column) => column,
  );

  GeneratedColumn<String> get movementConfig => $composableBuilder(
    column: $table.movementConfig,
    builder: (column) => column,
  );

  GeneratedColumn<String> get startTime =>
      $composableBuilder(column: $table.startTime, builder: (column) => column);

  GeneratedColumn<int> get durationMinutes => $composableBuilder(
    column: $table.durationMinutes,
    builder: (column) => column,
  );

  GeneratedColumn<int> get targetSteps => $composableBuilder(
    column: $table.targetSteps,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get enforceWithTime => $composableBuilder(
    column: $table.enforceWithTime,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isArchived => $composableBuilder(
    column: $table.isArchived,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get synced =>
      $composableBuilder(column: $table.synced, builder: (column) => column);

  GeneratedColumn<int> get overrideCount => $composableBuilder(
    column: $table.overrideCount,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  $$LocalScheduleTemplatesTableAnnotationComposer get templateId {
    final $$LocalScheduleTemplatesTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.templateId,
          referencedTable: $db.localScheduleTemplates,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$LocalScheduleTemplatesTableAnnotationComposer(
                $db: $db,
                $table: $db.localScheduleTemplates,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }

  $$LocalDailySchedulesTableAnnotationComposer get dailyScheduleId {
    final $$LocalDailySchedulesTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.dailyScheduleId,
          referencedTable: $db.localDailySchedules,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$LocalDailySchedulesTableAnnotationComposer(
                $db: $db,
                $table: $db.localDailySchedules,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }

  Expression<T> localOverridesRefs<T extends Object>(
    Expression<T> Function($$LocalOverridesTableAnnotationComposer a) f,
  ) {
    final $$LocalOverridesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.localOverrides,
      getReferencedColumn: (t) => t.taskId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LocalOverridesTableAnnotationComposer(
            $db: $db,
            $table: $db.localOverrides,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$LocalTasksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalTasksTable,
          LocalTask,
          $$LocalTasksTableFilterComposer,
          $$LocalTasksTableOrderingComposer,
          $$LocalTasksTableAnnotationComposer,
          $$LocalTasksTableCreateCompanionBuilder,
          $$LocalTasksTableUpdateCompanionBuilder,
          (LocalTask, $$LocalTasksTableReferences),
          LocalTask,
          PrefetchHooks Function({
            bool templateId,
            bool dailyScheduleId,
            bool localOverridesRefs,
          })
        > {
  $$LocalTasksTableTableManager(_$AppDatabase db, $LocalTasksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalTasksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalTasksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalTasksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String?> templateId = const Value.absent(),
                Value<String?> dailyScheduleId = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> description = const Value.absent(),
                Value<String> taskType = const Value.absent(),
                Value<String> restrictedApps = const Value.absent(),
                Value<String> permittedApps = const Value.absent(),
                Value<String?> movementConfig = const Value.absent(),
                Value<String?> startTime = const Value.absent(),
                Value<int?> durationMinutes = const Value.absent(),
                Value<int?> targetSteps = const Value.absent(),
                Value<bool> enforceWithTime = const Value.absent(),
                Value<bool> isArchived = const Value.absent(),
                Value<bool> synced = const Value.absent(),
                Value<int> overrideCount = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalTasksCompanion(
                id: id,
                templateId: templateId,
                dailyScheduleId: dailyScheduleId,
                title: title,
                description: description,
                taskType: taskType,
                restrictedApps: restrictedApps,
                permittedApps: permittedApps,
                movementConfig: movementConfig,
                startTime: startTime,
                durationMinutes: durationMinutes,
                targetSteps: targetSteps,
                enforceWithTime: enforceWithTime,
                isArchived: isArchived,
                synced: synced,
                overrideCount: overrideCount,
                status: status,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String?> templateId = const Value.absent(),
                Value<String?> dailyScheduleId = const Value.absent(),
                required String title,
                Value<String> description = const Value.absent(),
                Value<String> taskType = const Value.absent(),
                Value<String> restrictedApps = const Value.absent(),
                Value<String> permittedApps = const Value.absent(),
                Value<String?> movementConfig = const Value.absent(),
                Value<String?> startTime = const Value.absent(),
                Value<int?> durationMinutes = const Value.absent(),
                Value<int?> targetSteps = const Value.absent(),
                Value<bool> enforceWithTime = const Value.absent(),
                Value<bool> isArchived = const Value.absent(),
                Value<bool> synced = const Value.absent(),
                Value<int> overrideCount = const Value.absent(),
                Value<String> status = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => LocalTasksCompanion.insert(
                id: id,
                templateId: templateId,
                dailyScheduleId: dailyScheduleId,
                title: title,
                description: description,
                taskType: taskType,
                restrictedApps: restrictedApps,
                permittedApps: permittedApps,
                movementConfig: movementConfig,
                startTime: startTime,
                durationMinutes: durationMinutes,
                targetSteps: targetSteps,
                enforceWithTime: enforceWithTime,
                isArchived: isArchived,
                synced: synced,
                overrideCount: overrideCount,
                status: status,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocalTasksTable, LocalTask>(table),
                  $$LocalTasksTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                templateId = false,
                dailyScheduleId = false,
                localOverridesRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (localOverridesRefs) db.localOverrides,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (templateId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.templateId,
                            referencedTable: $$LocalTasksTableReferences
                                ._templateIdTable(db),
                            referencedColumn: $$LocalTasksTableReferences
                                ._templateIdTable(db)
                                .id,
                          ) as T;
                        }
                        if (dailyScheduleId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.dailyScheduleId,
                            referencedTable: $$LocalTasksTableReferences
                                ._dailyScheduleIdTable(db),
                            referencedColumn: $$LocalTasksTableReferences
                                ._dailyScheduleIdTable(db)
                                .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (localOverridesRefs)
                        await $_getPrefetchedData<
                          LocalTask,
                          $LocalTasksTable,
                          LocalOverride
                        >(
                          currentTable: table,
                          referencedTable: $$LocalTasksTableReferences
                              ._localOverridesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$LocalTasksTableReferences(
                                db,
                                table,
                                p0,
                              ).localOverridesRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.taskId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$LocalTasksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalTasksTable,
      LocalTask,
      $$LocalTasksTableFilterComposer,
      $$LocalTasksTableOrderingComposer,
      $$LocalTasksTableAnnotationComposer,
      $$LocalTasksTableCreateCompanionBuilder,
      $$LocalTasksTableUpdateCompanionBuilder,
      (LocalTask, $$LocalTasksTableReferences),
      LocalTask,
      PrefetchHooks Function({
        bool templateId,
        bool dailyScheduleId,
        bool localOverridesRefs,
      })
    >;
typedef $$LocalOverridesTableCreateCompanionBuilder =
    LocalOverridesCompanion Function({
      required String id,
      required String taskId,
      required String reason,
      required DateTime createdAt,
      Value<int> rowid,
    });
typedef $$LocalOverridesTableUpdateCompanionBuilder =
    LocalOverridesCompanion Function({
      Value<String> id,
      Value<String> taskId,
      Value<String> reason,
      Value<DateTime> createdAt,
      Value<int> rowid,
    });

final class $$LocalOverridesTableReferences
    extends BaseReferences<_$AppDatabase, $LocalOverridesTable, LocalOverride> {
  $$LocalOverridesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $LocalTasksTable _taskIdTable(_$AppDatabase db) =>
      db.localTasks.createAlias('local_overrides__task_id__local_tasks__id');

  $$LocalTasksTableProcessedTableManager get taskId {
    final $_column = $_itemColumn<String>('task_id')!;

    final manager = $$LocalTasksTableTableManager(
      $_db,
      $_db.localTasks,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_taskIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$LocalOverridesTableFilterComposer
    extends Composer<_$AppDatabase, $LocalOverridesTable> {
  $$LocalOverridesTableFilterComposer({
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

  ColumnFilters<String> get reason => $composableBuilder(
    column: $table.reason,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  $$LocalTasksTableFilterComposer get taskId {
    final $$LocalTasksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.taskId,
      referencedTable: $db.localTasks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LocalTasksTableFilterComposer(
            $db: $db,
            $table: $db.localTasks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$LocalOverridesTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalOverridesTable> {
  $$LocalOverridesTableOrderingComposer({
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

  ColumnOrderings<String> get reason => $composableBuilder(
    column: $table.reason,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$LocalTasksTableOrderingComposer get taskId {
    final $$LocalTasksTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.taskId,
      referencedTable: $db.localTasks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LocalTasksTableOrderingComposer(
            $db: $db,
            $table: $db.localTasks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$LocalOverridesTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalOverridesTable> {
  $$LocalOverridesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get reason =>
      $composableBuilder(column: $table.reason, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  $$LocalTasksTableAnnotationComposer get taskId {
    final $$LocalTasksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.taskId,
      referencedTable: $db.localTasks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LocalTasksTableAnnotationComposer(
            $db: $db,
            $table: $db.localTasks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$LocalOverridesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalOverridesTable,
          LocalOverride,
          $$LocalOverridesTableFilterComposer,
          $$LocalOverridesTableOrderingComposer,
          $$LocalOverridesTableAnnotationComposer,
          $$LocalOverridesTableCreateCompanionBuilder,
          $$LocalOverridesTableUpdateCompanionBuilder,
          (LocalOverride, $$LocalOverridesTableReferences),
          LocalOverride,
          PrefetchHooks Function({bool taskId})
        > {
  $$LocalOverridesTableTableManager(
    _$AppDatabase db,
    $LocalOverridesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalOverridesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalOverridesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalOverridesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> taskId = const Value.absent(),
                Value<String> reason = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalOverridesCompanion(
                id: id,
                taskId: taskId,
                reason: reason,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String taskId,
                required String reason,
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => LocalOverridesCompanion.insert(
                id: id,
                taskId: taskId,
                reason: reason,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocalOverridesTable, LocalOverride>(table),
                  $$LocalOverridesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({taskId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (taskId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.taskId,
                        referencedTable: $$LocalOverridesTableReferences
                            ._taskIdTable(db),
                        referencedColumn: $$LocalOverridesTableReferences
                            ._taskIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$LocalOverridesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalOverridesTable,
      LocalOverride,
      $$LocalOverridesTableFilterComposer,
      $$LocalOverridesTableOrderingComposer,
      $$LocalOverridesTableAnnotationComposer,
      $$LocalOverridesTableCreateCompanionBuilder,
      $$LocalOverridesTableUpdateCompanionBuilder,
      (LocalOverride, $$LocalOverridesTableReferences),
      LocalOverride,
      PrefetchHooks Function({bool taskId})
    >;
typedef $$LocalScheduleOccurrencesTableCreateCompanionBuilder =
    LocalScheduleOccurrencesCompanion Function({
      required String id,
      required String templateId,
      required DateTime scheduledDate,
      Value<DateTime?> actualStartTime,
      Value<DateTime?> actualEndTime,
      Value<String> status,
      Value<int> rowid,
    });
typedef $$LocalScheduleOccurrencesTableUpdateCompanionBuilder =
    LocalScheduleOccurrencesCompanion Function({
      Value<String> id,
      Value<String> templateId,
      Value<DateTime> scheduledDate,
      Value<DateTime?> actualStartTime,
      Value<DateTime?> actualEndTime,
      Value<String> status,
      Value<int> rowid,
    });

final class $$LocalScheduleOccurrencesTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $LocalScheduleOccurrencesTable,
          LocalScheduleOccurrence
        > {
  $$LocalScheduleOccurrencesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $LocalScheduleTemplatesTable _templateIdTable(_$AppDatabase db) =>
      db.localScheduleTemplates.createAlias(
        'local_schedule_occurrences__template_id__local_schedule_templates__id',
      );

  $$LocalScheduleTemplatesTableProcessedTableManager get templateId {
    final $_column = $_itemColumn<String>('template_id')!;

    final manager = $$LocalScheduleTemplatesTableTableManager(
      $_db,
      $_db.localScheduleTemplates,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_templateIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<
    $LocalCompletionRecordsTable,
    List<LocalCompletionRecord>
  >
  _localCompletionRecordsRefsTable(_$AppDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.localCompletionRecords,
        aliasName: 'local_schedule_occurrences__id__local_completion_records__occurrence_id',
      );

  $$LocalCompletionRecordsTableProcessedTableManager
  get localCompletionRecordsRefs {
    final manager = $$LocalCompletionRecordsTableTableManager(
      $_db,
      $_db.localCompletionRecords,
    ).filter((f) => f.occurrenceId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _localCompletionRecordsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$LocalScheduleOccurrencesTableFilterComposer
    extends Composer<_$AppDatabase, $LocalScheduleOccurrencesTable> {
  $$LocalScheduleOccurrencesTableFilterComposer({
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

  ColumnFilters<DateTime> get scheduledDate => $composableBuilder(
    column: $table.scheduledDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get actualStartTime => $composableBuilder(
    column: $table.actualStartTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get actualEndTime => $composableBuilder(
    column: $table.actualEndTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  $$LocalScheduleTemplatesTableFilterComposer get templateId {
    final $$LocalScheduleTemplatesTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.templateId,
          referencedTable: $db.localScheduleTemplates,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$LocalScheduleTemplatesTableFilterComposer(
                $db: $db,
                $table: $db.localScheduleTemplates,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }

  Expression<bool> localCompletionRecordsRefs(
    Expression<bool> Function($$LocalCompletionRecordsTableFilterComposer f) f,
  ) {
    final $$LocalCompletionRecordsTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.localCompletionRecords,
          getReferencedColumn: (t) => t.occurrenceId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$LocalCompletionRecordsTableFilterComposer(
                $db: $db,
                $table: $db.localCompletionRecords,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$LocalScheduleOccurrencesTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalScheduleOccurrencesTable> {
  $$LocalScheduleOccurrencesTableOrderingComposer({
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

  ColumnOrderings<DateTime> get scheduledDate => $composableBuilder(
    column: $table.scheduledDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get actualStartTime => $composableBuilder(
    column: $table.actualStartTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get actualEndTime => $composableBuilder(
    column: $table.actualEndTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  $$LocalScheduleTemplatesTableOrderingComposer get templateId {
    final $$LocalScheduleTemplatesTableOrderingComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.templateId,
          referencedTable: $db.localScheduleTemplates,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$LocalScheduleTemplatesTableOrderingComposer(
                $db: $db,
                $table: $db.localScheduleTemplates,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$LocalScheduleOccurrencesTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalScheduleOccurrencesTable> {
  $$LocalScheduleOccurrencesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get scheduledDate => $composableBuilder(
    column: $table.scheduledDate,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get actualStartTime => $composableBuilder(
    column: $table.actualStartTime,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get actualEndTime => $composableBuilder(
    column: $table.actualEndTime,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  $$LocalScheduleTemplatesTableAnnotationComposer get templateId {
    final $$LocalScheduleTemplatesTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.templateId,
          referencedTable: $db.localScheduleTemplates,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$LocalScheduleTemplatesTableAnnotationComposer(
                $db: $db,
                $table: $db.localScheduleTemplates,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }

  Expression<T> localCompletionRecordsRefs<T extends Object>(
    Expression<T> Function($$LocalCompletionRecordsTableAnnotationComposer a) f,
  ) {
    final $$LocalCompletionRecordsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.localCompletionRecords,
          getReferencedColumn: (t) => t.occurrenceId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$LocalCompletionRecordsTableAnnotationComposer(
                $db: $db,
                $table: $db.localCompletionRecords,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$LocalScheduleOccurrencesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalScheduleOccurrencesTable,
          LocalScheduleOccurrence,
          $$LocalScheduleOccurrencesTableFilterComposer,
          $$LocalScheduleOccurrencesTableOrderingComposer,
          $$LocalScheduleOccurrencesTableAnnotationComposer,
          $$LocalScheduleOccurrencesTableCreateCompanionBuilder,
          $$LocalScheduleOccurrencesTableUpdateCompanionBuilder,
          (LocalScheduleOccurrence, $$LocalScheduleOccurrencesTableReferences),
          LocalScheduleOccurrence,
          PrefetchHooks Function({
            bool templateId,
            bool localCompletionRecordsRefs,
          })
        > {
  $$LocalScheduleOccurrencesTableTableManager(
    _$AppDatabase db,
    $LocalScheduleOccurrencesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalScheduleOccurrencesTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$LocalScheduleOccurrencesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$LocalScheduleOccurrencesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> templateId = const Value.absent(),
                Value<DateTime> scheduledDate = const Value.absent(),
                Value<DateTime?> actualStartTime = const Value.absent(),
                Value<DateTime?> actualEndTime = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalScheduleOccurrencesCompanion(
                id: id,
                templateId: templateId,
                scheduledDate: scheduledDate,
                actualStartTime: actualStartTime,
                actualEndTime: actualEndTime,
                status: status,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String templateId,
                required DateTime scheduledDate,
                Value<DateTime?> actualStartTime = const Value.absent(),
                Value<DateTime?> actualEndTime = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalScheduleOccurrencesCompanion.insert(
                id: id,
                templateId: templateId,
                scheduledDate: scheduledDate,
                actualStartTime: actualStartTime,
                actualEndTime: actualEndTime,
                status: status,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $LocalScheduleOccurrencesTable,
                    LocalScheduleOccurrence
                  >(table),
                  $$LocalScheduleOccurrencesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({templateId = false, localCompletionRecordsRefs = false}) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (localCompletionRecordsRefs) db.localCompletionRecords,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (templateId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.templateId,
                            referencedTable:
                                $$LocalScheduleOccurrencesTableReferences
                                    ._templateIdTable(db),
                            referencedColumn:
                                $$LocalScheduleOccurrencesTableReferences
                                    ._templateIdTable(db)
                                    .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (localCompletionRecordsRefs)
                        await $_getPrefetchedData<
                          LocalScheduleOccurrence,
                          $LocalScheduleOccurrencesTable,
                          LocalCompletionRecord
                        >(
                          currentTable: table,
                          referencedTable:
                              $$LocalScheduleOccurrencesTableReferences
                                  ._localCompletionRecordsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$LocalScheduleOccurrencesTableReferences(
                                db,
                                table,
                                p0,
                              ).localCompletionRecordsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.occurrenceId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$LocalScheduleOccurrencesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalScheduleOccurrencesTable,
      LocalScheduleOccurrence,
      $$LocalScheduleOccurrencesTableFilterComposer,
      $$LocalScheduleOccurrencesTableOrderingComposer,
      $$LocalScheduleOccurrencesTableAnnotationComposer,
      $$LocalScheduleOccurrencesTableCreateCompanionBuilder,
      $$LocalScheduleOccurrencesTableUpdateCompanionBuilder,
      (LocalScheduleOccurrence, $$LocalScheduleOccurrencesTableReferences),
      LocalScheduleOccurrence,
      PrefetchHooks Function({bool templateId, bool localCompletionRecordsRefs})
    >;
typedef $$LocalCompletionRecordsTableCreateCompanionBuilder =
    LocalCompletionRecordsCompanion Function({
      required String id,
      required String occurrenceId,
      required String status,
      Value<bool> isVerifiedBySystem,
      required DateTime recordedAt,
      Value<int> rowid,
    });
typedef $$LocalCompletionRecordsTableUpdateCompanionBuilder =
    LocalCompletionRecordsCompanion Function({
      Value<String> id,
      Value<String> occurrenceId,
      Value<String> status,
      Value<bool> isVerifiedBySystem,
      Value<DateTime> recordedAt,
      Value<int> rowid,
    });

final class $$LocalCompletionRecordsTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $LocalCompletionRecordsTable,
          LocalCompletionRecord
        > {
  $$LocalCompletionRecordsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $LocalScheduleOccurrencesTable _occurrenceIdTable(
    _$AppDatabase db,
  ) => db.localScheduleOccurrences.createAlias(
    'local_completion_records__occurrence_id__local_schedule_occurrences__id',
  );

  $$LocalScheduleOccurrencesTableProcessedTableManager get occurrenceId {
    final $_column = $_itemColumn<String>('occurrence_id')!;

    final manager = $$LocalScheduleOccurrencesTableTableManager(
      $_db,
      $_db.localScheduleOccurrences,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_occurrenceIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$LocalCompletionRecordsTableFilterComposer
    extends Composer<_$AppDatabase, $LocalCompletionRecordsTable> {
  $$LocalCompletionRecordsTableFilterComposer({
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

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isVerifiedBySystem => $composableBuilder(
    column: $table.isVerifiedBySystem,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get recordedAt => $composableBuilder(
    column: $table.recordedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$LocalScheduleOccurrencesTableFilterComposer get occurrenceId {
    final $$LocalScheduleOccurrencesTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.occurrenceId,
          referencedTable: $db.localScheduleOccurrences,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$LocalScheduleOccurrencesTableFilterComposer(
                $db: $db,
                $table: $db.localScheduleOccurrences,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$LocalCompletionRecordsTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalCompletionRecordsTable> {
  $$LocalCompletionRecordsTableOrderingComposer({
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

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isVerifiedBySystem => $composableBuilder(
    column: $table.isVerifiedBySystem,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get recordedAt => $composableBuilder(
    column: $table.recordedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$LocalScheduleOccurrencesTableOrderingComposer get occurrenceId {
    final $$LocalScheduleOccurrencesTableOrderingComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.occurrenceId,
          referencedTable: $db.localScheduleOccurrences,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$LocalScheduleOccurrencesTableOrderingComposer(
                $db: $db,
                $table: $db.localScheduleOccurrences,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$LocalCompletionRecordsTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalCompletionRecordsTable> {
  $$LocalCompletionRecordsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<bool> get isVerifiedBySystem => $composableBuilder(
    column: $table.isVerifiedBySystem,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get recordedAt => $composableBuilder(
    column: $table.recordedAt,
    builder: (column) => column,
  );

  $$LocalScheduleOccurrencesTableAnnotationComposer get occurrenceId {
    final $$LocalScheduleOccurrencesTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.occurrenceId,
          referencedTable: $db.localScheduleOccurrences,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$LocalScheduleOccurrencesTableAnnotationComposer(
                $db: $db,
                $table: $db.localScheduleOccurrences,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$LocalCompletionRecordsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalCompletionRecordsTable,
          LocalCompletionRecord,
          $$LocalCompletionRecordsTableFilterComposer,
          $$LocalCompletionRecordsTableOrderingComposer,
          $$LocalCompletionRecordsTableAnnotationComposer,
          $$LocalCompletionRecordsTableCreateCompanionBuilder,
          $$LocalCompletionRecordsTableUpdateCompanionBuilder,
          (LocalCompletionRecord, $$LocalCompletionRecordsTableReferences),
          LocalCompletionRecord,
          PrefetchHooks Function({bool occurrenceId})
        > {
  $$LocalCompletionRecordsTableTableManager(
    _$AppDatabase db,
    $LocalCompletionRecordsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalCompletionRecordsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$LocalCompletionRecordsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$LocalCompletionRecordsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> occurrenceId = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<bool> isVerifiedBySystem = const Value.absent(),
                Value<DateTime> recordedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalCompletionRecordsCompanion(
                id: id,
                occurrenceId: occurrenceId,
                status: status,
                isVerifiedBySystem: isVerifiedBySystem,
                recordedAt: recordedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String occurrenceId,
                required String status,
                Value<bool> isVerifiedBySystem = const Value.absent(),
                required DateTime recordedAt,
                Value<int> rowid = const Value.absent(),
              }) => LocalCompletionRecordsCompanion.insert(
                id: id,
                occurrenceId: occurrenceId,
                status: status,
                isVerifiedBySystem: isVerifiedBySystem,
                recordedAt: recordedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $LocalCompletionRecordsTable,
                    LocalCompletionRecord
                  >(table),
                  $$LocalCompletionRecordsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({occurrenceId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (occurrenceId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.occurrenceId,
                        referencedTable: $$LocalCompletionRecordsTableReferences
                            ._occurrenceIdTable(db),
                        referencedColumn:
                            $$LocalCompletionRecordsTableReferences
                                ._occurrenceIdTable(db)
                                .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$LocalCompletionRecordsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalCompletionRecordsTable,
      LocalCompletionRecord,
      $$LocalCompletionRecordsTableFilterComposer,
      $$LocalCompletionRecordsTableOrderingComposer,
      $$LocalCompletionRecordsTableAnnotationComposer,
      $$LocalCompletionRecordsTableCreateCompanionBuilder,
      $$LocalCompletionRecordsTableUpdateCompanionBuilder,
      (LocalCompletionRecord, $$LocalCompletionRecordsTableReferences),
      LocalCompletionRecord,
      PrefetchHooks Function({bool occurrenceId})
    >;
typedef $$LocalOverrideRecordsTableCreateCompanionBuilder =
    LocalOverrideRecordsCompanion Function({
      required String id,
      Value<String?> occurrenceId,
      Value<String?> taskId,
      required DateTime createdAt,
      required DateTime expiresAt,
      required String localDayKey,
      Value<String> status,
      Value<bool> isEmergency,
      Value<String> reason,
      Value<int> rowid,
    });
typedef $$LocalOverrideRecordsTableUpdateCompanionBuilder =
    LocalOverrideRecordsCompanion Function({
      Value<String> id,
      Value<String?> occurrenceId,
      Value<String?> taskId,
      Value<DateTime> createdAt,
      Value<DateTime> expiresAt,
      Value<String> localDayKey,
      Value<String> status,
      Value<bool> isEmergency,
      Value<String> reason,
      Value<int> rowid,
    });

class $$LocalOverrideRecordsTableFilterComposer
    extends Composer<_$AppDatabase, $LocalOverrideRecordsTable> {
  $$LocalOverrideRecordsTableFilterComposer({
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

  ColumnFilters<String> get occurrenceId => $composableBuilder(
    column: $table.occurrenceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get taskId => $composableBuilder(
    column: $table.taskId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get expiresAt => $composableBuilder(
    column: $table.expiresAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get localDayKey => $composableBuilder(
    column: $table.localDayKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isEmergency => $composableBuilder(
    column: $table.isEmergency,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get reason => $composableBuilder(
    column: $table.reason,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalOverrideRecordsTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalOverrideRecordsTable> {
  $$LocalOverrideRecordsTableOrderingComposer({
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

  ColumnOrderings<String> get occurrenceId => $composableBuilder(
    column: $table.occurrenceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get taskId => $composableBuilder(
    column: $table.taskId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get expiresAt => $composableBuilder(
    column: $table.expiresAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get localDayKey => $composableBuilder(
    column: $table.localDayKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isEmergency => $composableBuilder(
    column: $table.isEmergency,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get reason => $composableBuilder(
    column: $table.reason,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalOverrideRecordsTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalOverrideRecordsTable> {
  $$LocalOverrideRecordsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get occurrenceId => $composableBuilder(
    column: $table.occurrenceId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get taskId =>
      $composableBuilder(column: $table.taskId, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get expiresAt =>
      $composableBuilder(column: $table.expiresAt, builder: (column) => column);

  GeneratedColumn<String> get localDayKey => $composableBuilder(
    column: $table.localDayKey,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<bool> get isEmergency => $composableBuilder(
    column: $table.isEmergency,
    builder: (column) => column,
  );

  GeneratedColumn<String> get reason =>
      $composableBuilder(column: $table.reason, builder: (column) => column);
}

class $$LocalOverrideRecordsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalOverrideRecordsTable,
          LocalOverrideRecord,
          $$LocalOverrideRecordsTableFilterComposer,
          $$LocalOverrideRecordsTableOrderingComposer,
          $$LocalOverrideRecordsTableAnnotationComposer,
          $$LocalOverrideRecordsTableCreateCompanionBuilder,
          $$LocalOverrideRecordsTableUpdateCompanionBuilder,
          (
            LocalOverrideRecord,
            BaseReferences<
              _$AppDatabase,
              $LocalOverrideRecordsTable,
              LocalOverrideRecord
            >,
          ),
          LocalOverrideRecord,
          PrefetchHooks Function()
        > {
  $$LocalOverrideRecordsTableTableManager(
    _$AppDatabase db,
    $LocalOverrideRecordsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalOverrideRecordsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalOverrideRecordsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$LocalOverrideRecordsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String?> occurrenceId = const Value.absent(),
                Value<String?> taskId = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> expiresAt = const Value.absent(),
                Value<String> localDayKey = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<bool> isEmergency = const Value.absent(),
                Value<String> reason = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalOverrideRecordsCompanion(
                id: id,
                occurrenceId: occurrenceId,
                taskId: taskId,
                createdAt: createdAt,
                expiresAt: expiresAt,
                localDayKey: localDayKey,
                status: status,
                isEmergency: isEmergency,
                reason: reason,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String?> occurrenceId = const Value.absent(),
                Value<String?> taskId = const Value.absent(),
                required DateTime createdAt,
                required DateTime expiresAt,
                required String localDayKey,
                Value<String> status = const Value.absent(),
                Value<bool> isEmergency = const Value.absent(),
                Value<String> reason = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalOverrideRecordsCompanion.insert(
                id: id,
                occurrenceId: occurrenceId,
                taskId: taskId,
                createdAt: createdAt,
                expiresAt: expiresAt,
                localDayKey: localDayKey,
                status: status,
                isEmergency: isEmergency,
                reason: reason,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocalOverrideRecordsTable, LocalOverrideRecord>(
                    table,
                  ),
                  BaseReferences<
                    _$AppDatabase,
                    $LocalOverrideRecordsTable,
                    LocalOverrideRecord
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalOverrideRecordsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalOverrideRecordsTable,
      LocalOverrideRecord,
      $$LocalOverrideRecordsTableFilterComposer,
      $$LocalOverrideRecordsTableOrderingComposer,
      $$LocalOverrideRecordsTableAnnotationComposer,
      $$LocalOverrideRecordsTableCreateCompanionBuilder,
      $$LocalOverrideRecordsTableUpdateCompanionBuilder,
      (
        LocalOverrideRecord,
        BaseReferences<
          _$AppDatabase,
          $LocalOverrideRecordsTable,
          LocalOverrideRecord
        >,
      ),
      LocalOverrideRecord,
      PrefetchHooks Function()
    >;
typedef $$LocalSyncQueueTableCreateCompanionBuilder =
    LocalSyncQueueCompanion Function({
      required String id,
      required String entityId,
      required String entityType,
      required String action,
      Value<int> baseVersion,
      required String payload,
      Value<int> retryCount,
      Value<DateTime?> lastAttemptAt,
      Value<String?> lastError,
      Value<String> status,
      required DateTime createdAt,
      Value<int> rowid,
    });
typedef $$LocalSyncQueueTableUpdateCompanionBuilder =
    LocalSyncQueueCompanion Function({
      Value<String> id,
      Value<String> entityId,
      Value<String> entityType,
      Value<String> action,
      Value<int> baseVersion,
      Value<String> payload,
      Value<int> retryCount,
      Value<DateTime?> lastAttemptAt,
      Value<String?> lastError,
      Value<String> status,
      Value<DateTime> createdAt,
      Value<int> rowid,
    });

class $$LocalSyncQueueTableFilterComposer
    extends Composer<_$AppDatabase, $LocalSyncQueueTable> {
  $$LocalSyncQueueTableFilterComposer({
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

  ColumnFilters<String> get entityId => $composableBuilder(
    column: $table.entityId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entityType => $composableBuilder(
    column: $table.entityType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get action => $composableBuilder(
    column: $table.action,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get baseVersion => $composableBuilder(
    column: $table.baseVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get retryCount => $composableBuilder(
    column: $table.retryCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get lastAttemptAt => $composableBuilder(
    column: $table.lastAttemptAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastError => $composableBuilder(
    column: $table.lastError,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalSyncQueueTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalSyncQueueTable> {
  $$LocalSyncQueueTableOrderingComposer({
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

  ColumnOrderings<String> get entityId => $composableBuilder(
    column: $table.entityId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entityType => $composableBuilder(
    column: $table.entityType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get action => $composableBuilder(
    column: $table.action,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get baseVersion => $composableBuilder(
    column: $table.baseVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get retryCount => $composableBuilder(
    column: $table.retryCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get lastAttemptAt => $composableBuilder(
    column: $table.lastAttemptAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastError => $composableBuilder(
    column: $table.lastError,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalSyncQueueTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalSyncQueueTable> {
  $$LocalSyncQueueTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get entityId =>
      $composableBuilder(column: $table.entityId, builder: (column) => column);

  GeneratedColumn<String> get entityType => $composableBuilder(
    column: $table.entityType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get action =>
      $composableBuilder(column: $table.action, builder: (column) => column);

  GeneratedColumn<int> get baseVersion => $composableBuilder(
    column: $table.baseVersion,
    builder: (column) => column,
  );

  GeneratedColumn<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => column);

  GeneratedColumn<int> get retryCount => $composableBuilder(
    column: $table.retryCount,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get lastAttemptAt => $composableBuilder(
    column: $table.lastAttemptAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lastError =>
      $composableBuilder(column: $table.lastError, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$LocalSyncQueueTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalSyncQueueTable,
          LocalSyncQueueData,
          $$LocalSyncQueueTableFilterComposer,
          $$LocalSyncQueueTableOrderingComposer,
          $$LocalSyncQueueTableAnnotationComposer,
          $$LocalSyncQueueTableCreateCompanionBuilder,
          $$LocalSyncQueueTableUpdateCompanionBuilder,
          (
            LocalSyncQueueData,
            BaseReferences<
              _$AppDatabase,
              $LocalSyncQueueTable,
              LocalSyncQueueData
            >,
          ),
          LocalSyncQueueData,
          PrefetchHooks Function()
        > {
  $$LocalSyncQueueTableTableManager(
    _$AppDatabase db,
    $LocalSyncQueueTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalSyncQueueTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalSyncQueueTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalSyncQueueTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> entityId = const Value.absent(),
                Value<String> entityType = const Value.absent(),
                Value<String> action = const Value.absent(),
                Value<int> baseVersion = const Value.absent(),
                Value<String> payload = const Value.absent(),
                Value<int> retryCount = const Value.absent(),
                Value<DateTime?> lastAttemptAt = const Value.absent(),
                Value<String?> lastError = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalSyncQueueCompanion(
                id: id,
                entityId: entityId,
                entityType: entityType,
                action: action,
                baseVersion: baseVersion,
                payload: payload,
                retryCount: retryCount,
                lastAttemptAt: lastAttemptAt,
                lastError: lastError,
                status: status,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String entityId,
                required String entityType,
                required String action,
                Value<int> baseVersion = const Value.absent(),
                required String payload,
                Value<int> retryCount = const Value.absent(),
                Value<DateTime?> lastAttemptAt = const Value.absent(),
                Value<String?> lastError = const Value.absent(),
                Value<String> status = const Value.absent(),
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => LocalSyncQueueCompanion.insert(
                id: id,
                entityId: entityId,
                entityType: entityType,
                action: action,
                baseVersion: baseVersion,
                payload: payload,
                retryCount: retryCount,
                lastAttemptAt: lastAttemptAt,
                lastError: lastError,
                status: status,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocalSyncQueueTable, LocalSyncQueueData>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $LocalSyncQueueTable,
                    LocalSyncQueueData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalSyncQueueTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalSyncQueueTable,
      LocalSyncQueueData,
      $$LocalSyncQueueTableFilterComposer,
      $$LocalSyncQueueTableOrderingComposer,
      $$LocalSyncQueueTableAnnotationComposer,
      $$LocalSyncQueueTableCreateCompanionBuilder,
      $$LocalSyncQueueTableUpdateCompanionBuilder,
      (
        LocalSyncQueueData,
        BaseReferences<_$AppDatabase, $LocalSyncQueueTable, LocalSyncQueueData>,
      ),
      LocalSyncQueueData,
      PrefetchHooks Function()
    >;
typedef $$LocalRestrictionEventsTableCreateCompanionBuilder =
    LocalRestrictionEventsCompanion Function({
      required String id,
      Value<String?> taskId,
      Value<String?> occurrenceId,
      required String eventType,
      required String outcome,
      required String reason,
      Value<int> restrictedCount,
      Value<String?> localDayKey,
      required DateTime occurredAt,
      Value<bool> synced,
      Value<int> rowid,
    });
typedef $$LocalRestrictionEventsTableUpdateCompanionBuilder =
    LocalRestrictionEventsCompanion Function({
      Value<String> id,
      Value<String?> taskId,
      Value<String?> occurrenceId,
      Value<String> eventType,
      Value<String> outcome,
      Value<String> reason,
      Value<int> restrictedCount,
      Value<String?> localDayKey,
      Value<DateTime> occurredAt,
      Value<bool> synced,
      Value<int> rowid,
    });

class $$LocalRestrictionEventsTableFilterComposer
    extends Composer<_$AppDatabase, $LocalRestrictionEventsTable> {
  $$LocalRestrictionEventsTableFilterComposer({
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

  ColumnFilters<String> get taskId => $composableBuilder(
    column: $table.taskId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get occurrenceId => $composableBuilder(
    column: $table.occurrenceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get eventType => $composableBuilder(
    column: $table.eventType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get outcome => $composableBuilder(
    column: $table.outcome,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get reason => $composableBuilder(
    column: $table.reason,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get restrictedCount => $composableBuilder(
    column: $table.restrictedCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get localDayKey => $composableBuilder(
    column: $table.localDayKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get synced => $composableBuilder(
    column: $table.synced,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalRestrictionEventsTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalRestrictionEventsTable> {
  $$LocalRestrictionEventsTableOrderingComposer({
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

  ColumnOrderings<String> get taskId => $composableBuilder(
    column: $table.taskId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get occurrenceId => $composableBuilder(
    column: $table.occurrenceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get eventType => $composableBuilder(
    column: $table.eventType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get outcome => $composableBuilder(
    column: $table.outcome,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get reason => $composableBuilder(
    column: $table.reason,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get restrictedCount => $composableBuilder(
    column: $table.restrictedCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get localDayKey => $composableBuilder(
    column: $table.localDayKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get synced => $composableBuilder(
    column: $table.synced,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalRestrictionEventsTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalRestrictionEventsTable> {
  $$LocalRestrictionEventsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get taskId =>
      $composableBuilder(column: $table.taskId, builder: (column) => column);

  GeneratedColumn<String> get occurrenceId => $composableBuilder(
    column: $table.occurrenceId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get eventType =>
      $composableBuilder(column: $table.eventType, builder: (column) => column);

  GeneratedColumn<String> get outcome =>
      $composableBuilder(column: $table.outcome, builder: (column) => column);

  GeneratedColumn<String> get reason =>
      $composableBuilder(column: $table.reason, builder: (column) => column);

  GeneratedColumn<int> get restrictedCount => $composableBuilder(
    column: $table.restrictedCount,
    builder: (column) => column,
  );

  GeneratedColumn<String> get localDayKey => $composableBuilder(
    column: $table.localDayKey,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get synced =>
      $composableBuilder(column: $table.synced, builder: (column) => column);
}

class $$LocalRestrictionEventsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalRestrictionEventsTable,
          LocalRestrictionEvent,
          $$LocalRestrictionEventsTableFilterComposer,
          $$LocalRestrictionEventsTableOrderingComposer,
          $$LocalRestrictionEventsTableAnnotationComposer,
          $$LocalRestrictionEventsTableCreateCompanionBuilder,
          $$LocalRestrictionEventsTableUpdateCompanionBuilder,
          (
            LocalRestrictionEvent,
            BaseReferences<
              _$AppDatabase,
              $LocalRestrictionEventsTable,
              LocalRestrictionEvent
            >,
          ),
          LocalRestrictionEvent,
          PrefetchHooks Function()
        > {
  $$LocalRestrictionEventsTableTableManager(
    _$AppDatabase db,
    $LocalRestrictionEventsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalRestrictionEventsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$LocalRestrictionEventsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$LocalRestrictionEventsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String?> taskId = const Value.absent(),
                Value<String?> occurrenceId = const Value.absent(),
                Value<String> eventType = const Value.absent(),
                Value<String> outcome = const Value.absent(),
                Value<String> reason = const Value.absent(),
                Value<int> restrictedCount = const Value.absent(),
                Value<String?> localDayKey = const Value.absent(),
                Value<DateTime> occurredAt = const Value.absent(),
                Value<bool> synced = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalRestrictionEventsCompanion(
                id: id,
                taskId: taskId,
                occurrenceId: occurrenceId,
                eventType: eventType,
                outcome: outcome,
                reason: reason,
                restrictedCount: restrictedCount,
                localDayKey: localDayKey,
                occurredAt: occurredAt,
                synced: synced,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String?> taskId = const Value.absent(),
                Value<String?> occurrenceId = const Value.absent(),
                required String eventType,
                required String outcome,
                required String reason,
                Value<int> restrictedCount = const Value.absent(),
                Value<String?> localDayKey = const Value.absent(),
                required DateTime occurredAt,
                Value<bool> synced = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalRestrictionEventsCompanion.insert(
                id: id,
                taskId: taskId,
                occurrenceId: occurrenceId,
                eventType: eventType,
                outcome: outcome,
                reason: reason,
                restrictedCount: restrictedCount,
                localDayKey: localDayKey,
                occurredAt: occurredAt,
                synced: synced,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $LocalRestrictionEventsTable,
                    LocalRestrictionEvent
                  >(table),
                  BaseReferences<
                    _$AppDatabase,
                    $LocalRestrictionEventsTable,
                    LocalRestrictionEvent
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalRestrictionEventsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalRestrictionEventsTable,
      LocalRestrictionEvent,
      $$LocalRestrictionEventsTableFilterComposer,
      $$LocalRestrictionEventsTableOrderingComposer,
      $$LocalRestrictionEventsTableAnnotationComposer,
      $$LocalRestrictionEventsTableCreateCompanionBuilder,
      $$LocalRestrictionEventsTableUpdateCompanionBuilder,
      (
        LocalRestrictionEvent,
        BaseReferences<
          _$AppDatabase,
          $LocalRestrictionEventsTable,
          LocalRestrictionEvent
        >,
      ),
      LocalRestrictionEvent,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$AppPreferencesTableTableManager get appPreferences =>
      $$AppPreferencesTableTableManager(_db, _db.appPreferences);
  $$LocalDailySchedulesTableTableManager get localDailySchedules =>
      $$LocalDailySchedulesTableTableManager(_db, _db.localDailySchedules);
  $$LocalScheduleTemplatesTableTableManager get localScheduleTemplates =>
      $$LocalScheduleTemplatesTableTableManager(
        _db,
        _db.localScheduleTemplates,
      );
  $$LocalTasksTableTableManager get localTasks =>
      $$LocalTasksTableTableManager(_db, _db.localTasks);
  $$LocalOverridesTableTableManager get localOverrides =>
      $$LocalOverridesTableTableManager(_db, _db.localOverrides);
  $$LocalScheduleOccurrencesTableTableManager get localScheduleOccurrences =>
      $$LocalScheduleOccurrencesTableTableManager(
        _db,
        _db.localScheduleOccurrences,
      );
  $$LocalCompletionRecordsTableTableManager get localCompletionRecords =>
      $$LocalCompletionRecordsTableTableManager(
        _db,
        _db.localCompletionRecords,
      );
  $$LocalOverrideRecordsTableTableManager get localOverrideRecords =>
      $$LocalOverrideRecordsTableTableManager(_db, _db.localOverrideRecords);
  $$LocalSyncQueueTableTableManager get localSyncQueue =>
      $$LocalSyncQueueTableTableManager(_db, _db.localSyncQueue);
  $$LocalRestrictionEventsTableTableManager get localRestrictionEvents =>
      $$LocalRestrictionEventsTableTableManager(
        _db,
        _db.localRestrictionEvents,
      );
}
