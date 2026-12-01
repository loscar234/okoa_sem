import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile/core/errors/exceptions.dart';
import 'package:mobile/core/errors/failures.dart';
import 'package:mobile/core/providers/repository_providers.dart';
import 'package:mobile/features/tasks/domain/entities/task_entity.dart';
import 'package:mobile/features/tasks/domain/repositories/task_repository.dart';
import 'package:mobile/features/schedules/domain/entities/schedule_template_entity.dart';
import 'package:mobile/features/schedules/domain/repositories/schedule_repository.dart';
import 'package:mobile/features/tasks/presentation/controllers/task_list_controller.dart';

class MockTaskRepository extends Mock implements TaskRepository {}

class MockScheduleRepository extends Mock implements ScheduleRepository {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockTaskRepository mockRepository;
  late MockScheduleRepository mockScheduleRepository;
  late ProviderContainer container;

  final testDate = DateTime.utc(2026, 10, 18, 12, 0, 0);

  final sampleTask = TaskEntity(
    id: 'sample-task-1',
    title: 'Study Architecture',
    description: 'Clean Architecture in Flutter',
    taskType: TaskType.time,
    isArchived: false,
    createdAt: testDate,
    updatedAt: testDate,
  );

  setUpAll(() {
    registerFallbackValue(
      TaskEntity(
        id: 'fallback-id',
        title: 'fallback',
        description: 'fallback',
        taskType: TaskType.time,
        isArchived: false,
        createdAt: DateTime.utc(2026, 1, 1),
        updatedAt: DateTime.utc(2026, 1, 1),
      ),
    );
  });

  setUp(() {
    mockRepository = MockTaskRepository();
    mockScheduleRepository = MockScheduleRepository();
    when(() => mockScheduleRepository.getOrCreateDailyScheduleTemplate(any()))
        .thenAnswer(
          (_) async => const ScheduleTemplateEntity(
            id: 'template-test-1',
            name: '1 2026-11-03',
            dateKey: '2026-11-03',
            startTime: '08:00',
            endTime: '17:00',
            recurrenceRules: [1, 2, 3, 4, 5],
            timezonePolicy: 'UTC',
          ),
        );
  });

  tearDown(() {
    container.dispose();
  });

