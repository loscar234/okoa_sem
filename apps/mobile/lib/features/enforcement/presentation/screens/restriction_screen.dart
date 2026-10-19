import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/layout/responsive_layout.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/status_indicator.dart';
import '../../data/enforcement_audit_service.dart';
import '../../domain/entities/enforcement_audit_event.dart';
import '../../domain/entities/enforcement_health.dart';
import '../../domain/entities/user_enforcement_status.dart';
import '../controllers/emergency_controller.dart';
import '../controllers/enforcement_controller.dart';
import '../controllers/enforcement_health_controller.dart';

/// Fullscreen interception and diagnostic resolution screen displayed when an application
/// is restricted during an active focus or study session.
class RestrictionScreen extends ConsumerStatefulWidget {
  final String blockedPackage;
  final String? activeTaskTitle;
  final DateTime? scheduledEndTime;

  const RestrictionScreen({
    super.key,
    required this.blockedPackage,
    this.activeTaskTitle,
    this.scheduledEndTime,
  });

  @override
  ConsumerState<RestrictionScreen> createState() => _RestrictionScreenState();
}

class _RestrictionScreenState extends ConsumerState<RestrictionScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _logDiagnosticBlockEvent();
    });
  }

  void _logDiagnosticBlockEvent() {
    try {
      final controller = ref.read(enforcementControllerProvider.notifier);
      final health =
          ref.read(enforcementHealthControllerProvider).value ??
          EnforcementHealth.statusUnconfirmed;
      final activeTask = controller.currentActiveTask;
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

  @override
  Widget build(BuildContext context) {
    final controller = ref.watch(enforcementControllerProvider.notifier);
    final userStatus = ref.watch(userEnforcementStatusProvider);

    final activeTask = controller.currentActiveTask;
    final activeOccurrence = controller.currentActiveOccurrence;

    final taskContext =
        widget.activeTaskTitle ??
        activeTask?.title ??
        'Scheduled Focus Session';

    final effectiveEndTime =
        widget.scheduledEndTime ?? activeOccurrence?.actualEndTime;
    final formattedEndTime = effectiveEndTime != null
        ? '${effectiveEndTime.hour.toString().padLeft(2, '0')}:${effectiveEndTime.minute.toString().padLeft(2, '0')}'
        : null;

    final statusIndicatorType = switch (userStatus) {
      UserEnforcementStatus.protectionActive => StatusType.active,
      UserEnforcementStatus.noRestrictionScheduled => StatusType.pending,
      UserEnforcementStatus.permissionRequired => StatusType.warning,
      UserEnforcementStatus.recoveryNeeded => StatusType.error,
      UserEnforcementStatus.protectionStatusUnknown => StatusType.unknown,
    };

    final isDegraded =
        userStatus == UserEnforcementStatus.permissionRequired ||
        userStatus == UserEnforcementStatus.recoveryNeeded;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          context.go('/home');
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: ResponsiveLayout(
          padding: AppSpacing.paddingLg,
          child: Center(
            child: SingleChildScrollView(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const SizedBox(height: AppSpacing.md),
                        Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            color: AppColors.warning.withValues(alpha: 0.15),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.block_outlined,
                            size: 40,
                            color: AppColors.warning,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        const Text(
                          'Application Restricted',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          widget.blockedPackage,
                          key: const Key('restricted_package_name_text'),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.warning,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // Protection Status Pill
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: AppSpacing.xs,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: AppColors.border.withValues(alpha: 0.6),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              StatusIndicator(
                                key: const Key(
                                  'restricted_protection_status_indicator',
                                ),
                                label: userStatus.label.toUpperCase(),
                                status: statusIndicatorType,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // Task Context & Scheduled End Time
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: AppSpacing.sm,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.school_outlined,
                                    size: 18,
                                    color: AppColors.accent,
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    child: Text(
                                      'Restricted during active session: $taskContext',
                                      key: const Key(
                                        'restricted_task_context_text',
                                      ),
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (formattedEndTime != null) ...[
                                const SizedBox(height: AppSpacing.xs),
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.access_time_outlined,
                                      size: 16,
                                      color: AppColors.textSecondary,
                                    ),
                                    const SizedBox(width: AppSpacing.sm),
                                    Text(
                                      'Scheduled until $formattedEndTime',
                                      key: const Key(
                                        'restricted_scheduled_end_time_text',
                                      ),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // Short explanation of the restriction
                        const Text(
                          'This app has been restricted to protect your study focus according to your active schedule.',
                          key: Key('restricted_explanation_text'),
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                            height: 1.4,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // Permission-recovery guidance if degraded or disabled
                        if (isDegraded) ...[
                          Container(
                            key: const Key('restricted_recovery_guidance_card'),
                            padding: const EdgeInsets.all(AppSpacing.md),
                            decoration: BoxDecoration(
                              color: AppColors.warning.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: AppColors.warning.withValues(alpha: 0.4),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.warning_amber_rounded,
                                      color: AppColors.warning,
                                      size: 18,
                                    ),
                                    const SizedBox(width: AppSpacing.xs),
                                    Text(
                                      userStatus.label,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.warning,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                const Text(
                                  'Operating system enforcement capability requires attention. In-app planning locks remain active, but strict blocking is paused.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                    height: 1.3,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                AppButton.primary(
                                  key: const Key(
                                    'restriction_recovery_settings_button',
                                  ),
                                  label: 'Open Accessibility Settings',
                                  icon: const Icon(Icons.settings, size: 16),
                                  onPressed: () => ref
                                      .read(
                                        enforcementHealthControllerProvider
                                            .notifier,
                                      )
                                      .requestAccessibilitySettings(),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                        ],

                        const SizedBox(height: AppSpacing.sm),
                        AppButton.primary(
                          key: const Key('restriction_return_home_button'),
                          label: 'Return to Focus Dashboard',
                          icon: const Icon(Icons.arrow_back, size: 18),
                          onPressed: () => context.go('/home'),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        AppButton.secondary(
                          key: const Key('restriction_view_agenda_button'),
                          label: 'View Schedule',
                          icon: const Icon(
                            Icons.calendar_month_outlined,
                            size: 18,
                          ),
                          onPressed: () => context.push('/agenda'),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        AppButton.secondary(
                          key: const Key('restriction_emergency_access_button'),
                          label: 'Emergency Access',
                          icon: const Icon(
                            Icons.warning_amber_rounded,
                            size: 18,
                            color: AppColors.error,
                          ),
                          onPressed: _showEmergencyAccessDialog,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showEmergencyAccessDialog() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          key: const Key('emergency_access_dialog'),
          backgroundColor: AppColors.surface,
          title: const Row(
            children: [
              Icon(
                Icons.warning_amber_rounded,
                color: AppColors.error,
                size: 24,
              ),
              SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Emergency Access',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          content: const Text(
            'Emergency access immediately suspends all application restrictions for 30 minutes. This does not consume your daily override allowance, but an auditable event is recorded locally.\n\nUse only for urgent communications or essential needs.',
            style: TextStyle(
              fontSize: 14,
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
          actions: [
            TextButton(
              key: const Key('emergency_access_cancel_button'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              key: const Key('emergency_access_confirm_button'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.error,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Activate Access'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    try {
      await ref
          .read(emergencyControllerProvider.notifier)
          .activateEmergencyAccess();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Emergency access active for 30 minutes.'),
          backgroundColor: AppColors.surface,
        ),
      );
      try {
        context.go('/home');
      } catch (_) {}
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to activate emergency access: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }
}
