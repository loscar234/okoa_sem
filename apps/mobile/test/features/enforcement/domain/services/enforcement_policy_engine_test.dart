import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/enforcement/domain/entities/enforcement_policy_result.dart';
import 'package:mobile/features/enforcement/domain/entities/enforcement_status.dart';
import 'package:mobile/features/enforcement/domain/services/enforcement_policy_engine.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_occurrence_entity.dart';
import 'package:mobile/features/tasks/domain/entities/task_entity.dart';

void main() {
  group('EnforcementPolicyEngine Tests', () {
    final now = DateTime.utc(2026, 10, 19, 10, 0);

    ScheduleOccurrenceEntity createOccurrence({
      required String id,
      required String templateId,
      String status = 'pending',
    }) {
      return ScheduleOccurrenceEntity(
        id: id,
        templateId: templateId,
        scheduledDate: DateTime.utc(2026, 10, 19),
        actualStartTime: DateTime.utc(2026, 10, 19, 9, 0),
        actualEndTime: DateTime.utc(2026, 10, 19, 11, 0),
        status: status,
      );
    }

    TaskEntity createTask({
      required String id,
      required String title,
      TaskType taskType = TaskType.application,
      List<String> restrictedApps = const [],
      List<String> permittedApps = const [],
      bool isArchived = false,
    }) {
      return TaskEntity(
        id: id,
        title: title,
        description: 'Test Description',
        taskType: taskType,
        restrictedApps: restrictedApps,
        permittedApps: permittedApps,
        isArchived: isArchived,
        createdAt: now,
        updatedAt: now,
      );
    }

    test(
      'a) returns idle with empty sets when active occurrences list is empty',
      () {
        final result = EnforcementPolicyEngine.evaluate(
          activeOccurrences: [],
          relatedTasks: [
            createTask(
              id: 'task-1',
              title: 'Study',
              restrictedApps: ['com.android.chrome'],
            ),
          ],
        );

        expect(result.status, equals(EnforcementStatus.idle));
        expect(result.restrictedApps, isEmpty);
        expect(result.permittedApps, isEmpty);
        expect(result.hasRestrictions, isFalse);
      },
    );

    test(
      'returns idle when active occurrences only contain cancelled sessions',
      () {
        final result = EnforcementPolicyEngine.evaluate(
          activeOccurrences: [
            createOccurrence(
              id: 'occ-1',
              templateId: 'tpl-1',
              status: 'cancelled',
            ),
          ],
          relatedTasks: [
            createTask(
              id: 'task-1',
              title: 'Study',
              restrictedApps: ['com.android.chrome'],
            ),
          ],
        );

        expect(result.status, equals(EnforcementStatus.idle));
        expect(result.restrictedApps, isEmpty);
        expect(result.permittedApps, isEmpty);
      },
    );

    test('b) returns active and exact restricted and permitted sets for single application task', () {
      final occurrence = createOccurrence(id: 'occ-1', templateId: 'tpl-1');
      final task = createTask(
        id: 'task-1',
        title: 'Deep Study',
        taskType: TaskType.application,
        restrictedApps: ['com.instagram.android', 'com.zhiliaoapp.musically'],
        permittedApps: ['com.google.android.apps.docs'],
      );

      final result = EnforcementPolicyEngine.evaluate(
        activeOccurrences: [occurrence],
        relatedTasks: [task],
      );

      expect(result.status, equals(EnforcementStatus.active));
      expect(
        result.restrictedApps,
        equals({'com.instagram.android', 'com.zhiliaoapp.musically'}),
      );
      expect(result.permittedApps, equals({'com.google.android.apps.docs'}));
      expect(result.hasRestrictions, isTrue);
      expect(result.isPackageRestricted('com.instagram.android'), isTrue);
      expect(result.isPackagePermitted('com.google.android.apps.docs'), isTrue);
      expect(result.isPackageRestricted('com.unknown.app'), isFalse);
    });

    test('c) Overlap Rule: Task A restricts Chrome; Task B permits Chrome -> Chrome MUST be restricted and removed from permitted', () {
      final occ1 = createOccurrence(id: 'occ-1', templateId: 'tpl-1');
      final occ2 = createOccurrence(id: 'occ-2', templateId: 'tpl-2');

      final taskA = createTask(
        id: 'task-A',
        title: 'Writing Session',
        taskType: TaskType.application,
        restrictedApps: ['com.android.chrome', 'com.twitter.android'],
        permittedApps: ['us.zoom.videomeetings'],
      );

      final taskB = createTask(
        id: 'task-B',
        title: 'Research Session',
        taskType: TaskType.application,
        restrictedApps: ['com.facebook.katana'],
        permittedApps: ['com.android.chrome', 'com.slack'],
      );

      final result = EnforcementPolicyEngine.evaluate(
        activeOccurrences: [occ1, occ2],
        relatedTasks: [taskA, taskB],
      );

      expect(result.status, equals(EnforcementStatus.active));

      // Union of restricted apps
      expect(
        result.restrictedApps,
        equals({
          'com.android.chrome',
          'com.twitter.android',
          'com.facebook.katana',
        }),
      );

      // Permitted apps MUST NOT contain com.android.chrome because it was restricted by Task A
      expect(
        result.permittedApps,
        equals({'us.zoom.videomeetings', 'com.slack'}),
      );
      expect(result.isPackageRestricted('com.android.chrome'), isTrue);
      expect(result.isPackagePermitted('com.android.chrome'), isFalse);
      expect(result.isPackagePermitted('us.zoom.videomeetings'), isTrue);
      expect(result.isPackagePermitted('com.slack'), isTrue);
    });

    test(
      'd) ignores time-only and movement tasks without restricted apps, but strictly enforces time tasks with restricted apps',
      () {
        final occ = createOccurrence(id: 'occ-1', templateId: 'tpl-1');
        final timeTaskNoApps = createTask(
          id: 'task-time-plain',
          title: 'Time Only Task',
          taskType: TaskType.time,
          restrictedApps: const [],
        );
        final movementTaskNoApps = createTask(
          id: 'task-movement-plain',
          title: 'Plain Movement Task',
          taskType: TaskType.movement,
          restrictedApps: const [],
        );

        final idleResult = EnforcementPolicyEngine.evaluate(
          activeOccurrences: [occ],
          relatedTasks: [timeTaskNoApps, movementTaskNoApps],
        );

        expect(idleResult.status, equals(EnforcementStatus.idle));
        expect(idleResult.restrictedApps, isEmpty);
        expect(idleResult.permittedApps, isEmpty);

        final timeTaskWithApps = createTask(
          id: 'task-time-apps',
          title: 'Timed Focus With App Block',
          taskType: TaskType.time,
          restrictedApps: const ['com.android.chrome'],
        );

        final activeResult = EnforcementPolicyEngine.evaluate(
          activeOccurrences: [occ],
          relatedTasks: [timeTaskWithApps],
          isMovementUnlockActive: true,
        );

        expect(activeResult.status, equals(EnforcementStatus.active));
        expect(activeResult.restrictedApps, equals({'com.android.chrome'}));
      },
    );

    test('evaluates movement tasks with restricted apps and applies movement unlock lease precedence', () {
      final occStrict = createOccurrence(
        id: 'occ-strict',
        templateId: 'tpl-strict',
      );
      final occMove1 = createOccurrence(
        id: 'occ-move-1',
        templateId: 'tpl-move-1',
      );
      final occMove2 = createOccurrence(
        id: 'occ-move-2',
        templateId: 'tpl-move-2',
      );

      final strictTask = TaskEntity(
        id: 'task-strict',
        templateId: 'tpl-strict',
        title: 'Exam Prep',
        description: 'Strict block',
        taskType: TaskType.application,
        restrictedApps: const ['com.instagram.android'],
        createdAt: now,
        updatedAt: now,
      );
      final movementTask1 = TaskEntity(
        id: 'task-move-1',
        templateId: 'tpl-move-1',
        title: 'Walk 1',
        description: 'Walk to unlock YouTube',
        taskType: TaskType.movement,
        restrictedApps: const ['com.youtube.android'],
        targetSteps: 1000,
        createdAt: now,
        updatedAt: now,
      );
      final movementTask2 = TaskEntity(
        id: 'task-move-2',
        templateId: 'tpl-move-2',
        title: 'Walk 2',
        description: 'Walk to unlock TikTok',
        taskType: TaskType.movement,
        restrictedApps: const ['com.tiktok'],
        targetSteps: 2000,
        createdAt: now,
        updatedAt: now,
      );

      // Verify entity classification helpers
      expect(strictTask.hasAppRestrictions, isTrue);
      expect(strictTask.isMovementGatedRestriction, isFalse);
      expect(movementTask1.hasMovementRequirement, isTrue);
      expect(movementTask1.isMovementGatedRestriction, isTrue);

      // 1. Stationary -> both R_strict and R_move restricted
      final stationaryResult = EnforcementPolicyEngine.evaluate(
        activeOccurrences: [occStrict, occMove1, occMove2],
        relatedTasks: [strictTask, movementTask1, movementTask2],
        isMovementUnlockActive: false,
      );
      expect(
        stationaryResult.restrictedApps,
        equals({'com.instagram.android', 'com.youtube.android', 'com.tiktok'}),
      );

      // 2. Moving -> R_move unlocked, R_strict ALWAYS enforced
      final movingResult = EnforcementPolicyEngine.evaluate(
        activeOccurrences: [occStrict, occMove1, occMove2],
        relatedTasks: [strictTask, movementTask1, movementTask2],
        isMovementUnlockActive: true,
      );
      expect(movingResult.restrictedApps, equals({'com.instagram.android'}));

      // 3. Occ-move-1 completed independently while occ-move-2 still incomplete & user stationary
      final partialCompletionResult = EnforcementPolicyEngine.evaluate(
        activeOccurrences: [occStrict, occMove1, occMove2],
        relatedTasks: [strictTask, movementTask1, movementTask2],
        isMovementUnlockActive: false,
        completedMovementOccurrenceIds: const {'occ-move-1'},
      );
      expect(
        partialCompletionResult.restrictedApps,
        equals({'com.instagram.android', 'com.tiktok'}),
      );
    });

    test('ignores archived application tasks during active evaluation', () {
      final occ = createOccurrence(id: 'occ-1', templateId: 'tpl-1');
      final archivedTask = createTask(
        id: 'task-archived',
        title: 'Archived Task',
        taskType: TaskType.application,
        restrictedApps: ['com.android.chrome'],
        isArchived: true,
      );

      final result = EnforcementPolicyEngine.evaluate(
        activeOccurrences: [occ],
        relatedTasks: [archivedTask],
      );

      expect(result.status, equals(EnforcementStatus.idle));
      expect(result.restrictedApps, isEmpty);
    });

    test('trims whitespace and ignores empty package names', () {
      final occ = createOccurrence(id: 'occ-1', templateId: 'tpl-1');
      final task = createTask(
        id: 'task-1',
        title: 'Task With Dirty Input',
        taskType: TaskType.application,
        restrictedApps: ['  com.android.chrome  ', '', '   '],
        permittedApps: ['  com.slack  ', ''],
      );

      final result = EnforcementPolicyEngine.evaluate(
        activeOccurrences: [occ],
        relatedTasks: [task],
      );

      expect(result.restrictedApps, equals({'com.android.chrome'}));
      expect(result.permittedApps, equals({'com.slack'}));
    });

    test('EnforcementPolicyResult equality, hashCode, and toString', () {
      const res1 = EnforcementPolicyResult(
        status: EnforcementStatus.active,
        restrictedApps: {'com.app1'},
        permittedApps: {'com.app2'},
      );
      const res2 = EnforcementPolicyResult(
        status: EnforcementStatus.active,
        restrictedApps: {'com.app1'},
        permittedApps: {'com.app2'},
      );
      const res3 = EnforcementPolicyResult(
        status: EnforcementStatus.idle,
        restrictedApps: {},
        permittedApps: {},
      );

      expect(res1, equals(res2));
      expect(res1.hashCode, equals(res2.hashCode));
      expect(res1 == res3, isFalse);
      expect(res1.toString(), contains('EnforcementPolicyResult'));
    });
  });
}