  group('TaskListController Unit Tests', () {
    test(
      'a) Controller starts in a loading state and transitions to data',
      () async {
        when(() => mockRepository.getAllTasks())
            .thenAnswer((_) async => [sampleTask]);

        container = ProviderContainer(
          overrides: [
            taskRepositoryProvider.overrideWithValue(mockRepository),
            scheduleRepositoryProvider.overrideWithValue(
              mockScheduleRepository,
            ),
          ],
        );

        final states = <AsyncValue<List<TaskEntity>>>[];
        container.listen(
          taskListControllerProvider,
          (previous, next) => states.add(next),
          fireImmediately: true,
        );

        // Verify initial state is loading
        expect(states.first, isA<AsyncLoading<List<TaskEntity>>>());

        // Wait for asynchronous build completion
        final result = await container.read(taskListControllerProvider.future);
        expect(result, equals([sampleTask]));

        // Verify final state is data
        expect(states.last, isA<AsyncData<List<TaskEntity>>>());
        expect(states.last.value, equals([sampleTask]));
        verify(() => mockRepository.getAllTasks()).called(1);
      },
    );

    test('b) Controller transitions to an error state if repository throws an exception', () async {
      when(() => mockRepository.getAllTasks()).thenAnswer(
        (_) => Future.error(const DatabaseException('Database read failure')),
      );

      container = ProviderContainer(
        retry: (_, _) => null,
        overrides: [
          taskRepositoryProvider.overrideWithValue(mockRepository),
          scheduleRepositoryProvider.overrideWithValue(mockScheduleRepository),
        ],
      );

      final states = <AsyncValue<List<TaskEntity>>>[];
      container.listen(
        taskListControllerProvider,
        (previous, next) => states.add(next),
        onError: (err, st) {},
        fireImmediately: true,
      );

      // Wait for asynchronous pipeline to settle
      await pumpEventQueue();

      // State must transition to AsyncError
      final currentState = container.read(taskListControllerProvider);
      expect(currentState, isA<AsyncError<List<TaskEntity>>>());
      expect(currentState.error, isA<DatabaseException>());
      expect(states.last, isA<AsyncError<List<TaskEntity>>>());
    });

    test(
      'c) addTask successfully saves a new task and updates the state',
      () async {
        final initialTasks = [sampleTask];
        final createdTask = TaskEntity(
          id: 'new-task-uuid',
          title: 'New Exam Prep',
          description: 'Review Past Papers',
          taskType: TaskType.application,
          durationMinutes: 30,
          isArchived: false,
          createdAt: testDate,
          updatedAt: testDate,
        );

        when(() => mockRepository.getAllTasks())
            .thenAnswer((_) async => initialTasks);
        when(() => mockRepository.createTask(any())).thenAnswer((_) async {});

        container = ProviderContainer(
          overrides: [
            taskRepositoryProvider.overrideWithValue(mockRepository),
            scheduleRepositoryProvider.overrideWithValue(
              mockScheduleRepository,
            ),
          ],
        );

        // Await initial build
        await container.read(taskListControllerProvider.future);

        // Prepare repository response for post-add refresh
        when(() => mockRepository.getAllTasks())
            .thenAnswer((_) async => [createdTask, sampleTask]);

        // Add task via controller
        await container
            .read(taskListControllerProvider.notifier)
            .addTask(
              'New Exam Prep',
              'Review Past Papers',
              TaskType.application,
              restrictedApps: const ['com.instagram.android'],
              durationMinutes: 30,
            );

        // Verify repository received the task
        verify(
          () => mockRepository.createTask(
            any(
              that: isA<TaskEntity>()
                  .having((t) => t.title, 'title', 'New Exam Prep')
                  .having(
                    (t) => t.description,
                    'description',
                    'Review Past Papers',
                  )
                  .having((t) => t.taskType, 'taskType', TaskType.application),
            ),
          ),
        ).called(1);

        // Verify state is updated with the new task list
        final finalState = container.read(taskListControllerProvider);
        expect(finalState, isA<AsyncData<List<TaskEntity>>>());
        expect(finalState.value, equals([createdTask, sampleTask]));
      },
    );

    test(
      'd) loadTasks manually triggers state reload and reflects errors',
      () async {
        when(() => mockRepository.getAllTasks())
            .thenAnswer((_) async => [sampleTask]);

        container = ProviderContainer(
          overrides: [
            taskRepositoryProvider.overrideWithValue(mockRepository),
            scheduleRepositoryProvider.overrideWithValue(
              mockScheduleRepository,
            ),
          ],
        );

        await container.read(taskListControllerProvider.future);
        expect(
          container.read(taskListControllerProvider).value,
          equals([sampleTask]),
        );

        // Switch repository to throw an error on subsequent load
        when(() => mockRepository.getAllTasks()).thenAnswer(
          (_) => Future.error(const DatabaseException('Connection dropped')),
        );

        await container.read(taskListControllerProvider.notifier).loadTasks();

        final state = container.read(taskListControllerProvider);
        expect(state, isA<AsyncError<List<TaskEntity>>>());
        expect(state.error, isA<DatabaseException>());
      },
    );

    test('e) addTask rejects passive tasks with no restricted apps and no valid step goal', () async {
      when(() => mockRepository.getAllTasks()).thenAnswer((_) async => []);
      when(() => mockRepository.createTask(any())).thenAnswer((_) async {});

      container = ProviderContainer(
        overrides: [
          taskRepositoryProvider.overrideWithValue(mockRepository),
          scheduleRepositoryProvider.overrideWithValue(mockScheduleRepository),
        ],
      );

      await container.read(taskListControllerProvider.future);
      final controller = container.read(taskListControllerProvider.notifier);

      for (final type in TaskType.values) {
        await expectLater(
          () => controller.addTask('Empty Task', 'No enforcement', type),
          throwsA(
            isA<ValidationFailure>().having(
              (e) => e.message,
              'message',
              TaskEntity.missingRequirementMessage,
            ),
          ),
        );
      }

      await expectLater(
        () => controller.addTask(
          'Zero Steps Task',
          'Desc',
          TaskType.movement,
          targetSteps: 0,
          restrictedApps: const ['   '],
        ),
        throwsA(isA<ValidationFailure>()),
      );

      verifyNever(() => mockRepository.createTask(any()));
    });

    test('f) updateTask rejects editing a valid task into an invalid passive state', () async {
      final validTask = TaskEntity(
        id: 'valid-task-1',
        title: 'Evening Focus',
        description: 'Restrict social apps',
        taskType: TaskType.application,
        restrictedApps: const ['com.whatsapp'],
        createdAt: testDate,
        updatedAt: testDate,
      );
      when(() => mockRepository.getAllTasks())
          .thenAnswer((_) async => [validTask]);
      when(() => mockRepository.getTaskById('valid-task-1'))
          .thenAnswer((_) async => validTask);
      when(() => mockRepository.updateTask(any())).thenAnswer((_) async {});

      container = ProviderContainer(
        overrides: [
          taskRepositoryProvider.overrideWithValue(mockRepository),
          scheduleRepositoryProvider.overrideWithValue(mockScheduleRepository),
        ],
      );

      await container.read(taskListControllerProvider.future);
      final controller = container.read(taskListControllerProvider.notifier);

      await expectLater(
        () => controller.updateTask(
          validTask.copyWith(
            restrictedApps: const [],
            clearMovementRequirement: true,
          ),
        ),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.message,
            'message',
            TaskEntity.missingRequirementMessage,
          ),
        ),
      );

      verifyNever(() => mockRepository.updateTask(any()));
    });

