import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:mobile/core/database/preferences_repository.dart';
import 'package:mobile/core/errors/failures.dart';
import 'package:mobile/core/utilities/result.dart';
import 'package:mobile/features/sync/data/models/sync_response_dto.dart';
import 'package:mobile/features/sync/data/services/sync_coordinator_service.dart';
import 'package:mobile/features/sync/domain/entities/sync_conflict.dart';
import 'package:mobile/features/sync/domain/entities/sync_mutation.dart';
import 'package:mobile/features/sync/domain/entities/sync_state.dart';
import 'package:mobile/features/sync/presentation/controllers/sync_state_controller.dart';

class MockSyncCoordinatorService extends Mock
    implements SyncCoordinatorService {}

class MockPreferencesRepository extends Mock implements PreferencesRepository {}

void main() {
  setUpAll(() {
    registerFallbackValue(SyncEntityType.task);
    registerFallbackValue(SyncAction.upsert);
  });

  late MockSyncCoordinatorService mockCoordinator;
  late MockPreferencesRepository mockPrefsRepo;
  late ProviderContainer container;

  setUp(() {
    mockCoordinator = MockSyncCoordinatorService();
    mockPrefsRepo = MockPreferencesRepository();

    when(() => mockCoordinator.preferencesRepository).thenReturn(mockPrefsRepo);
    when(() => mockPrefsRepo.getLastSyncTimestamp())
        .thenAnswer((_) async => null);
    when(() => mockCoordinator.getPendingCount()).thenAnswer((_) async => 0);

    container = ProviderContainer(
      overrides: [
        syncCoordinatorServiceProvider.overrideWithValue(mockCoordinator),
      ],
    );
  });

  tearDown(() {
    container.dispose();
  });

  group('SyncStateController State Transition Tests', () {
    test(
      '1. Initial state is synced when pending mutations count is 0',
      () async {
        final state = container.read(syncStateControllerProvider);
        expect(state.status, SyncStatus.synced);
        expect(state.pendingMutationsCount, 0);
      },
    );

    test('2. queueMutation transitions state to changesPending and increments count', () async {
      when(
        () => mockCoordinator.queueMutation(
          entityId: any(named: 'entityId'),
          entityType: any(named: 'entityType'),
          action: any(named: 'action'),
          baseVersion: any(named: 'baseVersion'),
          payload: any(named: 'payload'),
        ),
      ).thenAnswer((_) async => 'mutation-uuid-1');

      when(() => mockCoordinator.getPendingCount()).thenAnswer((_) async => 1);

      final controller = container.read(syncStateControllerProvider.notifier);

      final id = await controller.queueMutation(
        entityId: 'task-1',
        entityType: SyncEntityType.task,
        action: SyncAction.upsert,
        payload: {'title': 'New Task'},
      );

      expect(id, 'mutation-uuid-1');

      final state = container.read(syncStateControllerProvider);
      expect(state.status, SyncStatus.changesPending);
      expect(state.pendingMutationsCount, 1);
    });

    test(
      '3. triggerSync transitions to synchronizing, then synced upon success',
      () async {
        final now = DateTime.now().toUtc();
        when(
          () =>
              mockCoordinator.synchronize(maxRetries: any(named: 'maxRetries')),
        ).thenAnswer(
          (_) async => Result.success(
            SyncResponseDto(
              serverTimestamp: now,
              applied: ['task-1'],
              conflicts: [],
            ),
          ),
        );
        when(() => mockCoordinator.getPendingCount())
            .thenAnswer((_) async => 0);
        when(() => mockPrefsRepo.getLastSyncTimestamp())
            .thenAnswer((_) async => now);

        final controller = container.read(syncStateControllerProvider.notifier);

        await controller.triggerSync();

        final state = container.read(syncStateControllerProvider);
        expect(state.status, SyncStatus.synced);
        expect(state.pendingMutationsCount, 0);
        expect(state.lastSyncTimestamp, now);
        expect(state.conflicts, isEmpty);
      },
    );

    test('4. triggerSync surfaces conflictNeedsAttention when server reports conflicts', () async {
      final now = DateTime.now().toUtc();
      const conflict = SyncConflict(
        localId: 'task-conflict-1',
        entityType: SyncEntityType.task,
        baseVersion: 1,
        serverVersion: 3,
        reason: 'Task modified on server concurrently',
      );

      when(
        () => mockCoordinator.synchronize(maxRetries: any(named: 'maxRetries')),
      ).thenAnswer(
        (_) async => Result.success(
          SyncResponseDto(
            serverTimestamp: now,
            applied: [],
            conflicts: [conflict],
          ),
        ),
      );
      when(() => mockCoordinator.getPendingCount()).thenAnswer((_) async => 1);
      when(() => mockPrefsRepo.getLastSyncTimestamp())
          .thenAnswer((_) async => now);

      final controller = container.read(syncStateControllerProvider.notifier);

      await controller.triggerSync();

      final state = container.read(syncStateControllerProvider);
      expect(state.status, SyncStatus.conflictNeedsAttention);
      expect(state.conflicts.length, 1);
      expect(state.conflicts.first.localId, 'task-conflict-1');
    });

    test(
      '5. AuthFailure transitions state to signInRequired without crashing',
      () async {
        when(
          () =>
              mockCoordinator.synchronize(maxRetries: any(named: 'maxRetries')),
        ).thenAnswer(
          (_) async => const Result.failure(
            AuthFailure('Token expired. Please sign in again.'),
          ),
        );
        when(() => mockCoordinator.getPendingCount())
            .thenAnswer((_) async => 2);

        final controller = container.read(syncStateControllerProvider.notifier);

        await controller.triggerSync();

        final state = container.read(syncStateControllerProvider);
        expect(state.status, SyncStatus.signInRequired);
        expect(state.errorMessage, contains('Token expired'));
        expect(state.pendingMutationsCount, 2);
      },
    );

    test('6. NetworkFailure transitions state to offline with preserved pending count', () async {
      when(
        () => mockCoordinator.synchronize(maxRetries: any(named: 'maxRetries')),
      ).thenAnswer(
        (_) async =>
            const Result.failure(NetworkFailure('Unable to reach host')),
      );
      when(() => mockCoordinator.getPendingCount()).thenAnswer((_) async => 3);

      final controller = container.read(syncStateControllerProvider.notifier);

      await controller.triggerSync();

      final state = container.read(syncStateControllerProvider);
      expect(state.status, SyncStatus.offline);
      expect(state.pendingMutationsCount, 3);
    });

    test(
      '7. ValidationFailure / unknown failure transitions state to syncFailed',
      () async {
        when(
          () =>
              mockCoordinator.synchronize(maxRetries: any(named: 'maxRetries')),
        ).thenAnswer(
          (_) async =>
              const Result.failure(ValidationFailure('Invalid JSON payload')),
        );
        when(() => mockCoordinator.getPendingCount())
            .thenAnswer((_) async => 1);

        final controller = container.read(syncStateControllerProvider.notifier);

        await controller.triggerSync();

        final state = container.read(syncStateControllerProvider);
        expect(state.status, SyncStatus.syncFailed);
        expect(state.errorMessage, contains('Invalid JSON payload'));
      },
    );
  });
}
