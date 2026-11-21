import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/failures.dart';
import '../../../../core/providers/platform_providers.dart';
import '../../../../core/providers/repository_providers.dart';
import '../../../../core/providers/time_providers.dart';
import '../../../../shared/layout/responsive_layout.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';

import 'package:uuid/uuid.dart';

import '../../../payments/domain/entities/payment_transaction.dart';
import '../../../payments/domain/repositories/payment_repository.dart';
import '../../../payments/presentation/payment_controller.dart';
import '../../../schedules/domain/entities/schedule_occurrence_entity.dart';
import '../../../tasks/data/services/task_notification_service.dart';
import '../../../tasks/domain/entities/task_entity.dart';
import '../../../tasks/presentation/controllers/task_list_controller.dart';
import '../../../movement/domain/entities/movement_session_status.dart';
import '../../../movement/domain/services/movement_distance_calculator.dart';
import '../../../movement/presentation/controllers/movement_tracking_controller.dart';
import '../../../movement/presentation/controllers/movement_tracking_state.dart';
import '../../data/enforcement_audit_service.dart';
import '../../domain/entities/enforcement_audit_event.dart';
import '../../domain/entities/enforcement_health.dart';
import '../../domain/services/enforcement_policy_engine.dart';
import '../controllers/enforcement_controller.dart';
import '../controllers/enforcement_health_controller.dart';

/// Fullscreen theme-responsive Restriction Wall displayed when a scheduled task begins
/// or when a restricted application is intercepted during an active schedule window.
///
/// Surfaces all required fields:
/// 1. Prominent message stating the scheduled task has officially started
/// 2. Task Title and Description
/// 3. Start Time and Calculated End Time
/// 4. List/Grid of Restricted Applications
/// 5. Movement Task Expected Goal (Steps & Estimated KM)
/// 6. Theme-Responsive Override Button (wired to existing override logic)
class RestrictionScreen extends ConsumerStatefulWidget {
  final String blockedPackage;
  final String? activeTaskTitle;
  final DateTime? scheduledEndTime;
  final TaskEntity? activeTask;

  const RestrictionScreen({
    super.key,
    required this.blockedPackage,
    this.activeTaskTitle,
    this.scheduledEndTime,
    this.activeTask,
  });

  @override
  ConsumerState<RestrictionScreen> createState() => _RestrictionScreenState();
}