    test(
      'g) addTask rejects TIME task with duration below 30 minutes',
      () async {
        when(() => mockRepository.getAllTasks()).thenAnswer((_) async => []);
        when(() => mockRepository.createTask(any())).thenAnswer((_) async {});

        container = ProviderContainer(
          overrides: [
            taskRepositoryProvider.overrideWithValue(mockRepository),
            scheduleRepositoryProvider.overrideWithValue(
              mockScheduleRepository,
            ),
          ],
        );

        await container.read(taskListControllerProvider.future);
        final controller = container.read(taskListControllerProvider.notifier);

        // Test various invalid durations
        for (final duration in [1, 15, 29]) {
          await expectLater(
            () => controller.addTask(
              'Short Task',
              'Too brief',
              TaskType.time,
              durationMinutes: duration,
              restrictedApps: const ['com.test.app'],
            ),
            throwsA(
              isA<ValidationFailure>().having(
                (e) => e.message,
                'message',
                contains('30 minutes'),
              ),
            ),
          );
        }

        verifyNever(() => mockRepository.createTask(any()));
      },
    );

    test(
      'h) addTask accepts TIME task with exactly 30 minutes duration',
      () async {
        final createdTask = TaskEntity(
          id: 'new-task-uuid',
          title: 'Valid Task',
          description: '30 minutes',
          taskType: TaskType.time,
          durationMinutes: 30,
          restrictedApps: const ['com.test.app'],
          isArchived: false,
          createdAt: testDate,
          updatedAt: testDate,
        );

        when(() => mockRepository.getAllTasks()).thenAnswer((_) async => []);
        when(() => mockRepository.createTask(any())).thenAnswer((_) async {});
        when(() => mockRepository.getAllTasks())
            .thenAnswer((_) async => [createdTask]);

        container = ProviderContainer(
          overrides: [
            taskRepositoryProvider.overrideWithValue(mockRepository),
            scheduleRepositoryProvider.overrideWithValue(
              mockScheduleRepository,
            ),
          ],
        );

        await container.read(taskListControllerProvider.future);
        final controller = container.read(taskListControllerProvider.notifier);

        await controller.addTask(
          'Valid Task',
          '30 minutes',
          TaskType.time,
          durationMinutes: 30,
          restrictedApps: const ['com.test.app'],
        );

        verify(
          () => mockRepository.createTask(
            any(
              that: isA<TaskEntity>()
                  .having((t) => t.durationMinutes, 'durationMinutes', 30)
                  .having((t) => t.taskType, 'taskType', TaskType.time),
            ),
          ),
        ).called(1);
      },
    );

    test('i) addTask accepts MOVEMENT task without enforceWithTime regardless of duration', () async {
      final createdTask = TaskEntity(
        id: 'movement-task',
        title: 'Walk Task',
        description: 'Movement only',
        taskType: TaskType.movement,
        targetSteps: 2000,
        enforceWithTime: false,
        isArchived: false,
        createdAt: testDate,
        updatedAt: testDate,
      );

      when(() => mockRepository.getAllTasks()).thenAnswer((_) async => []);
      when(() => mockRepository.createTask(any())).thenAnswer((_) async {});
      when(() => mockRepository.getAllTasks())
          .thenAnswer((_) async => [createdTask]);

      container = ProviderContainer(
        overrides: [
          taskRepositoryProvider.overrideWithValue(mockRepository),
          scheduleRepositoryProvider.overrideWithValue(mockScheduleRepository),
        ],
      );

      await container.read(taskListControllerProvider.future);
      final controller = container.read(taskListControllerProvider.notifier);

      // Movement task without enforceWithTime should not require duration
      await controller.addTask(
        'Walk Task',
        'Movement only',
        TaskType.movement,
        targetSteps: 2000,
        enforceWithTime: false,
      );

      verify(
        () => mockRepository.createTask(
          any(
            that: isA<TaskEntity>()
                .having((t) => t.taskType, 'taskType', TaskType.movement)
                .having((t) => t.enforceWithTime, 'enforceWithTime', false),
          ),
        ),
      ).called(1);
    });

