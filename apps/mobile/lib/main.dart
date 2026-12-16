import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'app/router/app_router.dart';
import 'core/config/api_config.dart';
import 'core/errors/failures.dart';
import 'core/logging/app_logger.dart';
import 'core/platform/capability_status.dart';
import 'core/providers/platform_providers.dart';
import 'features/auth/presentation/controllers/auth_controller.dart';
import 'features/enforcement/presentation/controllers/enforcement_controller.dart';
import 'features/enforcement/presentation/controllers/enforcement_health_controller.dart';
import 'features/enforcement/presentation/controllers/lockdown_controller.dart';
import 'features/enforcement/presentation/widgets/enforcement_health_banner.dart';
import 'features/movement/presentation/controllers/movement_tracking_controller.dart';
import 'features/onboarding/presentation/controllers/onboarding_controller.dart';
import 'features/planning/presentation/controllers/daily_plan_controller.dart';
import 'features/settings/presentation/account_lifecycle_section.dart';
import 'features/settings/presentation/appearance_settings_section.dart';
import 'features/settings/presentation/deadline_settings_section.dart';
import 'features/sync/presentation/controllers/sync_state_controller.dart';
import 'features/tasks/data/services/task_notification_service.dart';
import 'features/tasks/domain/entities/task_entity.dart';
import 'features/tasks/presentation/controllers/task_list_controller.dart';
import 'shared/layout/keyboard_dismiss_wrapper.dart';
import 'shared/layout/responsive_layout.dart';
import 'shared/theme/app_colors.dart';
import 'shared/theme/app_spacing.dart';
import 'shared/theme/app_theme.dart';
import 'shared/theme/theme_controller.dart';
import 'shared/widgets/app_button.dart';
import 'shared/widgets/app_card.dart';
import 'shared/widgets/app_state_views.dart';
import 'shared/widgets/app_text_field.dart';
import 'shared/widgets/section_heading.dart';
import 'shared/widgets/status_indicator.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Load environment configuration
  // Debug/profile: Try to load from assets/.env for local development
  // Production: Use --dart-define API_BASE_URL (asset is not bundled)
  if (kDebugMode || kProfileMode) {
    try {
      await dotenv.load(fileName: 'assets/.env');
    } catch (e) {
      // Missing .env is acceptable in development - use defaults
      AppLogger.instance.warning('Could not load assets/.env file: $e');
    }
  }

  // Validate API URL for production
  const isProd = !kDebugMode && !kProfileMode;
  final apiUrl = resolveApiBaseUrl();

  if (isProd) {
    final validation = validateProductionApiUrl(apiUrl);
    if (!validation.isValid) {
      // Show error screen for invalid production config
      runApp(
        MaterialApp(
          home: Scaffold(
            backgroundColor: Colors.black,
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      color: Colors.red,
                      size: 64,
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'Configuration Error',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Production API_URL is not configured correctly.\n\n'
                      '${validation.failureReason}\n\n'
                      'Set API_BASE_URL via --dart-define or environment variable.',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 16,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      return;
    }
  }

  // Intercept framework-level widget and layout exceptions
  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
    debugPrint('=== [FLUTTER FRAMEWORK ERROR] ===');
    debugPrint(details.exceptionAsString());
    if (details.stack != null) {
      debugPrint('Stack trace:\n${details.stack}');
    }
    AppLogger.instance.error(
      'Flutter framework error: ${details.exception}',
      details.exception,
      details.stack,
    );
  };

  // Intercept asynchronous platform errors globally to prevent engine teardown / black screen
  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    debugPrint('=== [UNHANDLED ASYNC/PLATFORM ERROR] ===');
    debugPrint('Error: $error');
    debugPrint('Stack trace:\n$stack');
    AppLogger.instance.error('Unhandled async error: $error', error, stack);
    return true; // Prevents process crash
  };

  // Replace default red/black crash screen with a styled safe fallback widget
  ErrorWidget.builder = (FlutterErrorDetails details) {
    debugPrint('=== [WIDGET BUILD ERROR] ===');
    debugPrint(details.exceptionAsString());
    if (details.stack != null) {
      debugPrint('Stack trace:\n${details.stack}');
    }
    return Material(
      color: AppColors.background,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, color: AppColors.error, size: 48),
              const SizedBox(height: AppSpacing.sm),
              const Text(
                'Something went wrong',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                details.exception.toString(),
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
                textAlign: TextAlign.center,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  };

  // Initialize background notification service
  try {
    final notificationService = TaskNotificationService();
    await notificationService.initialize();
    await notificationService.requestPermissions();
  } catch (e, st) {
    AppLogger.instance.error(
      'Failed to initialize notification service during startup: $e',
      e,
      st,
    );
  }

  AppLogger.instance.info('Starting OKOA SEM application...');

  runApp(const ProviderScope(child: OkoaSemApp()));
}

/// Root widget of the OKOA SEM mobile application.
class OkoaSemApp extends ConsumerStatefulWidget {
  const OkoaSemApp({super.key});

  @override
  ConsumerState<OkoaSemApp> createState() => _OkoaSemAppState();
}

class _OkoaSemAppState extends ConsumerState<OkoaSemApp>
    with WidgetsBindingObserver {
  StreamSubscription<String>? _appBlockedSubscription;
  bool _initialBootstrapComplete = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    // Listen to native app blocked / task start events in real time
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Ensure persistent autonomous enforcement foreground service is running
      try {
        ref.read(enforcementPlatformServiceProvider).startForegroundService();
      } catch (_) {}

      // Initialize offline-to-online sync lifecycle coordinator
      () async {
        try {
          await ref.read(syncLifecycleCoordinatorProvider).initialize();
        } catch (e) {
          AppLogger.instance.warning(
            'Could not initialize sync coordinator: $e',
          );
        }
      }();

      _appBlockedSubscription = ref
          .read(enforcementPlatformServiceProvider)
          .appBlockedStream
          .listen((blockedPkg) async {
            if (!mounted) return;
            await ref.read(lockdownControllerProvider.notifier).reevaluate();
            if (!mounted) return;
            if (ref.read(lockdownControllerProvider).value == true) {
              return;
            }
            final pkg = blockedPkg.isNotEmpty ? blockedPkg : 'Application';
            final allowed = await ref
                .read(enforcementControllerProvider.notifier)
                .revalidateRestrictionTrigger(blockedPackage: pkg);
            if (!mounted || !allowed) return;

            final router = ref.read(appRouterProvider);
            final currentUri = router.routerDelegate.currentConfiguration.uri;
            if (currentUri.path == '/restricted' &&
                currentUri.queryParameters['package'] == pkg) {
              return;
            }
            AppLogger.instance.info(
              'Enforcement interruption received: navigating to /restricted?package=$pkg',
            );
            router.go('/restricted?package=$pkg');
          });
    });
  }

  @override
  void dispose() {
    _appBlockedSubscription?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      AppLogger.instance.info(
        'App resumed: reconciling daily planning deadlines, enforcement, and movement tracking...',
      );
      try {
        ref.read(enforcementPlatformServiceProvider).startForegroundService();
      } catch (_) {}
      ref.invalidate(dailyPlanControllerProvider);
      unawaited(ref.read(lockdownControllerProvider.notifier).reevaluate());
      ref.read(enforcementControllerProvider.notifier).refreshEnforcement();
      ref.read(enforcementHealthControllerProvider.notifier).checkHealth();
      ref.read(movementTrackingControllerProvider.notifier).reconcileOnResume();

      // Check for any blocked package caught by native accessibility service
      ref.read(enforcementPlatformServiceProvider).getLatestBlockedPackage().then((
        blockedPkg,
      ) async {
        if (blockedPkg != null && blockedPkg.isNotEmpty && mounted) {
          await ref.read(lockdownControllerProvider.notifier).reevaluate();
          if (!mounted) return;
          if (ref.read(lockdownControllerProvider).value == true) {
            return;
          }
          final allowed = await ref
              .read(enforcementControllerProvider.notifier)
              .revalidateRestrictionTrigger(blockedPackage: blockedPkg);
          if (!mounted || !allowed) return;

          final router = ref.read(appRouterProvider);
          final currentUri = router.routerDelegate.currentConfiguration.uri;
          if (currentUri.path == '/restricted' &&
              currentUri.queryParameters['package'] == blockedPkg) {
            return;
          }
          AppLogger.instance.info(
            'Resumed with blocked package: navigating to /restricted?package=$blockedPkg',
          );
          router.go('/restricted?package=$blockedPkg');
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(enforcementControllerProvider);
    ref.watch(lockdownControllerProvider);
    final themeAsync = ref.watch(themeControllerProvider);
    final authAsync = ref.watch(authControllerProvider);
    final onboardingAsync = ref.watch(onboardingControllerProvider);

    final isBootstrapping =
        themeAsync.isLoading ||
        authAsync.isLoading ||
        onboardingAsync.isLoading;

    // Show anti-flash canvas only during initial cold-start bootstrap so
    // active login/register/logout submissions do not unmount the active route.
    if (!_initialBootstrapComplete) {
      if (isBootstrapping) {
        return const MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            key: Key('startup_anti_flash_canvas'),
            backgroundColor: AppColors.background,
            body: SizedBox.expand(),
          ),
        );
      }
      _initialBootstrapComplete = true;
    }

    final accentColor = themeAsync.value ?? AppColors.accent;
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'OKOA SEM',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme(accentColor),
      routerConfig: router,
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
    extends ConsumerState<Phase3IntegrationScreen>
    with WidgetsBindingObserver {
  String _platformStatusMessage = 'Capability status not checked yet';
  CapabilityStatus? _lastCapabilityStatus;
  StreamSubscription<String>? _blockedAppSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _blockedAppSub = ref
          .read(enforcementPlatformServiceProvider)
          .appBlockedStream
          .listen((pkg) {
            if (mounted) {
              context.push('/restricted?package=$pkg');
            }
          });
    });
  }

  @override
  void dispose() {
    _blockedAppSub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      AppLogger.instance.info(
        'App resumed: reconciling daily planning deadlines, enforcement, and movement tracking...',
      );
      try {
        ref.read(enforcementPlatformServiceProvider).startForegroundService();
      } catch (_) {}
      ref.invalidate(dailyPlanControllerProvider);
      ref.read(enforcementControllerProvider.notifier).refreshEnforcement();
      ref.read(enforcementHealthControllerProvider.notifier).checkHealth();
      ref.read(movementTrackingControllerProvider.notifier).reconcileOnResume();
    }
  }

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
          _lastCapabilityStatus = status;
          _platformStatusMessage =
              'Accessibility Service: ${status.name.toUpperCase()}';
        });

        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            SnackBar(
              content: Text('Capability: ${status.name.toUpperCase()}'),
              backgroundColor: status == CapabilityStatus.supported
                  ? AppColors.success
                  : AppColors.warning,
            ),
          );
      }
    } catch (e, st) {
      AppLogger.instance.error('Failed checking platform capability', e, st);
      if (mounted) {
        setState(() {
          _lastCapabilityStatus = CapabilityStatus.failed;
          _platformStatusMessage = 'Error checking capability';
        });
      }
    }
  }

  void _triggerSimulatedFailure() {
    final isDev = ref.read(isDevelopmentModeProvider);
    if (!isDev) {
      AppLogger.instance.warning(
        'Simulated failure trigger blocked: developer testing tools are disabled in production builds.',
      );
      return;
    }

    try {
      // Deliberately simulate an unexpected failure to test error boundary & logging
      const failure = DatabaseFailure(
        'Deliberate test failure: disk write failure simulated.',
        'SQLITE_BUSY',
      );

      AppLogger.instance.warning(
        'Simulated error triggered by developer: ${failure.message}',
        failure.error,
      );

      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text('Handled Failure: ${failure.message}'),
            backgroundColor: AppColors.error,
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
          backgroundColor: AppColors.surfaceElevated,
          title: const Text('Add Test Task'),
          content: SingleChildScrollView(
            child: Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(dialogContext).viewInsets.bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppTextField(
                    key: const Key('task_title_input'),
                    controller: titleController,
                    autofocus: true,
                    labelText: 'Task Title',
                    hintText: 'e.g., Study Clean Architecture',
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppTextField(
                    key: const Key('task_description_input'),
                    controller: descriptionController,
                    labelText: 'Description',
                    hintText: 'e.g., Review Phase 3 repositories',
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              key: const Key('dialog_save_task_button'),
              onPressed: () async {
                final title = titleController.text.trim();
                final description = descriptionController.text.trim();
                if (title.isNotEmpty) {
                  await ref
                      .read(taskListControllerProvider.notifier)
                      .addTask(
                        title,
                        description,
                        TaskType.time,
                        restrictedApps: const ['com.example.distraction'],
                        durationMinutes: 30,
                      );
                }
                if (dialogContext.mounted) {
                  Navigator.of(dialogContext).pop();
                }
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
  }

  StatusType _mapStatusToType(CapabilityStatus? status) {
    if (status == null) return StatusType.unknown;
    return switch (status) {
      CapabilityStatus.supported => StatusType.active,
      CapabilityStatus.permissionRequired => StatusType.warning,
      CapabilityStatus.permissionDenied ||
      CapabilityStatus.unsupported ||
      CapabilityStatus.failed => StatusType.error,
      CapabilityStatus.unknown => StatusType.unknown,
    };
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(enforcementControllerProvider);
    ref.watch(enforcementHealthControllerProvider);
    final isDev = ref.watch(isDevelopmentModeProvider);
    final taskListAsync = ref.watch(taskListControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('OKOA SEM — Phase 3 Foundation'),
        actions: [
          IconButton(
            key: const Key('open_tasks_screen_button'),
            icon: const Icon(Icons.task_alt),
            tooltip: 'Manage Tasks',
            onPressed: () => context.push('/tasks'),
          ),
          IconButton(
            key: const Key('open_agenda_screen_button'),
            icon: const Icon(Icons.calendar_month_outlined),
            tooltip: 'Upcoming Agenda',
            onPressed: () => context.push('/agenda'),
          ),
          IconButton(
            key: const Key('open_planning_screen_button'),
            icon: const Icon(Icons.today_outlined),
            tooltip: "Tomorrow's Plan",
            onPressed: () => context.push('/planning'),
          ),
          IconButton(
            key: const Key('open_permissions_screen_button'),
            icon: const Icon(Icons.shield_outlined),
            tooltip: 'Enforcement Permissions',
            onPressed: () => context.push('/permissions'),
          ),
          IconButton(
            key: const Key('home_logout_button'),
            icon: const Icon(Icons.logout),
            tooltip: 'Logout',
            onPressed: () => ref.read(authControllerProvider.notifier).logout(),
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Reload Tasks',
            onPressed: () =>
                ref.read(taskListControllerProvider.notifier).loadTasks(),
          ),
        ],
      ),
      body: KeyboardDismissWrapper(
        child: ResponsiveLayout(
          padding: AppSpacing.paddingLg,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Controls Card using AppCard
                AppCard(
                  padding: AppSpacing.paddingMd,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SectionHeading(
                        title: 'Integration Controls',
                        trailing: _lastCapabilityStatus != null
                            ? StatusIndicator(
                                label: _lastCapabilityStatus!.name,
                                status: _mapStatusToType(_lastCapabilityStatus),
                              )
                            : null,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        _platformStatusMessage,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        children: [
                          Expanded(
                            child: AppButton.primary(
                              key: const Key('check_platform_button'),
                              onPressed: _checkPlatformCapability,
                              icon: const Icon(Icons.security, size: 18),
                              label: 'Check Platform',
                            ),
                          ),
                          if (isDev) ...[
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: AppButton.secondary(
                                key: const Key('trigger_failure_button'),
                                onPressed: _triggerSimulatedFailure,
                                icon: const Icon(
                                  Icons.bug_report,
                                  size: 18,
                                  color: AppColors.error,
                                ),
                                label: 'Simulate Error (Dev Test)',
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      AppButton.secondary(
                        key: const Key('manage_tasks_button'),
                        onPressed: () => context.push('/tasks'),
                        icon: const Icon(Icons.format_list_bulleted, size: 18),
                        label: 'Manage Tasks Screen',
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      AppButton.secondary(
                        key: const Key('open_agenda_button'),
                        onPressed: () => context.push('/agenda'),
                        icon: const Icon(
                          Icons.calendar_month_outlined,
                          size: 18,
                        ),
                        label: 'Upcoming Agenda Screen',
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      AppButton.primary(
                        key: const Key('prepare_tomorrow_plan_button'),
                        onPressed: () => context.push('/planning'),
                        icon: const Icon(
                          Icons.assignment_turned_in_outlined,
                          size: 18,
                        ),
                        label: "Prepare Tomorrow's Plan",
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      AppButton.secondary(
                        key: const Key('open_movement_screen_button'),
                        onPressed: () => context.push('/movement'),
                        icon: const Icon(
                          Icons.directions_walk_outlined,
                          size: 18,
                        ),
                        label: 'Movement Tracking Screen',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                const AppearanceSettingsSection(),
                const SizedBox(height: AppSpacing.md),
                const DeadlineSettingsSection(),
                const SizedBox(height: AppSpacing.md),
                const AccountLifecycleSection(),
                const SizedBox(height: AppSpacing.md),
                const EnforcementHealthBanner(),
                const SizedBox(height: AppSpacing.lg),
                const SectionHeading(title: 'Persisted SQLite Tasks'),
                const SizedBox(height: AppSpacing.sm),
                // Tasks list from Drift via Riverpod
                taskListAsync.when(
                  loading: () =>
                      const AppLoadingState(message: 'Loading tasks...'),
                  error: (error, _) => AppErrorState(
                    errorMessage: error.toString(),
                    onRetry: () => ref
                        .read(taskListControllerProvider.notifier)
                        .loadTasks(),
                  ),
                  data: (tasks) {
                    if (tasks.isEmpty) {
                      return AppEmptyState(
                        title:
                            'No tasks in SQLite database.\nTap + to add one.',
                        message:
                            'Add study sessions to start active enforcement.',
                        onAction: _showAddTaskDialog,
                        actionLabel: 'Create First Task',
                      );
                    }
                    return ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      padding: EdgeInsets.only(
                        bottom: MediaQuery.of(context).viewInsets.bottom,
                      ),
                      itemCount: tasks.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppSpacing.sm),
                      itemBuilder: (context, index) {
                        final task = tasks[index];
                        return AppCard(
                          padding: AppSpacing.paddingMd,
                          child: Row(
                            children: [
                              CircleAvatar(
                                backgroundColor: Theme.of(context)
                                    .colorScheme
                                    .primary,
                                child: const Icon(
                                  Icons.check_circle_outline,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      task.title,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                      ),
                                    ),
                                    const SizedBox(height: AppSpacing.xs),
                                    Text(
                                      task.description.isEmpty
                                          ? 'Type: ${task.taskType.name}'
                                          : '${task.description} (${task.taskType.name})',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                task.createdAt
                                    .toLocal()
                                    .toString()
                                    .split('.')
                                    .first,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
      floatingActionButton: isDev
          ? FloatingActionButton(
              heroTag: 'dev_diagnostics_add_task_fab',
              key: const Key('add_task_fab'),
              tooltip: 'Add Task',
              onPressed: _showAddTaskDialog,
              child: const Icon(Icons.add),
            )
          : null,
    );
  }
}