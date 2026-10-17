import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/enforcement/domain/entities/enforcement_state_entity.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_occurrence_entity.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_template_entity.dart';
import 'package:mobile/features/tasks/domain/entities/completion_record_entity.dart';
import 'package:mobile/features/tasks/domain/entities/task_entity.dart';

void main() {
  group('Domain Entities Serialization & UTC Preservation Tests', () {
    test('TaskEntity: correctly serializes toMap, fromMap, and preserves UTC timestamps', () {
      final nowUtc = DateTime.utc(2026, 10, 18, 14, 30, 0);
      final task = TaskEntity(
        id: 'task-uuid-1234',
        title: 'Study Operating Systems',
        description: 'Prepare notes on virtual memory and pagetables',
        taskType: TaskType.application,
        isArchived: false,
        createdAt: nowUtc,
        updatedAt: nowUtc,
      );

      final map = task.toMap();
      expect(map['id'], equals('task-uuid-1234'));
      expect(map['taskType'], equals('application'));
      expect(map['createdAt'], equals('2026-10-18T14:30:00.000Z'));
      expect(map['updatedAt'], equals('2026-10-18T14:30:00.000Z'));

      final restored = TaskEntity.fromMap(map);
      expect(restored, equals(task));
      expect(restored.createdAt.isUtc, isTrue);
      expect(restored.updatedAt.isUtc, isTrue);
      expect(restored.createdAt, equals(nowUtc));

      // Test with non-UTC input converted to UTC
      final localTime = DateTime(2026, 10, 18, 10, 0, 0); // Local time
      final taskWithLocal = task.copyWith(createdAt: localTime);
      final mapWithLocal = taskWithLocal.toMap();
      final restoredFromLocal = TaskEntity.fromMap(mapWithLocal);
      expect(restoredFromLocal.createdAt.isUtc, isTrue);
      expect(restoredFromLocal.createdAt, equals(localTime.toUtc()));
    });

    test('ScheduleTemplateEntity: correctly serializes toMap, fromMap, and preserves recurrence & timezonePolicy', () {
      const template = ScheduleTemplateEntity(
        id: 'template-uuid-5678',
        taskId: 'task-uuid-1234',
        startTime: '08:00',
        endTime: '10:00',
        recurrenceRules: [1, 2, 3, 4, 5],
        timezonePolicy: 'Africa/Nairobi',
      );

      final map = template.toMap();
      expect(map['id'], equals('template-uuid-5678'));
      expect(map['taskId'], equals('task-uuid-1234'));
      expect(map['startTime'], equals('08:00'));
      expect(map['endTime'], equals('10:00'));
      expect(map['recurrenceRules'], equals([1, 2, 3, 4, 5]));
      expect(map['timezonePolicy'], equals('Africa/Nairobi'));

      final restored = ScheduleTemplateEntity.fromMap(map);
      expect(restored, equals(template));
      expect(restored.recurrenceRules, equals([1, 2, 3, 4, 5]));
      expect(restored.timezonePolicy, equals('Africa/Nairobi'));
    });

    test('ScheduleOccurrenceEntity: correctly serializes toMap, fromMap, and preserves UTC timestamps', () {
      final scheduledDate = DateTime.utc(2026, 10, 19, 0, 0, 0);
      final actualStart = DateTime.utc(2026, 10, 19, 8, 2, 15);
      final actualEnd = DateTime.utc(2026, 10, 19, 10, 0, 4);

      final occurrence = ScheduleOccurrenceEntity(
        id: 'occurrence-uuid-9999',
        templateId: 'template-uuid-5678',
        scheduledDate: scheduledDate,
        actualStartTime: actualStart,
        actualEndTime: actualEnd,
      );

      final map = occurrence.toMap();
      expect(map['id'], equals('occurrence-uuid-9999'));
      expect(map['templateId'], equals('template-uuid-5678'));
      expect(map['scheduledDate'], equals('2026-10-19T00:00:00.000Z'));
      expect(map['actualStartTime'], equals('2026-10-19T08:02:15.000Z'));
      expect(map['actualEndTime'], equals('2026-10-19T10:00:04.000Z'));

      final restored = ScheduleOccurrenceEntity.fromMap(map);
      expect(restored, equals(occurrence));
      expect(restored.scheduledDate.isUtc, isTrue);
      expect(restored.actualStartTime?.isUtc, isTrue);
      expect(restored.actualEndTime?.isUtc, isTrue);

      // Test with nullable timestamps
      final pendingOccurrence = ScheduleOccurrenceEntity(
        id: 'occurrence-pending-1',
        templateId: 'template-uuid-5678',
        scheduledDate: scheduledDate,
      );
      final pendingMap = pendingOccurrence.toMap();
      expect(pendingMap['actualStartTime'], isNull);
      expect(pendingMap['actualEndTime'], isNull);

      final restoredPending = ScheduleOccurrenceEntity.fromMap(pendingMap);
      expect(restoredPending.actualStartTime, isNull);
      expect(restoredPending.actualEndTime, isNull);
      expect(restoredPending, equals(pendingOccurrence));
    });

    test('CompletionRecordEntity: correctly serializes toMap, fromMap, verification flag, and UTC timestamps', () {
      final recordedAt = DateTime.utc(2026, 10, 19, 10, 1, 0);
      final record = CompletionRecordEntity(
        id: 'completion-uuid-7777',
        occurrenceId: 'occurrence-uuid-9999',
        status: CompletionStatus.completed,
        isVerifiedBySystem: true,
        recordedAt: recordedAt,
      );

      final map = record.toMap();
      expect(map['id'], equals('completion-uuid-7777'));
      expect(map['occurrenceId'], equals('occurrence-uuid-9999'));
      expect(map['status'], equals('completed'));
      expect(map['isVerifiedBySystem'], isTrue);
      expect(map['recordedAt'], equals('2026-10-19T10:01:00.000Z'));

      final restored = CompletionRecordEntity.fromMap(map);
      expect(restored, equals(record));
      expect(restored.isVerifiedBySystem, isTrue);
      expect(restored.status, equals(CompletionStatus.completed));
      expect(restored.recordedAt.isUtc, isTrue);
      expect(restored.recordedAt, equals(recordedAt));

      // Test enum fallback for unknown status
      final mapWithUnknownStatus = {
        'id': 'test-id',
        'occurrenceId': 'occ-id',
        'status': 'unknown_status',
        'isVerifiedBySystem': false,
        'recordedAt': recordedAt.toIso8601String(),
      };
      final restoredFallback = CompletionRecordEntity.fromMap(
        mapWithUnknownStatus,
      );
      expect(restoredFallback.status, equals(CompletionStatus.missed));
    });

    test('EnforcementStateEntity: correctly serializes toMap, fromMap, and preserves UTC timestamps', () {
      final lastTransition = DateTime.utc(2026, 10, 19, 8, 0, 0);
      final enforcementState = EnforcementStateEntity(
        activeOccurrenceId: 'occurrence-uuid-9999',
        intendedMode: EnforcementMode.strict,
        currentState: EnforcementMode.strict,
        lastTransitionTimestamp: lastTransition,
      );

      final map = enforcementState.toMap();
      expect(map['activeOccurrenceId'], equals('occurrence-uuid-9999'));
      expect(map['intendedMode'], equals('strict'));
      expect(map['currentState'], equals('strict'));
      expect(
        map['lastTransitionTimestamp'],
        equals('2026-10-19T08:00:00.000Z'),
      );

      final restored = EnforcementStateEntity.fromMap(map);
      expect(restored, equals(enforcementState));
      expect(restored.lastTransitionTimestamp.isUtc, isTrue);
      expect(restored.lastTransitionTimestamp, equals(lastTransition));

      // Test idle / null activeOccurrenceId
      final idleState = EnforcementStateEntity(
        activeOccurrenceId: null,
        intendedMode: EnforcementMode.idle,
        currentState: EnforcementMode.idle,
        lastTransitionTimestamp: lastTransition,
      );
      final idleMap = idleState.toMap();
      expect(idleMap['activeOccurrenceId'], isNull);
      expect(idleMap['currentState'], equals('idle'));

      final restoredIdle = EnforcementStateEntity.fromMap(idleMap);
      expect(restoredIdle.activeOccurrenceId, isNull);
      expect(restoredIdle.currentState, equals(EnforcementMode.idle));
      expect(restoredIdle, equals(idleState));
    });
  });
}
