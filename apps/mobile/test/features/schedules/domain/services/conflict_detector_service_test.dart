import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_occurrence_entity.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_template_entity.dart';
import 'package:mobile/features/schedules/domain/repositories/schedule_repository.dart';
import 'package:mobile/features/schedules/domain/services/conflict_detector_service.dart';
import 'package:mobile/features/tasks/domain/entities/task_entity.dart';
import 'package:mobile/features/tasks/domain/repositories/task_repository.dart';

class MockScheduleRepository extends Mock implements ScheduleRepository {}

class MockTaskRepository extends Mock implements TaskRepository {}

void main() {
  late MockScheduleRepository mockScheduleRepository;
  late MockTaskRepository mockTaskRepository;
  late ConflictDetectorService conflictDetector;

  final sampleDate = DateTime.utc(2026, 10, 20);

  final sampleTask = TaskEntity(
    id: 'task-os',
    title: 'Operating Systems',
    description: 'Memory management',
    taskType: TaskType.time,
    isArchived: false,
    createdAt: sampleDate,
    updatedAt: sampleDate,
  );

  const sampleTemplate = ScheduleTemplateEntity(
    id: 'template-os',
    taskId: 'task-os',
    startTime: '10:00',
    endTime: '11:00',
    recurrenceRules: [DateTime.tuesday],
    timezonePolicy: 'UTC',
  );

  final existingOccurrence = ScheduleOccurrenceEntity(
    id: 'template-os_20261020',
    templateId: 'template-os',
    scheduledDate: DateTime.utc(2026, 10, 20),
    actualStartTime: DateTime.utc(2026, 10, 20, 10, 0),
    actualEndTime: DateTime.utc(2026, 10, 20, 11, 0),
    status: 'pending',
  );

  setUp(() {
    mockScheduleRepository = MockScheduleRepository();
    mockTaskRepository = MockTaskRepository();
    conflictDetector = ConflictDetectorService(
      scheduleRepository: mockScheduleRepository,
      taskRepository: mockTaskRepository,
    );

    when(() => mockScheduleRepository.getTemplateById('template-os'))
        .thenAnswer((_) async => sampleTemplate);
    when(() => mockTaskRepository.getTaskById('task-os'))
        .thenAnswer((_) async => sampleTask);
  });

  group('ConflictDetectorService Tests', () {
    test(
      'a) Flags overlapping time ranges and returns clear task title warning',
      () async {
        // Overlapping query interval: 10:30 to 11:30 (overlaps with 10:00 - 11:00)
        final queryStart = DateTime.utc(2026, 10, 20, 10, 30);
        final queryEnd = DateTime.utc(2026, 10, 20, 11, 30);

        when(
          () => mockScheduleRepository.getOverlappingOccurrences(
            queryStart,
            queryEnd,
          ),
        ).thenAnswer((_) async => [existingOccurrence]);

        final warning = await conflictDetector.checkConflict(
          start: queryStart,
          end: queryEnd,
        );

        expect(warning, isNotNull);
        expect(
          warning,
          equals("Warning: This schedule overlaps with 'Operating Systems'."),
        );
      },
    );

    test(
      'returns null when repository finds zero overlapping occurrences',
      () async {
        // Non-overlapping interval: 11:00 to 12:00
        final queryStart = DateTime.utc(2026, 10, 20, 11, 0);
        final queryEnd = DateTime.utc(2026, 10, 20, 12, 0);

        when(
          () => mockScheduleRepository.getOverlappingOccurrences(
            queryStart,
            queryEnd,
          ),
        ).thenAnswer((_) async => []);

        final warning = await conflictDetector.checkConflict(
          start: queryStart,
          end: queryEnd,
        );

        expect(warning, isNull);
      },
    );

    test('ignores occurrence matching excludeTemplateId when editing an existing template', () async {
      final queryStart = DateTime.utc(2026, 10, 20, 10, 0);
      final queryEnd = DateTime.utc(2026, 10, 20, 11, 0);

      when(
        () => mockScheduleRepository.getOverlappingOccurrences(
          queryStart,
          queryEnd,
        ),
      ).thenAnswer((_) async => [existingOccurrence]);

      final warning = await conflictDetector.checkConflict(
        start: queryStart,
        end: queryEnd,
        excludeTemplateId: 'template-os', // Exclude self
      );

      expect(warning, isNull);
    });

    test(
      'checkTemplateConflicts detects conflict across recurring window',
      () async {
        const newTemplate = ScheduleTemplateEntity(
          id: 'new-template',
          taskId: 'new-task',
          startTime: '10:30',
          endTime: '11:30',
          recurrenceRules: [DateTime.tuesday], // Matches Oct 20, 2026 (Tuesday)
          timezonePolicy: 'UTC',
        );

        final occStart = DateTime(2026, 10, 20, 10, 30).toUtc();
        final occEnd = DateTime(2026, 10, 20, 11, 30).toUtc();

        when(
          () => mockScheduleRepository.getOverlappingOccurrences(
            occStart,
            occEnd,
          ),
        ).thenAnswer((_) async => [existingOccurrence]);

        final warning = await conflictDetector.checkTemplateConflicts(
          template: newTemplate,
          windowStart: DateTime(2026, 10, 20),
          windowEnd: DateTime(2026, 10, 26),
        );

        expect(warning, isNotNull);
        expect(
          warning,
          equals("Warning: This schedule overlaps with 'Operating Systems'."),
        );
      },
    );
  });
}