    test('j) addTask rejects MOVEMENT task with enforceWithTime and duration below 30', () async {
      when(() => mockRepository.getAllTasks()).thenAnswer((_) async => []);
      when(() => mockRepository.createTask(any())).thenAnswer((_) async {});

      container = ProviderContainer(
        overrides: [
          taskRepositoryProvider.overrideWithValue(mockRepository),
          scheduleRepositoryProvider.overrideWithValue(mockScheduleRepository),
        ],
      );

      await container.read(taskListControllerProvider.future);
      final controller = container.read(taskListControllerProvider.notifier);

      await expectLater(
        () => controller.addTask(
          'Walk Task',
          'Movement with time',
          TaskType.movement,
          durationMinutes: 20,
          targetSteps: 2000,
          enforceWithTime: true,
          restrictedApps: const ['com.test.app'],
        ),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.message,
            'message',
            contains('30 minutes'),
          ),
        ),
      );

      verifyNever(() => mockRepository.createTask(any()));
    });

    test(
      'k) updateTask rejects changing duration to below 30 minutes',
      () async {
        final validTask = TaskEntity(
          id: 'valid-task-1',
          title: 'Evening Focus',
          description: 'Restrict social apps',
          taskType: TaskType.time,
          durationMinutes: 60,
          restrictedApps: const ['com.whatsapp'],
          createdAt: testDate,
          updatedAt: testDate,
        );
        when(() => mockRepository.getAllTasks())
            .thenAnswer((_) async => [validTask]);
        when(() => mockRepository.getTaskById('valid-task-1'))
            .thenAnswer((_) async => validTask);
        when(() => mockRepository.updateTask(any())).thenAnswer((_) async {});

        container = ProviderContainer(
          overrides: [
            taskRepositoryProvider.overrideWithValue(mockRepository),
            scheduleRepositoryProvider.overrideWithValue(
              mockScheduleRepository,
            ),
          ],
        );

        await container.read(taskListControllerProvider.future);
        final controller = container.read(taskListControllerProvider.notifier);

        await expectLater(
          () => controller.updateTask(validTask.copyWith(durationMinutes: 20)),
          throwsA(
            isA<ValidationFailure>().having(
              (e) => e.message,
              'message',
              contains('30 minutes'),
            ),
          ),
        );

        verifyNever(() => mockRepository.updateTask(any()));
      },
    );

    test(
      'l) updateTask accepts changing duration to exactly 30 minutes',
      () async {
        final validTask = TaskEntity(
          id: 'valid-task-1',
          title: 'Evening Focus',
          description: 'Restrict social apps',
          taskType: TaskType.time,
          durationMinutes: 60,
          restrictedApps: const ['com.whatsapp'],
          createdAt: testDate,
          updatedAt: testDate,
        );
        when(() => mockRepository.getAllTasks())
            .thenAnswer((_) async => [validTask]);
        when(() => mockRepository.getTaskById('valid-task-1'))
            .thenAnswer((_) async => validTask);
        when(() => mockRepository.updateTask(any())).thenAnswer((_) async {});

        container = ProviderContainer(
          overrides: [
            taskRepositoryProvider.overrideWithValue(mockRepository),
            scheduleRepositoryProvider.overrideWithValue(
              mockScheduleRepository,
            ),
          ],
        );

        await container.read(taskListControllerProvider.future);
        final controller = container.read(taskListControllerProvider.notifier);

        await controller.updateTask(validTask.copyWith(durationMinutes: 30));

        verify(
          () => mockRepository.updateTask(
            any(
              that: isA<TaskEntity>().having(
                (t) => t.durationMinutes,
                'durationMinutes',
                30,
              ),
            ),
          ),
        ).called(1);
      },
    );
  });
}
