import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/failures.dart';
import '../../../../core/providers/repository_providers.dart';
import '../../../../shared/layout/keyboard_dismiss_wrapper.dart';
import '../../../../shared/layout/responsive_layout.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/section_heading.dart';
import '../../domain/entities/task_entity.dart';
import '../controllers/task_list_controller.dart';

/// Screen for creating a new task or editing an existing task.
class TaskFormScreen extends ConsumerStatefulWidget {
  final String? taskId;

  const TaskFormScreen({super.key, this.taskId});

  @override
  ConsumerState<TaskFormScreen> createState() => _TaskFormScreenState();
}

class _TaskFormScreenState extends ConsumerState<TaskFormScreen> {
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  TaskType _selectedType = TaskType.time;

  bool _isLoading = false;
  bool _isSaving = false;
  TaskEntity? _existingTask;

  @override
  void initState() {
    super.initState();
    if (widget.taskId != null) {
      _loadExistingTask();
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _loadExistingTask() async {
    setState(() => _isLoading = true);
    try {
      // First try to look up in loaded tasks state
      final tasks = ref.read(taskListControllerProvider).value;
      TaskEntity? found;
      if (tasks != null) {
        found = tasks.where((t) => t.id == widget.taskId).firstOrNull;
      }

      // If not present in memory, fetch directly from repository
      found ??= await ref
          .read(taskRepositoryProvider)
          .getTaskById(widget.taskId!);

      if (mounted) {
        setState(() {
          _existingTask = found;
          _titleController.text = found!.title;
          _descriptionController.text = found.description;
          _selectedType = found.taskType;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _saveTask() async {
    setState(() => _isSaving = true);
    try {
      final title = _titleController.text;
      final description = _descriptionController.text;

      if (_existingTask != null) {
        final updated = _existingTask!.copyWith(
          title: title,
          description: description,
          taskType: _selectedType,
        );
        await ref.read(taskListControllerProvider.notifier).updateTask(updated);
      } else {
        await ref
            .read(taskListControllerProvider.notifier)
            .addTask(title, description, _selectedType);
      }

      if (mounted) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            SnackBar(
              content: Text(
                _existingTask != null
                    ? 'Task updated successfully'
                    : 'Task created successfully',
              ),
              backgroundColor: AppColors.success,
            ),
          );
        context.pop();
      }
    } on ValidationFailure catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            SnackBar(
              content: Text(e.message),
              backgroundColor: AppColors.error,
            ),
          );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            SnackBar(
              content: Text('Failed to save task: $e'),
              backgroundColor: AppColors.error,
            ),
          );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.taskId != null;

    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: Text(isEditing ? 'Edit Task' : 'New Task')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(isEditing ? 'Edit Task' : 'New Task')),
      body: KeyboardDismissWrapper(
        child: ResponsiveLayout(
          padding: AppSpacing.paddingLg,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SectionHeading(
                        title: isEditing ? 'Edit Task Details' : 'Task Details',
                        description: 'Define what study or focus session will be scheduled and monitored.',
                      ),
                      const SizedBox(height: AppSpacing.md),
                      AppTextField(
                        key: const Key('task_title_input'),
                        controller: _titleController,
                        autofocus: !isEditing,
                        labelText: 'Task Title *',
                        hintText: 'e.g., Study Operating Systems',
                      ),
                      const SizedBox(height: AppSpacing.md),
                      AppTextField(
                        key: const Key('task_description_input'),
                        controller: _descriptionController,
                        labelText: 'Description',
                        hintText: 'e.g., Read chapters 4-6 on virtual memory',
                        maxLines: 3,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      const Text(
                        'Enforcement Type',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      SegmentedButton<TaskType>(
                        key: const Key('task_type_selector'),
                        segments: const [
                          ButtonSegment(
                            value: TaskType.time,
                            label: Text('Time'),
                            icon: Icon(Icons.timer_outlined),
                          ),
                          ButtonSegment(
                            value: TaskType.application,
                            label: Text('App'),
                            icon: Icon(Icons.apps_outlined),
                          ),
                          ButtonSegment(
                            value: TaskType.movement,
                            label: Text('Move'),
                            icon: Icon(Icons.directions_walk_outlined),
                          ),
                        ],
                        selected: {_selectedType},
                        onSelectionChanged: (newSelection) {
                          setState(() {
                            _selectedType = newSelection.first;
                          });
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                AppButton.primary(
                  key: const Key('save_task_button'),
                  label: isEditing ? 'Save Changes' : 'Create Task',
                  icon: const Icon(Icons.check, size: 18),
                  isLoading: _isSaving,
                  onPressed: _saveTask,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