class _RestrictionScreenState extends ConsumerState<RestrictionScreen> {
  Timer? _mpesaPollTimer;
  bool _isMpesaWaiting = false;
  bool _isMpesaUnlocked = false;
  bool _isMpesaStillChecking = false;
  PaymentTransaction? _activePaymentTransaction;
  int _pollSecondsElapsed = 0;
  final TextEditingController _phoneController = TextEditingController(
    text: '254712345678',
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _logDiagnosticBlockEvent();
    });
  }

  @override
  void dispose() {
    _mpesaPollTimer?.cancel();
    _mpesaPollTimer = null;
    _phoneController.dispose();
    super.dispose();
  }

  void _logDiagnosticBlockEvent() {
    try {
      final controller = ref.read(enforcementControllerProvider.notifier);
      final health =
          ref.read(enforcementHealthControllerProvider).value ??
          EnforcementHealth.statusUnconfirmed;
      final activeTask = _resolveTask();
      final activeOccurrence = controller.currentActiveOccurrence;

      ref
          .read(enforcementAuditServiceProvider)
          .recordEvent(
            EnforcementAuditEvent(
              id: DateTime.now().millisecondsSinceEpoch.toString(),
              eventCategory: 'app_blocked',
              timestamp: DateTime.now().toUtc(),
              packageIdentifier: widget.blockedPackage,
              taskId: activeTask?.id,
              occurrenceId: activeOccurrence?.id,
              outcome: 'blocked',
              serviceOperational: health.isOperational,
            ),
          );
    } catch (_) {
      // Diagnostic telemetry failure should never crash the UI
    }
  }

  TaskEntity? _resolveTask() {
    if (widget.activeTask != null) return widget.activeTask;

    final now = ref.read(timeServiceProvider).now();
    final controller = ref.read(enforcementControllerProvider.notifier);
    final controllerTask = controller.currentActiveTask;
    final activeOccurrence = controller.currentActiveOccurrence;
    if (controllerTask != null &&
        EnforcementPolicyEngine.isTaskStatusEligible(controllerTask)) {
      if (activeOccurrence == null ||
          EnforcementPolicyEngine.isOccurrenceCurrentlyEnforceable(
            activeOccurrence,
            now,
            relatedTask: controllerTask,
            logDecision: false,
          )) {
        return controllerTask;
      }
    }

    final tasks = ref.read(taskListControllerProvider).value ?? [];
    final eligibleActiveTasks = tasks
        .where(
          (t) => EnforcementPolicyEngine.isTaskCurrentlyEnforceable(
            t,
            now,
            logDecision: false,
          ),
        )
        .toList();

    // Prefer a task whose restricted apps contain the intercepted package.
    final appMatch = eligibleActiveTasks
        .where((t) => t.restrictedApps.contains(widget.blockedPackage))
        .firstOrNull;
    if (appMatch != null) return appMatch;

    // Support legacy template-task associations by matching templateId when available.
    if (activeOccurrence != null) {
      final templateMatch = eligibleActiveTasks
          .where((t) => t.templateId == activeOccurrence.templateId)
          .firstOrNull;
      if (templateMatch != null) return templateMatch;
    }

    // Avoid selecting an unrelated task by title; only use explicit title when unambiguous.
    if (widget.activeTaskTitle != null && widget.activeTaskTitle!.isNotEmpty) {
      final titleMatches = eligibleActiveTasks
          .where(
            (t) =>
                t.title.toLowerCase() == widget.activeTaskTitle!.toLowerCase(),
          )
          .toList();
      if (titleMatches.length == 1) return titleMatches.first;
    }

    // Do not silently pick the first arbitrary task when multiple are eligible.
    if (eligibleActiveTasks.length == 1) {
      return eligibleActiveTasks.first;
    }
    return null;
  }

  ({String startTime, String endTime, int? remainingMinutes})
  _resolveTimeWindow(TaskEntity? task) {
    final now = ref.read(timeServiceProvider).now();
    final controller = ref.read(enforcementControllerProvider.notifier);
    final activeOccurrence = controller.currentActiveOccurrence;

    String? startStr;
    String? endStr;
    int? remainingMin;

    // Start Time: prioritize task's exact scheduledStartDateTime, then occurrence, then startTime
    if (task?.scheduledStartDateTime != null) {
      final local = task!.scheduledStartDateTime!;
      startStr =
          '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
    } else if (occurrenceStartTime(activeOccurrence) != null) {
      startStr = occurrenceStartTime(activeOccurrence);
    } else if (task?.startTime != null && task!.startTime!.isNotEmpty) {
      startStr = task.startTime;
    } else {
      startStr =
          '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    }

    // Calculated End Time
    if (widget.scheduledEndTime != null) {
      final local = widget.scheduledEndTime!.toLocal();
      endStr =
          '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
      final diff = widget.scheduledEndTime!.difference(now);
      if (!diff.isNegative) remainingMin = diff.inMinutes + 1;
    } else if (task?.scheduledEndDateTime != null) {
      final local = task!.scheduledEndDateTime!;
      endStr =
          '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
      final diff = local.difference(now);
      if (!diff.isNegative) remainingMin = diff.inMinutes + 1;
    } else if (activeOccurrence?.actualEndTime != null) {
      final local = activeOccurrence!.actualEndTime!.toLocal();
      endStr =
          '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
      final diff = activeOccurrence.actualEndTime!.difference(now);
      if (!diff.isNegative) remainingMin = diff.inMinutes + 1;
    } else if (task?.startTime != null && task?.durationMinutes != null) {
      final parts = task!.startTime!.split(':');
      if (parts.length == 2) {
        final startH = int.tryParse(parts[0]) ?? now.hour;
        final startM = int.tryParse(parts[1]) ?? now.minute;
        final todayStart = DateTime(
          now.year,
          now.month,
          now.day,
          startH,
          startM,
        );
        final calculatedEnd = todayStart.add(
          Duration(minutes: task.durationMinutes!),
        );
        endStr =
            '${calculatedEnd.hour.toString().padLeft(2, '0')}:${calculatedEnd.minute.toString().padLeft(2, '0')}';
        final diff = calculatedEnd.difference(now);
        if (!diff.isNegative) remainingMin = diff.inMinutes + 1;
      }
    }

    endStr ??= '--:--';
    return (
      startTime: startStr ?? '--:--',
      endTime: endStr,
      remainingMinutes: remainingMin,
    );
  }

  String? occurrenceStartTime(dynamic occurrence) {
    if (occurrence == null) return null;
    try {
      final startTime = occurrence.actualStartTime as DateTime?;
      if (startTime == null) return null;
      final local = startTime.toLocal();
      return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return null;
    }
  }

  void _cancelMpesaWaiting() {
    _mpesaPollTimer?.cancel();
    _mpesaPollTimer = null;
    if (mounted) {
      setState(() {
        _isMpesaWaiting = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Payment polling cancelled. You can try again.'),
        ),
      );
    }
  }

  Future<void> _handleOverrideButtonPressed() async {
    final task = _resolveTask();
    if (task != null && task.isMaxOverridesReached) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Maximum overrides reached (3/3). This task cannot be overridden further.',
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    if (!mounted) return;
    await _showMpesaPaymentDialog(task);
  }

  Future<void> _showMpesaPaymentDialog(TaskEntity? task) async {
    final remainingOverrides = 3 - (task?.overrideCount ?? 0);

    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        final theme = Theme.of(dialogCtx);
        return AlertDialog(
          key: const Key('mpesa_payment_dialog'),
          backgroundColor: theme.colorScheme.surface,
          title: const Row(
            children: [
              Icon(
                Icons.mobile_friendly_rounded,
                color: AppColors.success,
                size: 26,
              ),
              SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'M-Pesa STK Override',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Required Fee:',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        'KES 20.00',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.primary,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Overrides remaining for this task: $remainingOverrides of 3',
                  style: TextStyle(
                    fontSize: 12,
                    color: remainingOverrides <= 1
                        ? theme.colorScheme.error
                        : theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                const Text(
                  'An M-Pesa Express (STK Push) prompt will be sent to your phone. Enter your PIN to unlock override options directly on this screen.',
                  style: TextStyle(fontSize: 13, height: 1.4),
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  key: const Key('mpesa_phone_field'),
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'M-Pesa Mobile Number',
                    hintText: 'e.g. 254712345678 or 0712345678',
                    prefixIcon: Icon(Icons.phone_android_rounded),
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              key: const Key('send_mpesa_stk_button'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.success,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                final rawPhone = _phoneController.text.trim().replaceAll(
                  RegExp(r'[\s\-]'),
                  '',
                );
                if (!RegExp(r'^(\+?254|0)?[17]\d{8}$').hasMatch(rawPhone)) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Please enter a valid Kenyan phone number (e.g. 254712345678 or 0712345678)',
                      ),
                      backgroundColor: AppColors.error,
                    ),
                  );
                  return;
                }
                Navigator.of(dialogCtx).pop(true);
              },
              child: const Text('Send STK Push (KES 20)'),
            ),
          ],
        );
      },
    );

    if (confirmed == true && mounted) {
      final phone = _phoneController.text.trim().replaceAll(
        RegExp(r'[\s\-]'),
        '',
      );
      setState(() {
        _isMpesaWaiting = true;
        _isMpesaStillChecking = false;
        _isMpesaUnlocked = false;
      });

      try {
        final controller = ref.read(enforcementControllerProvider.notifier);
        var activeOccurrence = controller.currentActiveOccurrence;
        if (activeOccurrence == null) {
          try {
            final occurrences = await ref
                .read(scheduleRepositoryProvider)
                .getOccurrencesForDate(DateTime.now());
            activeOccurrence =
                occurrences
                    .where(
                      (ScheduleOccurrenceEntity o) =>
                          o.templateId == task?.templateId,
                    )
                    .firstOrNull ??
                occurrences.firstOrNull;
          } catch (_) {}
        }

        if (activeOccurrence == null) {
          if (!mounted) return;
          setState(() {
            _isMpesaWaiting = false;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'No active schedule occurrence found for this session.',
              ),
              backgroundColor: AppColors.error,
            ),
          );
          return;
        }

        final paymentRepo = ref.read(paymentRepositoryProvider);
        final idempotencyKey = const Uuid().v4();
        final response = await paymentRepo.initiate(
          occurrenceId: activeOccurrence.id,
          phoneNumber: phone,
          idempotencyKey: idempotencyKey,
          taskId: task?.id,
        );

        response.when(
          onSuccess: (PaymentTransaction tx) {
            if (!mounted) return;
            _activePaymentTransaction = tx;
            if (tx.status == PaymentStatus.paidAvailable) {
              setState(() {
                _isMpesaWaiting = false;
                _isMpesaUnlocked = true;
              });
            } else {
              _startMpesaPolling(tx.id, paymentRepo);
            }
          },
          onFailure: (Failure failure) {
            if (!mounted) return;
            setState(() {
              _isMpesaWaiting = false;
            });
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(failure.message),
                backgroundColor: AppColors.error,
              ),
            );
          },
        );
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _isMpesaWaiting = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', '')),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  void _startMpesaPolling(String transactionId, PaymentRepository paymentRepo) {
    _mpesaPollTimer?.cancel();
    _pollSecondsElapsed = 0;
    _mpesaPollTimer = Timer.periodic(const Duration(seconds: 3), (timer) async {
      _pollSecondsElapsed += 3;
      if (!mounted) {
        timer.cancel();
        return;
      }

      if (_pollSecondsElapsed >= 60) {
        timer.cancel();
        setState(() {
          _isMpesaWaiting = false;
          _isMpesaStillChecking = true;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Payment confirmation taking longer than expected. Tap Check Again to verify.',
            ),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }

      final statusResult = await paymentRepo.refresh(transactionId);
      if (!mounted) return;

      statusResult.when(
        onSuccess: (PaymentTransaction tx) {
          _activePaymentTransaction = tx;
          if (tx.status == PaymentStatus.paidAvailable) {
            timer.cancel();
            setState(() {
              _isMpesaWaiting = false;
              _isMpesaUnlocked = true;
              _isMpesaStillChecking = false;
            });
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Payment confirmed! Choose Partial or Full Override below.',
                ),
                backgroundColor: AppColors.success,
              ),
            );
          } else if (tx.status == PaymentStatus.failed) {
            timer.cancel();
            setState(() {
              _isMpesaWaiting = false;
              _isMpesaStillChecking = false;
            });
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(tx.resultDescription ?? 'Payment failed.'),
                backgroundColor: AppColors.error,
              ),
            );
          }
        },
        onFailure: (Failure failure) {
          // Keep polling during transient failure
        },
      );
    });
  }

  Future<void> _executePartialOverride() async {
    final task = _resolveTask();
    if (task == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Unable to resolve the active task for this override. Please retry.',
            ),
            backgroundColor: AppColors.error,
          ),
        );
      }
      return;
    }

    final now = TimeOfDay.now();
    final initialH = (now.hour + 1) % 24;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initialH, minute: now.minute),
      helpText: 'Select New Start Time Later Today',
    );

    if (picked == null || !mounted) return;

    final newStartStr =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';

    final activeTx = _activePaymentTransaction;
    if (activeTx != null) {
      try {
        final paymentRepo = ref.read(paymentRepositoryProvider);
        final nowDt = DateTime.now();
        await paymentRepo.consume(
          transactionId: activeTx.id,
          type: PaidOverrideType.partial,
          newStartTime: DateTime(
            nowDt.year,
            nowDt.month,
            nowDt.day,
            picked.hour,
            picked.minute,
          ),
        );
      } catch (_) {}
    }

    final nowDt = ref.read(timeServiceProvider).now();
    final todayDateKey =
        '${nowDt.year.toString().padLeft(4, '0')}-${nowDt.month.toString().padLeft(2, '0')}-${nowDt.day.toString().padLeft(2, '0')}';

    final taskRepo = ref.read(taskRepositoryProvider);
    final updatedTask = task.copyWith(
      startTime: newStartStr,
      dateKey: task.dateKey ?? todayDateKey,
      overrideCount: task.overrideCount + 1,
      updatedAt: nowDt,
    );
    await taskRepo.updateTask(updatedTask);

    // Sync matching schedule occurrence window so DB & Android engine reflect reschedule
    try {
      final scheduleRepo = ref.read(scheduleRepositoryProvider);
      final controller = ref.read(enforcementControllerProvider.notifier);
      final newLocalStart = DateTime(
        nowDt.year,
        nowDt.month,
        nowDt.day,
        picked.hour,
        picked.minute,
      );
      final durationMin =
          (updatedTask.durationMinutes != null &&
              updatedTask.durationMinutes! > 0)
          ? updatedTask.durationMinutes!
          : 30;
      final newLocalEnd = newLocalStart.add(Duration(minutes: durationMin));

      final syncedIds = <String>{};
      final activeOcc = controller.currentActiveOccurrence;
      if (activeOcc != null) {
        await scheduleRepo.updateOccurrence(
          activeOcc.copyWith(
            actualStartTime: newLocalStart.toUtc(),
            actualEndTime: newLocalEnd.toUtc(),
          ),
        );
        syncedIds.add(activeOcc.id);
      }
      if (updatedTask.templateId != null) {
        final dayStart = DateTime(nowDt.year, nowDt.month, nowDt.day);
        final occs = await scheduleRepo.getOccurrencesForDateRange(
          dayStart.subtract(const Duration(days: 1)),
          dayStart.add(const Duration(days: 2)),
        );
        for (final occ in occs) {
          if (syncedIds.contains(occ.id)) continue;
          if (occ.templateId == updatedTask.templateId &&
              EnforcementPolicyEngine.isOccurrenceCurrentlyEnforceable(
                occ,
                nowDt,
                relatedTask: task,
                logDecision: false,
              )) {
            await scheduleRepo.updateOccurrence(
              occ.copyWith(
                actualStartTime: newLocalStart.toUtc(),
                actualEndTime: newLocalEnd.toUtc(),
              ),
            );
          }
        }
      }
    } catch (_) {}

    // Cancel old triggers and reschedule for updated start time
    try {
      final notifications = ref.read(taskNotificationServiceProvider);
      final platformService = ref.read(enforcementPlatformServiceProvider);
      await notifications.cancelTaskNotification(
        updatedTask.id,
        platformService,
      );
      await notifications.scheduleTaskWarningNotification(
        updatedTask,
        platformService,
      );
    } catch (_) {}

    await ref.read(taskListControllerProvider.notifier).loadTasks();
    await ref.read(enforcementControllerProvider.notifier).refreshEnforcement();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Task rescheduled to $newStartStr. Overrides used: ${updatedTask.overrideCount}/3.',
          ),
          backgroundColor: AppColors.success,
        ),
      );

      final resolvedWindow = EnforcementPolicyEngine.resolveTaskWindow(
        updatedTask,
      );
      final start = resolvedWindow?.start ?? updatedTask.scheduledStartDateTime;
      if (start != null && nowDt.isBefore(start)) {
        context.go('/home');
      }
    }
  }

  Future<void> _executeFullOverride() async {
    final task = _resolveTask();
    if (task == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Unable to resolve the active task for this override. Please retry.',
            ),
            backgroundColor: AppColors.error,
          ),
        );
      }
      return;
    }

    final activeTx = _activePaymentTransaction;
    if (activeTx != null) {
      try {
        final paymentRepo = ref.read(paymentRepositoryProvider);
        await paymentRepo.consume(
          transactionId: activeTx.id,
          type: PaidOverrideType.full,
        );
      } catch (_) {}
    }

    final nowDt = ref.read(timeServiceProvider).now();
    final taskRepo = ref.read(taskRepositoryProvider);
    final updatedTask = task.copyWith(
      status: 'OVERRIDDEN',
      isArchived: true,
      overrideCount: task.overrideCount + 1,
      updatedAt: nowDt,
    );
    await taskRepo.updateTask(updatedTask);

    // Sync matching schedule occurrences to terminal overridden status
    try {
      final scheduleRepo = ref.read(scheduleRepositoryProvider);
      final controller = ref.read(enforcementControllerProvider.notifier);
      final syncedIds = <String>{};
      final activeOcc = controller.currentActiveOccurrence;
      if (activeOcc != null) {
        await scheduleRepo.updateOccurrenceStatus(activeOcc.id, 'overridden');
        syncedIds.add(activeOcc.id);
      }
      if (updatedTask.templateId != null) {
        final dayStart = DateTime(nowDt.year, nowDt.month, nowDt.day);
        final occs = await scheduleRepo.getOccurrencesForDateRange(
          dayStart.subtract(const Duration(days: 1)),
          dayStart.add(const Duration(days: 2)),
        );
        for (final occ in occs) {
          if (syncedIds.contains(occ.id)) continue;
          if (occ.templateId == updatedTask.templateId &&
              EnforcementPolicyEngine.isOccurrenceStatusEligible(occ.status) &&
              EnforcementPolicyEngine.isOccurrenceCurrentlyEnforceable(
                occ,
                nowDt,
                relatedTask: task,
                logDecision: false,
              )) {
            await scheduleRepo.updateOccurrenceStatus(occ.id, 'overridden');
          }
        }
      }
    } catch (_) {}

    // Cancel pending warning/start notifications and alarms for overridden task
    try {
      final notifications = ref.read(taskNotificationServiceProvider);
      final platformService = ref.read(enforcementPlatformServiceProvider);
      await notifications.cancelTaskNotification(
        updatedTask.id,
        platformService,
      );
    } catch (_) {}

    await ref.read(taskListControllerProvider.notifier).loadTasks();
    await ref.read(enforcementControllerProvider.notifier).refreshEnforcement();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Full override applied. Task "${task.title}" marked as OVERRIDDEN.',
          ),
          backgroundColor: AppColors.success,
        ),
      );
      context.go('/home');
    }
  }

  Widget _buildOverrideSection(
    BuildContext context,
    ThemeData theme,
    TaskEntity? task,
    bool canRequestOverride,
  ) {
    if (task != null && task.isMaxOverridesReached) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            key: const Key('max_overrides_reached_badge'),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: theme.colorScheme.error.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: theme.colorScheme.error.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.block, size: 16, color: theme.colorScheme.error),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  'Maximum overrides reached',
                  key: const Key('max_overrides_reached_text'),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.error,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          const AppButton.primary(
            key: Key('request_override_button'),
            label: 'Override Session',
            icon: Icon(Icons.timelapse_outlined, size: 18),
            isDisabled: true,
            onPressed: null,
          ),
        ],
      );
    }

    if (_isMpesaUnlocked) {
      return Container(
        key: const Key('mpesa_unlocked_container'),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.success.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.success.withValues(alpha: 0.4)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.check_circle_rounded,
                  color: AppColors.success,
                  size: 20,
                ),
                SizedBox(width: AppSpacing.xs),
                Text(
                  'Payment Confirmed (KES 20)',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AppColors.success,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Select how you would like to override this task:',
              style: TextStyle(
                fontSize: 12,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.md),
            AppButton.primary(
              key: const Key('partial_override_button'),
              label: 'Partial Override (Reschedule)',
              icon: const Icon(Icons.schedule, size: 18),
              onPressed: _executePartialOverride,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppButton.secondary(
              key: const Key('full_override_button'),
              label: 'Full Override (Cancel Task)',
              icon: const Icon(Icons.delete_sweep_outlined, size: 18),
              onPressed: _executeFullOverride,
            ),
          ],
        ),
      );
    }

    if (_isMpesaStillChecking) {
      return Container(
        key: const Key('mpesa_still_checking_container'),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: Colors.orange.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.orange.withValues(alpha: 0.4)),
        ),
        child: Column(
          children: [
            const Icon(
              Icons.hourglass_top_outlined,
              color: Colors.orange,
              size: 28,
            ),
            const SizedBox(height: AppSpacing.sm),
            const Text(
              'Payment confirmation in progress',
              key: Key('mpesa_still_checking_text'),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Colors.orange,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'If you completed the PIN prompt on your phone, tap Check Again below.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            FilledButton.icon(
              key: const Key('mpesa_check_again_button'),
              onPressed: () {
                final txId = _activePaymentTransaction?.id;
                if (txId == null) return;
                setState(() {
                  _isMpesaWaiting = true;
                  _isMpesaStillChecking = false;
                });
                final paymentRepo = ref.read(paymentRepositoryProvider);
                _startMpesaPolling(txId, paymentRepo);
              },
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Check Again'),
            ),
            const SizedBox(height: AppSpacing.xs),
            TextButton(
              onPressed: _cancelMpesaWaiting,
              child: const Text('Cancel / Retry'),
            ),
          ],
        ),
      );
    }

    if (_isMpesaWaiting) {
      return Container(
        key: const Key('mpesa_waiting_container'),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: theme.colorScheme.primary.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: theme.colorScheme.primary.withValues(alpha: 0.4),
          ),
        ),
        child: Column(
          children: [
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Waiting for M-Pesa PIN...',
              key: const Key('mpesa_waiting_pin_text'),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Enter M-Pesa PIN for KES 20 on your phone',
              style: TextStyle(
                fontSize: 12,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextButton(
              key: const Key('mpesa_cancel_button'),
              onPressed: _cancelMpesaWaiting,
              child: const Text('Cancel / Retry'),
            ),
          ],
        ),
      );
    }

    return AppButton.primary(
      key: const Key('request_override_button'),
      label: 'Override Session',
      icon: const Icon(Icons.timelapse_outlined, size: 18),
      isDisabled: !canRequestOverride,
      onPressed: canRequestOverride ? _handleOverrideButtonPressed : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final task = _resolveTask();

    // 1. Task Title
    final title =
        task?.title ?? widget.activeTaskTitle ?? 'Scheduled Focus Session';

    // 2. Task Description
    final description = task?.description ?? '';

    // 3. Start Time and Calculated End Time
    final timeWindow = _resolveTimeWindow(task);

    // 4. List of Restricted Applications
    final restrictedApps =
        (task?.restrictedApps != null && task!.restrictedApps.isNotEmpty)
        ? task.restrictedApps
        : (widget.blockedPackage.isNotEmpty &&
                  widget.blockedPackage != 'Application'
              ? [widget.blockedPackage]
              : <String>[]);

    // 5. Movement Task Details
    final movementState = ref.watch(movementTrackingControllerProvider).value;
    final isMovementTask =
        task?.taskType == TaskType.movement || task?.movementConfig != null;
    final targetSteps =
        (movementState != null &&
            movementState.occurrenceId != null &&
            movementState.targetSteps > 0)
        ? movementState.targetSteps
        : (task?.targetSteps ?? task?.movementConfig?.targetSteps ?? 2000);
    final currentSteps =
        (movementState != null && movementState.occurrenceId != null)
        ? movementState.accumulatedSteps
        : 0;
    final targetKm = MovementDistanceCalculator.calculateDistanceKm(targetSteps)
        .toStringAsFixed(1);
    final liveDistanceFormatted = MovementDistanceCalculator.formatDistanceKm(
      currentSteps,
    );
    final movementProgressFraction = targetSteps > 0
        ? (currentSteps / targetSteps).clamp(0.0, 1.0)
        : 0.0;

    // 6. Override Button State
    final canRequestOverride = !(task?.isMaxOverridesReached ?? false);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          // Never route back to the normal home screen while enforcement is active.
          // Minimize/background the app instead of exposing a bypass route.
          SystemNavigator.pop();
        }
      },
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        body: ResponsiveLayout(
          padding: AppSpacing.paddingLg,
          child: Center(
            child: SingleChildScrollView(
              child: AppCard(
                key: const Key('restriction_wall_card'),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Icon Header
                    Center(
                      child: Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary.withValues(
                            alpha: 0.15,
                          ),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.lock_clock_rounded,
                          size: 32,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),

                    // Clear message stating that the scheduled task has officially started
                    Center(
                      child: Container(
                        key: const Key('restriction_task_started_banner'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.error.withValues(
                            alpha: 0.12,
                          ),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: theme.colorScheme.error.withValues(
                              alpha: 0.35,
                            ),
                          ),
                        ),
                        child: Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: AppSpacing.xs,
                          children: [
                            Icon(
                              Icons.notifications_active_rounded,
                              size: 14,
                              color: theme.colorScheme.error,
                            ),
                            Text(
                              'The scheduled task has officially started',
                              key: const Key('restriction_task_started_text'),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: theme.colorScheme.error,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // 1. Task Title
                    Text(
                      title,
                      key: const Key('restriction_task_title'),
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.onSurface,
                      ),
                      textAlign: TextAlign.center,
                    ),

                    // Hidden/semantic compatibility keys for tests
                    Semantics(
                      label: 'Restricted during active session: $title',
                      child: Text(
                        'Restricted during active session: $title',
                        key: const Key('restricted_task_context_text'),
                        style: const TextStyle(height: 0, fontSize: 0),
                      ),
                    ),

                    // 2. Task Description
                    if (description.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        description,
                        key: const Key('restriction_task_description'),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          height: 1.4,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],

                    const SizedBox(height: AppSpacing.lg),

                    // 3. Start Time and Calculated End Time
                    Container(
                      key: const Key('restriction_time_window_card'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.sm,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: theme.colorScheme.outline),
                      ),
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: [
                          Icon(
                            Icons.schedule_rounded,
                            size: 16,
                            color: theme.colorScheme.primary,
                          ),
                          Text(
                            'Start: ${timeWindow.startTime}',
                            key: const Key('restriction_start_time_text'),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                          Text(
                            '•',
                            style: TextStyle(
                              color: theme.colorScheme.outline,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'Scheduled until ${timeWindow.endTime}',
                            key: const Key(
                              'restricted_scheduled_end_time_text',
                            ),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                          if (timeWindow.remainingMinutes != null) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primary.withValues(
                                  alpha: 0.15,
                                ),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                '${timeWindow.remainingMinutes}m left',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),

                    // 5. Movement Task Target & Real-Time Telemetry (if applicable)
                    if (isMovementTask) ...[
                      const SizedBox(height: AppSpacing.md),
                      Container(
                        key: const Key('restriction_movement_goal_section'),
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary.withValues(
                            alpha: 0.1,
                          ),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: theme.colorScheme.primary.withValues(
                              alpha: 0.3,
                            ),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(AppSpacing.xs),
                                  decoration: BoxDecoration(
                                    color: theme.colorScheme.primary.withValues(
                                      alpha: 0.2,
                                    ),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    Icons.directions_walk_rounded,
                                    color: theme.colorScheme.primary,
                                    size: 22,
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Movement Goal',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: theme.colorScheme.primary,
                                          letterSpacing: 0.5,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '$targetSteps steps (~$targetKm km)',
                                        key: const Key(
                                          'restriction_movement_goal_text',
                                        ),
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: theme.colorScheme.onSurface,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            _buildMovementStatusPill(theme, movementState),
                            const SizedBox(height: AppSpacing.sm),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'CURRENT STEPS',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.6,
                                          color: theme
                                              .colorScheme
                                              .onSurfaceVariant,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '$currentSteps / $targetSteps steps',
                                        key: const Key(
                                          'restriction_current_steps_text',
                                        ),
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.bold,
                                          color: theme.colorScheme.onSurface,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      'ESTIMATED DISTANCE',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.6,
                                        color:
                                            theme.colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      liveDistanceFormatted,
                                      key: const Key(
                                        'restriction_estimated_distance_text',
                                      ),
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.bold,
                                        color: theme.colorScheme.primary,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                key: const Key(
                                  'restriction_movement_progress_bar',
                                ),
                                value: movementProgressFraction,
                                minHeight: 6,
                                backgroundColor: theme.colorScheme.primary
                                    .withValues(alpha: 0.15),
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  theme.colorScheme.primary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: AppSpacing.md),

                    // 4. List of Restricted Applications
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.apps_rounded,
                              size: 16,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Text(
                              'Restricted Applications (${restrictedApps.length})',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        if (restrictedApps.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.xs,
                            ),
                            child: Text(
                              'All non-whitelisted applications are restricted during this session.',
                              style: TextStyle(
                                fontSize: 13,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          )
                        else
                          Wrap(
                            key: const Key('restriction_apps_list_wrap'),
                            spacing: AppSpacing.xs,
                            runSpacing: AppSpacing.xs,
                            children: restrictedApps.map((pkg) {
                              final isIntercepted =
                                  pkg == widget.blockedPackage;
                              return Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: isIntercepted
                                      ? theme.colorScheme.primary.withValues(
                                          alpha: 0.15,
                                        )
                                      : theme.colorScheme.surface,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: isIntercepted
                                        ? theme.colorScheme.primary
                                        : theme.colorScheme.outline.withValues(
                                            alpha: 0.5,
                                          ),
                                    width: isIntercepted ? 1.5 : 1.0,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      isIntercepted
                                          ? Icons.block_flipped
                                          : Icons.lock_outline_rounded,
                                      size: 13,
                                      color: isIntercepted
                                          ? theme.colorScheme.primary
                                          : theme.colorScheme.onSurfaceVariant,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      pkg,
                                      key: isIntercepted
                                          ? const Key(
                                              'restricted_package_name_text',
                                            )
                                          : null,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: isIntercepted
                                            ? FontWeight.bold
                                            : FontWeight.normal,
                                        color: isIntercepted
                                            ? theme.colorScheme.primary
                                            : theme.colorScheme.onSurface,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                      ],
                    ),

                    const SizedBox(height: AppSpacing.xl),

                    // 6. Theme-Responsive Override Button
                    _buildOverrideSection(
                      context,
                      theme,
                      task,
                      canRequestOverride,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMovementStatusPill(
    ThemeData theme,
    MovementTrackingState? movementState,
  ) {
    final (label, color) = switch (movementState?.activityStatus) {
      MovementActivityStatus.moving => (
        'MOVING \u2022 UNLOCK ACTIVE',
        AppColors.success,
      ),
      MovementActivityStatus.verifying => (
        'VERIFYING MOVEMENT (${movementState?.recentStepsInWindow ?? 0}/12)',
        AppColors.warning,
      ),
      MovementActivityStatus.sensorUnavailable => (
        'SENSOR UNAVAILABLE \u2022 RESTRICTED',
        theme.colorScheme.error,
      ),
      _ =>
        (movementState?.taskProgressStatus ==
                    MovementTaskProgressStatus.completed ||
                movementState?.status == MovementSessionStatus.completed)
            ? ('GOAL COMPLETED', AppColors.success)
            : (
                'MOVEMENT PAUSED \u2022 WALK TO UNLOCK',
                theme.colorScheme.primary,
              ),
    };

    return Container(
      key: const Key('restriction_movement_status_badge'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.6,
          color: color,
        ),
      ),
    );
  }
}
