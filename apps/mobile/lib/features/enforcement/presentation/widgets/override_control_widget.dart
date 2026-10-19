import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/time_providers.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/section_heading.dart';
import '../../../../shared/widgets/status_indicator.dart';
import '../controllers/emergency_controller.dart';
import '../controllers/override_ui_controller.dart';

/// User-facing override and emergency control center widget adhering to Spatial Dark design.
///
/// Surfaces remaining daily allowances, active override countdown timer, early-termination controls,
/// and distinctly styled emergency access buttons adhering to >= 48dp touch target standards.
class OverrideControlWidget extends ConsumerStatefulWidget {
  final Key? emergencyButtonKey;
  final VoidCallback? onOverrideGranted;
  final VoidCallback? onEmergencyGranted;

  const OverrideControlWidget({
    super.key,
    this.emergencyButtonKey,
    this.onOverrideGranted,
    this.onEmergencyGranted,
  });

  @override
  ConsumerState<OverrideControlWidget> createState() =>
      _OverrideControlWidgetState();
}

class _OverrideControlWidgetState extends ConsumerState<OverrideControlWidget> {
  Timer? _countdownTimer;

  void _syncCountdownTimer(OverrideUiState? state) {
    if (state != null && state.hasActiveOverride) {
      if (_countdownTimer == null || !_countdownTimer!.isActive) {
        _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
          if (mounted) {
            final currentState = ref.read(overrideUiControllerProvider).value;
            if (currentState != null && currentState.hasActiveOverride) {
              setState(() {});
              final timeService = ref.read(timeServiceProvider);
              if (!timeService.now().isBefore(
                currentState.activeOverride!.expiresAt,
              )) {
                _countdownTimer?.cancel();
                _countdownTimer = null;
                ref.read(overrideUiControllerProvider.notifier).refresh();
              }
            } else {
              _countdownTimer?.cancel();
              _countdownTimer = null;
            }
          }
        });
      }
    } else {
      _countdownTimer?.cancel();
      _countdownTimer = null;
    }
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _countdownTimer = null;
    super.dispose();
  }

  String _formatRemainingTime(DateTime expiresAt) {
    final now = ref.read(timeServiceProvider).now();
    final difference = expiresAt.difference(now);
    if (difference.isNegative || difference.inSeconds <= 0) {
      return '00:00 remaining';
    }
    final minutes = difference.inMinutes;
    final seconds = difference.inSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')} remaining';
  }

  @override
  Widget build(BuildContext context) {
    final overrideStateAsync = ref.watch(overrideUiControllerProvider);
    _syncCountdownTimer(overrideStateAsync.value);

    return overrideStateAsync.when(
      loading: () => const AppCard(
        key: Key('override_control_card'),
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.md),
          child: Center(
            child: SizedBox(
              height: 24,
              width: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        ),
      ),
      error: (error, _) => AppCard(
        key: const Key('override_control_card'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeading(
              title: 'Session Overrides',
              description: 'Unable to load override state.',
            ),
            const SizedBox(height: AppSpacing.sm),
            AppButton.secondary(
              label: 'Retry',
              onPressed: () =>
                  ref.read(overrideUiControllerProvider.notifier).refresh(),
            ),
          ],
        ),
      ),
      data: (state) {
        final hasActive = state.hasActiveOverride;
        final activeOverride = state.activeOverride;

        final allowanceStatusType = state.isAllowanceExhausted
            ? StatusType.error
            : (state.remainingDailyAllowance == state.maxDailyAllowance
                  ? StatusType.active
                  : StatusType.pending);

        final allowanceStatusLabel = state.isAllowanceExhausted
            ? 'EXHAUSTED'
            : '${state.remainingDailyAllowance}/${state.maxDailyAllowance} AVAILABLE';

        return AppCard(
          key: const Key('override_control_card'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionHeading(
                title: 'Session Overrides',
                description: 'Pause restrictions temporarily for study needs or break-glass emergencies.',
                trailing: StatusIndicator(
                  key: const Key('override_allowance_indicator'),
                  label: allowanceStatusLabel,
                  status: allowanceStatusType,
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // Allowance Counter Box
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: AppColors.border.withValues(alpha: 0.6),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      state.isAllowanceExhausted
                          ? Icons.block_outlined
                          : Icons.hourglass_top_outlined,
                      size: 20,
                      color: state.isAllowanceExhausted
                          ? AppColors.error
                          : AppColors.accent,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Daily Allowance: ${state.allowanceLabel}',
                            key: const Key('override_allowance_counter'),
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Max 2 ordinary overrides (30 min each) per calendar day.',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: AppSpacing.md),

              // Active Override Countdown Banner
              if (hasActive && activeOverride != null) ...[
                Container(
                  key: const Key('override_countdown_section'),
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color:
                        (activeOverride.isEmergency
                                ? AppColors.error
                                : AppColors.accent)
                            .withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color:
                          (activeOverride.isEmergency
                                  ? AppColors.error
                                  : AppColors.accent)
                              .withValues(alpha: 0.5),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          StatusIndicator(
                            label: activeOverride.isEmergency
                                ? 'EMERGENCY ACTIVE'
                                : 'OVERRIDE ACTIVE',
                            status: StatusType.warning,
                          ),
                          Text(
                            _formatRemainingTime(activeOverride.expiresAt),
                            key: const Key('override_countdown_text'),
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Reason: ${activeOverride.reason}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      AppButton.secondary(
                        key: const Key('override_end_early_button'),
                        label: 'End Override Early',
                        icon: const Icon(Icons.stop_circle_outlined, size: 18),
                        onPressed: _confirmEndOverrideEarly,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
              ] else ...[
                // Ordinary Override Trigger
                AppButton.primary(
                  key: const Key('request_override_button'),
                  label: 'Request Temporary Override',
                  icon: const Icon(Icons.timelapse_outlined, size: 18),
                  isDisabled: !state.canRequestOverride,
                  onPressed: state.canRequestOverride
                      ? _showRequestOverrideDialog
                      : null,
                ),
                const SizedBox(height: AppSpacing.sm),
              ],

              // Distinct Emergency Access Trigger
              Theme(
                data: Theme.of(context).copyWith(
                  colorScheme: Theme.of(context).colorScheme.copyWith(
                    primary: AppColors.error,
                    outline: AppColors.error.withValues(alpha: 0.6),
                  ),
                ),
                child: AppButton.secondary(
                  key:
                      widget.emergencyButtonKey ??
                      const Key('override_emergency_access_button'),
                  label: 'Emergency Access',
                  icon: const Icon(
                    Icons.warning_amber_rounded,
                    size: 18,
                    color: AppColors.error,
                  ),
                  onPressed: _showEmergencyAccessDialog,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _showRequestOverrideDialog() async {
    final reasonController = TextEditingController(
      text: 'Academic study material',
    );

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          key: const Key('request_override_dialog'),
          backgroundColor: AppColors.surface,
          title: const Row(
            children: [
              Icon(Icons.timelapse_outlined, color: AppColors.accent, size: 24),
              SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Request Temporary Override',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'This will pause all application restrictions for 30 minutes and consume 1 of your 2 daily allowance slots.\n\nPlease state your reason:',
                style: TextStyle(
                  fontSize: 14,
                  color: AppColors.textSecondary,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                key: const Key('request_override_reason_field'),
                controller: reasonController,
                decoration: const InputDecoration(
                  labelText: 'Reason for Override',
                  hintText: 'e.g. Need access to lecture materials',
                  border: OutlineInputBorder(),
                ),
                style: const TextStyle(color: AppColors.textPrimary),
              ),
            ],
          ),
          actions: [
            TextButton(
              key: const Key('request_override_cancel_button'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              key: const Key('request_override_confirm_button'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.accent,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Confirm Override'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    try {
      await ref
          .read(overrideUiControllerProvider.notifier)
          .requestOverride(reason: reasonController.text);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Temporary override active for 30 minutes.'),
          backgroundColor: AppColors.surface,
        ),
      );
      widget.onOverrideGranted?.call();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to request override: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Future<void> _confirmEndOverrideEarly() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          key: const Key('end_override_dialog'),
          backgroundColor: AppColors.surface,
          title: const Text(
            'End Override Early?',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          content: const Text(
            'Ending your override early will immediately re-engage your schedule restrictions. Under the daily allowance rule, the consumed slot is not restored.',
            style: TextStyle(color: AppColors.textSecondary),
          ),
          actions: [
            TextButton(
              key: const Key('end_override_cancel_button'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Keep Active'),
            ),
            ElevatedButton(
              key: const Key('end_override_confirm_button'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.error,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('End Override'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    try {
      await ref
          .read(overrideUiControllerProvider.notifier)
          .cancelActiveOverride();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Override ended. Restrictions re-engaged.'),
          backgroundColor: AppColors.surface,
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to end override: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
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
      await ref.read(overrideUiControllerProvider.notifier).refresh();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Emergency access active for 30 minutes.'),
          backgroundColor: AppColors.surface,
        ),
      );
      widget.onEmergencyGranted?.call();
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
