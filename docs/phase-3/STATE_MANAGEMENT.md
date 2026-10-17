# OKOA SEM — State Management & Reactive Architecture

## 1. Executive Summary & Selection of Riverpod

As defined in the OKOA SEM Architecture Baseline ([`ARCHITECTURE.md`](ARCHITECTURE.md)), presentation logic must remain strictly decoupled from persistence, scheduling rules, and native Android enforcement. 

To achieve unidirectional data flow, declarative dependency injection, and deterministic state transitions, **Riverpod** (`flutter_riverpod`) is established as the foundational state management framework for the mobile application.

### Why Riverpod?
1. **Compile-Time Safety**: Providers are declared globally as immutable singletons, eliminating runtime `ProviderNotFoundException` or scope-lookup errors inherent in legacy Flutter state libraries.
2. **Context-Free Testing**: State controllers and providers do not depend on `BuildContext`. Controllers can be initialized, mutated, and asserted in pure Dart unit tests using `ProviderContainer`.
3. **Native Asynchronous Lifecycle**: Riverpod's `AsyncNotifier` and `AsyncValue` natively model the tripartite lifecycle of offline-first local data operations: loading, success with data, and error.
4. **Declarative Dependency Injection**: Repositories and database instances are injected into controllers via provider composition (`ref.watch` / `ref.read`), enabling mock overrides (`overrideWithValue`) during testing without complex service locators.

---

## 2. The `AsyncValue` State Model

All asynchronous operations (retrieving tasks, syncing schedules, modifying enforcement states) expose their UI view state wrapped in Riverpod's **`AsyncValue<T>`**:

```
               [ Initial / In-Flight Mutation ]
                              │
                              ▼
                      ┌───────────────┐
                      │ AsyncLoading  │
                      └───────┬───────┘
                              │
             ┌────────────────┴────────────────┐
             ▼                                 ▼
     ┌───────────────┐                 ┌───────────────┐
     │   AsyncData   │                 │  AsyncError   │
     │  (Success)    │                 │  (Failure)    │
     └───────────────┘                 └───────────────┘
```

### The Three Core States:
1. **`AsyncLoading`**:
   - Emitted when `build()` initializes or when a mutating asynchronous action (`addTask`, `loadTasks`) is in flight.
   - Preserves previous state metadata if configured for seamless background refreshing.
2. **`AsyncData<T>`**:
   - Emitted upon successful retrieval or persistence of data.
   - Contains the pure immutable domain entities (e.g., `List<TaskEntity>`).
3. **`AsyncError`**:
   - Emitted when a domain or infrastructure failure occurs (e.g., `DatabaseException`, `TaskNotFoundException`).
   - Carries the concrete exception instance and the original `StackTrace`.

### UI Consumption Pattern:
Flutter UI widgets consume `AsyncValue` declaratively using `.when()`:

```dart
class TaskListView extends ConsumerWidget {
  const TaskListView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasksState = ref.watch(taskListControllerProvider);

    return tasksState.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stack) => Center(child: Text('Error: $error')),
      data: (tasks) => ListView.builder(
        itemCount: tasks.length,
        itemBuilder: (context, index) => TaskTile(task: tasks[index]),
      ),
    );
  }
}
```

---

## 3. Strict Boundary Separation Rule: No Persistence in UI

A core architectural invariant of OKOA SEM is:
> **UI components (Widgets, Screens, Dialogs) MUST NEVER own persistence or database logic.**

### Architectural Rules:
1. **No Direct Database Access**: Widgets must never import `AppDatabase`, Drift tables, SQLite companions, or native platform channels.
2. **Single Direction Communication**:
   - **Widgets** $\rightarrow$ Read state via `ref.watch(provider)` and dispatch user actions via `ref.read(provider.notifier).action()`.
   - **Controllers** $\rightarrow$ Handle presentation view state and invoke `TaskRepository` methods.
   - **Repositories** $\rightarrow$ Perform data mapping, execute Drift SQLite queries, and rethrow domain exceptions.
3. **Immutable Domain Objects**: Controllers only pass pure immutable domain entities (`TaskEntity`) to the UI, never raw database models (`LocalTask`).

---

## 4. Concrete Implementation Reference

### 4.1 Dependency Providers (`lib/core/providers/repository_providers.dart`)
```dart
/// Provider for the application's Drift [AppDatabase] instance.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final database = AppDatabase();
  ref.onDispose(() => database.close());
  return database;
});

/// Provider for the abstract [TaskRepository] contract.
final taskRepositoryProvider = Provider<TaskRepository>((ref) {
  final database = ref.watch(appDatabaseProvider);
  return LocalTaskRepositoryImpl(database);
});
```

### 4.2 State Controller (`lib/features/tasks/presentation/controllers/task_list_controller.dart`)
```dart
class TaskListController extends AsyncNotifier<List<TaskEntity>> {
  @override
  Future<List<TaskEntity>> build() async {
    return _fetchTasks();
  }

  Future<List<TaskEntity>> _fetchTasks() {
    final repository = ref.read(taskRepositoryProvider);
    return repository.getAllTasks();
  }

  Future<void> loadTasks() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => _fetchTasks());
  }

  Future<void> addTask(String title, String description, TaskType type) async {
    final repository = ref.read(taskRepositoryProvider);
    final now = DateTime.now().toUtc();
    final newTask = TaskEntity(
      id: const Uuid().v4(),
      title: title,
      description: description,
      taskType: type,
      isArchived: false,
      createdAt: now,
      updatedAt: now,
    );

    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      await repository.createTask(newTask);
      return _fetchTasks();
    });
  }
}

final taskListControllerProvider =
    AsyncNotifierProvider<TaskListController, List<TaskEntity>>(
  TaskListController.new,
);
```

---

## 5. Testing & Verification Methodology

State controllers are verified through unit tests in `test/features/tasks/presentation/controllers/task_list_controller_test.dart` using `mocktail` and `ProviderContainer`:

- **Dependency Inversion in Tests**: The real database is replaced with `MockTaskRepository`:
  ```dart
  final container = ProviderContainer(
    overrides: [
      taskRepositoryProvider.overrideWithValue(mockRepository),
    ],
  );
  ```
- **Testing State Transitions**:
  - `Loading -> Data`: Verified using `container.listen(..., fireImmediately: true)`.
  - `Loading -> Error`: Verified with repository stub throwing `DatabaseException`.
  - `Mutation`: `addTask` invokes `repository.createTask(...)` with correct parameters and updates `AsyncValue.data`.
- **Automatic Retry Management in Riverpod 3**: In Riverpod 3, providers default to automatic retries on failure. Unit tests asserting immediate error transitions configure `retry: (_, _) => null` on the test `ProviderContainer`.
