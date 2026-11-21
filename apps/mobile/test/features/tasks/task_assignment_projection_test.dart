import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_template_entity.dart';
import 'package:mobile/features/tasks/domain/entities/task_entity.dart';
import 'package:mobile/features/tasks/presentation/controllers/task_assignment_projection.dart';

void main() {
  const primary = ScheduleTemplateEntity(
    id: 'primary',
    name: 'Schedule #1',
    dateKey: '2026-11-05',
    startTime: '07:00',
    endTime: '22:00',
    recurrenceRules: [],
    timezonePolicy: 'UTC',
  );
  const legacy = ScheduleTemplateEntity(
    id: 'legacy',
    name: 'Legacy schedule',
    taskId: 'legacy-task',
    startTime: '07:00',
    endTime: '22:00',
    recurrenceRules: [],
    timezonePolicy: 'UTC',
  );

  TaskEntity task(String id, {String? templateId, String? dateKey}) {
    return TaskEntity(
      id: id,
      templateId: templateId,
      dateKey: dateKey,
      title: id,
      description: '',
      taskType: TaskType.time,
      createdAt: DateTime.utc(2026, 11, 5),
      updatedAt: DateTime.utc(2026, 11, 5),
    );
  }

  test('resolves templateId before dateKey and legacy task links', () {
    final projection = TaskAssignmentProjection.build(
      allTemplates: [primary, legacy],
      allTasks: [
        task('explicit', templateId: 'primary', dateKey: 'other-date'),
        task('date', dateKey: '2026-11-05'),
        task('legacy-task'),
        task('unassigned'),
      ],
    );

    expect(projection.tasksByTemplateId['primary']!.map((task) => task.id), [
      'explicit',
      'date',
    ]);
    expect(projection.tasksByTemplateId['legacy']!.single.id, 'legacy-task');
    expect(projection.assignedTaskIds, {'explicit', 'date', 'legacy-task'});
  });

  test('preserves first-match behavior for duplicate legacy task links', () {
    const firstLegacy = ScheduleTemplateEntity(
      id: 'first-legacy',
      name: 'First legacy schedule',
      taskId: 'duplicate-legacy-task',
      startTime: '07:00',
      endTime: '22:00',
      recurrenceRules: [],
      timezonePolicy: 'UTC',
    );
    const secondLegacy = ScheduleTemplateEntity(
      id: 'second-legacy',
      name: 'Second legacy schedule',
      taskId: 'duplicate-legacy-task',
      startTime: '07:00',
      endTime: '22:00',
      recurrenceRules: [],
      timezonePolicy: 'UTC',
    );

    final projection = TaskAssignmentProjection.build(
      allTemplates: [firstLegacy, secondLegacy],
      allTasks: [task('duplicate-legacy-task')],
    );

    expect(
      projection.tasksByTemplateId['first-legacy']!.single.id,
      'duplicate-legacy-task',
    );
    expect(projection.tasksByTemplateId.containsKey('second-legacy'), isFalse);
  });

  test('deduplicates date folders using the existing title preference', () {
    const duplicate = ScheduleTemplateEntity(
      id: 'duplicate',
      name: 'Other title',
      dateKey: '2026-11-05',
      startTime: '07:00',
      endTime: '22:00',
      recurrenceRules: [],
      timezonePolicy: 'UTC',
    );

    final projection = TaskAssignmentProjection.build(
      allTemplates: [duplicate, primary],
      allTasks: [task('date', dateKey: '2026-11-05')],
    );

    expect(projection.unifiedTemplates.map((template) => template.id), [
      'primary',
    ]);
    expect(projection.tasksByTemplateId['primary']!.single.id, 'date');
  });

  test('prefers a later duplicate-date template with an empty taskId', () {
    const linked = ScheduleTemplateEntity(
      id: 'linked',
      name: 'Linked schedule',
      dateKey: '2026-11-05',
      taskId: 'legacy-task',
      startTime: '07:00',
      endTime: '22:00',
      recurrenceRules: [],
      timezonePolicy: 'UTC',
    );
    const unlinked = ScheduleTemplateEntity(
      id: 'unlinked',
      name: 'Another schedule',
      dateKey: '2026-11-05',
      startTime: '07:00',
      endTime: '22:00',
      recurrenceRules: [],
      timezonePolicy: 'UTC',
    );

    final projection = TaskAssignmentProjection.build(
      allTemplates: [linked, unlinked],
      allTasks: [task('date', dateKey: '2026-11-05')],
    );

    expect(projection.unifiedTemplates.map((template) => template.id), [
      'unlinked',
    ]);
    expect(projection.tasksByTemplateId['unlinked']!.single.id, 'date');
  });

  test('handles an empty task collection', () {
    final projection = TaskAssignmentProjection.build(
      allTemplates: [primary],
      allTasks: const [],
    );

    expect(projection.unifiedTemplates.map((template) => template.id), [
      'primary',
    ]);
    expect(projection.tasksByTemplateId, isEmpty);
    expect(projection.assignedTaskIds, isEmpty);
  });

  test('handles an empty template collection', () {
    final projection = TaskAssignmentProjection.build(
      allTemplates: const [],
      allTasks: [task('unassigned')],
    );

    expect(projection.unifiedTemplates, isEmpty);
    expect(projection.tasksByTemplateId, isEmpty);
    expect(projection.assignedTaskIds, isEmpty);
  });

  test('excludes archived tasks and leaves incomplete metadata unassigned', () {
    final archived = task(
      'archived',
      templateId: 'primary',
    ).copyWith(isArchived: true);
    final projection = TaskAssignmentProjection.build(
      allTemplates: [primary],
      allTasks: [archived, task('missing')],
    );

    expect(projection.assignedTaskIds, isEmpty);
    expect(projection.tasksByTemplateId, isEmpty);
  });

  test('returns immutable projection collections', () {
    final projection = TaskAssignmentProjection.build(
      allTemplates: [primary],
      allTasks: [task('date', dateKey: '2026-11-05')],
    );

    expect(
      () => projection.unifiedTemplates.add(primary),
      throwsUnsupportedError,
    );
    expect(
      () => projection.tasksByTemplateId['primary']!.add(task('extra')),
      throwsUnsupportedError,
    );
    expect(
      () => projection.assignedTaskIds.add('extra'),
      throwsUnsupportedError,
    );
  });
}
