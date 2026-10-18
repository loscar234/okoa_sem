import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/errors/failures.dart';
import 'core/logging/app_logger.dart';
import 'core/platform/capability_status.dart';
import 'core/providers/platform_providers.dart';
import 'features/tasks/domain/entities/task_entity.dart';
import 'features/tasks/presentation/controllers/task_list_controller.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  AppLogger.instance.info('Starting OKOA SEM application...');

  runApp(const ProviderScope(child: OkoaSemApp()));
}

/// Root widget of the OKOA SEM mobile application.
class OkoaSemApp extends StatelessWidget {
  const OkoaSemApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'OKOA SEM',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF0D0E11),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFFFF1493),
          surface: Color(0xFF16181D),
        ),
      ),
      home: const Phase3IntegrationScreen(),
    );
  }
}

/// Foundation integration screen verifying Presentation -> Domain -> Data/Platform flows.
class Phase3IntegrationScreen extends ConsumerStatefulWidget {
  const Phase3IntegrationScreen({super.key});

  @override
  ConsumerState<Phase3IntegrationScreen> createState() =>
      _Phase3IntegrationScreenState();
}

class _Phase3IntegrationScreenState
    extends ConsumerState<Phase3IntegrationScreen> {
  String _platformStatusMessage = 'Capability status not checked yet';

  Future<void> _checkPlatformCapability() async {
    try {
      final service = ref.read(platformCapabilityServiceProvider);
      final status = await service.checkCapabilityAvailability(
        'ACCESSIBILITY_SERVICE',
      );

      AppLogger.instance.info(
        'Checked ACCESSIBILITY_SERVICE capability: ${status.name}',
      );

      if (mounted) {
        setState(() {
          _platformStatusMessage =
              'Accessibility Service: ${status.name.toUpperCase()}';
        });

        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            SnackBar(
              content: Text('Capability: ${status.name.toUpperCase()}'),
              backgroundColor: status == CapabilityStatus.supported
                  ? Colors.green.shade800
                  : Colors.orange.shade800,
            ),
          );
      }
    } catch (e, st) {
      AppLogger.instance.error('Failed checking platform capability', e, st);
      if (mounted) {
        setState(() {
          _platformStatusMessage = 'Error checking capability';
        });
      }
    }
  }

  void _triggerSimulatedFailure() {
    try {
      // Deliberately simulate an unexpected failure to test error boundary & logging
      const failure = DatabaseFailure(
        'Deliberate test failure: disk write failure simulated.',
        'SQLITE_BUSY',
      );

      AppLogger.instance.warning(
        'Simulated error triggered by user: ${failure.message}',
        failure.error,
      );

      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text('Handled Failure: ${failure.message}'),
            backgroundColor: Colors.redAccent.shade700,
            action: SnackBarAction(
              label: 'DISMISS',
              textColor: Colors.white,
              onPressed: () {},
            ),
          ),
        );
    } catch (e, st) {
      AppLogger.instance.error('Unexpected crash in failure trigger', e, st);
    }
  }

  Future<void> _showAddTaskDialog() async {
    final titleController = TextEditingController();
    final descriptionController = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1E2128),
          title: const Text('Add Test Task'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                key: const Key('task_title_input'),
                controller: titleController,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Task Title',
                  hintText: 'e.g., Study Clean Architecture',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('task_description_input'),
                controller: descriptionController,
                decoration: const InputDecoration(
                  labelText: 'Description',
                  hintText: 'e.g., Review Phase 3 repositories',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              key: const Key('dialog_save_task_button'),
              onPressed: () {
                final title = titleController.text.trim();
                final description = descriptionController.text.trim();
                if (title.isNotEmpty) {
                  ref
                      .read(taskListControllerProvider.notifier)
                      .addTask(title, description, TaskType.time);
                }
                Navigator.of(dialogContext).pop();
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final taskListAsync = ref.watch(taskListControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('OKOA SEM — Phase 3 Foundation'),
        backgroundColor: const Color(0xFF16181D),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Reload Tasks',
            onPressed: () =>
                ref.read(taskListControllerProvider.notifier).loadTasks(),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Controls card
            Card(
              color: const Color(0xFF1E2128),
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Integration Controls',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _platformStatusMessage,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Colors.white70,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            key: const Key('check_platform_button'),
                            onPressed: _checkPlatformCapability,
                            icon: const Icon(Icons.security, size: 18),
                            label: const Text('Check Platform'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            key: const Key('trigger_failure_button'),
                            onPressed: _triggerSimulatedFailure,
                            icon: const Icon(Icons.bug_report, size: 18),
                            label: const Text('Simulate Error'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.redAccent,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Persisted SQLite Tasks',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            // Tasks list from Drift via Riverpod
            Expanded(
              child: taskListAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, _) => Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.error_outline,
                        size: 48,
                        color: Colors.redAccent,
                      ),
                      const SizedBox(height: 8),
                      Text('Error: $error'),
                      const SizedBox(height: 8),
                      ElevatedButton(
                        onPressed: () => ref
                            .read(taskListControllerProvider.notifier)
                            .loadTasks(),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
                data: (tasks) {
                  if (tasks.isEmpty) {
                    return const Center(
                      child: Text(
                        'No tasks in SQLite database.\nTap + to add one.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white60),
                      ),
                    );
                  }
                  return ListView.separated(
                    itemCount: tasks.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final task = tasks[index];
                      return ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: Color(0xFFFF1493),
                          child: Icon(
                            Icons.check_circle_outline,
                            color: Colors.white,
                          ),
                        ),
                        title: Text(task.title),
                        subtitle: Text(
                          task.description.isEmpty
                              ? 'Type: ${task.taskType.name}'
                              : '${task.description} (${task.taskType.name})',
                        ),
                        trailing: Text(
                          task.createdAt.toLocal().toString().split('.').first,
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.white38,
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        key: const Key('add_task_fab'),
        onPressed: _showAddTaskDialog,
        child: const Icon(Icons.add),
      ),
    );
  }
}
