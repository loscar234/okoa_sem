import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/logging/app_logger.dart';
import '../../core/providers/platform_providers.dart';
import '../../features/auth/presentation/controllers/auth_controller.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/forgot_password_screen.dart';
import '../../features/auth/presentation/screens/reset_password_screen.dart';
import '../../features/auth/presentation/screens/register_screen.dart';
import '../../features/dashboard/presentation/screens/home_screen.dart';
import '../../features/enforcement/presentation/controllers/enforcement_controller.dart';
import '../../features/enforcement/presentation/controllers/lockdown_controller.dart';
import '../../features/enforcement/presentation/screens/focus_dashboard_screen.dart';
import '../../features/enforcement/presentation/screens/lockdown_screen.dart';
import '../../features/enforcement/presentation/screens/restriction_screen.dart';
import '../../features/movement/presentation/screens/movement_progress_screen.dart';
import '../../features/onboarding/presentation/controllers/onboarding_controller.dart';
import '../../features/onboarding/presentation/screens/onboarding_screen.dart';
import '../../features/permissions/presentation/screens/permission_education_screen.dart';
import '../../features/planning/presentation/screens/daily_planning_screen.dart';
import '../../features/payments/presentation/payment_screen.dart';
import '../../features/schedules/presentation/screens/agenda_screen.dart';
import '../../features/schedules/presentation/screens/one_time_schedule_screen.dart';
import '../../features/schedules/presentation/screens/recurring_schedule_screen.dart';
import '../../features/schedules/presentation/screens/schedule_detail_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/tasks/domain/entities/task_entity.dart';
import '../../features/tasks/presentation/screens/task_form_screen.dart';
import '../../features/tasks/presentation/screens/task_list_screen.dart';
import '../../main.dart';
import '../../shared/widgets/app_shell_scaffold.dart';

/// Listenable that triggers GoRouter redirect re-evaluation whenever
/// onboarding, authentication, or the 7:00 AM lockdown state changes.
class RouterNotifier extends ChangeNotifier {
  final Ref _ref;

  RouterNotifier(this._ref) {
    _ref.listen(onboardingControllerProvider, (_, _) => notifyListeners());
    _ref.listen(authControllerProvider, (_, _) => notifyListeners());
    _ref.listen(lockdownControllerProvider, (_, _) => notifyListeners());
    _ref.listen(enforcementControllerProvider, (_, _) => notifyListeners());
  }
}

/// Provider exposing the declarative [GoRouter] instance with authentication,
/// onboarding, and 7:00 AM planning enforcement guards.
final appRouterProvider = Provider<GoRouter>((ref) {
  final notifier = RouterNotifier(ref);

  final router = GoRouter(
    initialLocation: '/home',
    refreshListenable: notifier,
    routes: [
      GoRoute(path: '/', redirect: (context, state) => '/home'),

      // 5-Tab Primary Shell Navigation
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AppShellScaffold(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/tasks',
                builder: (context, state) => const TaskListScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/agenda',
                builder: (context, state) => const AgendaScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/focus',
                builder: (context, state) => const FocusDashboardScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/settings',
                builder: (context, state) => const SettingsScreen(),
              ),
            ],
          ),
        ],
      ),

      // Developer & Diagnostic Integration Screen
      GoRoute(
        path: '/diagnostics',
        builder: (context, state) => const Phase3IntegrationScreen(),
      ),

      // Onboarding & Authentication
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/reset-password',
        builder: (context, state) {
          final email = state.extra as String? ?? '';
          return ResetPasswordScreen(email: email);
        },
      ),
      GoRoute(
        path: '/permissions',
        builder: (context, state) => const PermissionEducationScreen(),
      ),

      // 7:00 AM Enforcement Screen
      GoRoute(
        path: '/locked',
        builder: (context, state) => const LockdownScreen(),
      ),

      // Sub-routes & Workflow Screens
      GoRoute(
        path: '/tasks/new',
        builder: (context, state) =>
            TaskFormScreen(templateId: state.uri.queryParameters['templateId']),
      ),
      GoRoute(
        path: '/tasks/edit/:id',
        builder: (context, state) =>
            TaskFormScreen(taskId: state.pathParameters['id']),
      ),
      GoRoute(
        path: '/schedules/new/one-time',
        builder: (context, state) => OneTimeScheduleScreen(
          preselectedTaskId: state.uri.queryParameters['taskId'],
        ),
      ),
      GoRoute(
        path: '/schedules/new/recurring',
        builder: (context, state) => RecurringScheduleScreen(
          preselectedTaskId: state.uri.queryParameters['taskId'],
        ),
      ),
      GoRoute(
        path: '/planning',
        builder: (context, state) => const DailyPlanningScreen(),
      ),
      GoRoute(
        path: '/schedule/:id',
        builder: (context, state) =>
            ScheduleDetailScreen(occurrenceId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/payments/:occurrenceId',
        builder: (context, state) =>
            PaymentScreen(occurrenceId: state.pathParameters['occurrenceId']!),
      ),
      GoRoute(
        path: '/restricted',
        builder: (context, state) {
          final extraTask = state.extra as TaskEntity?;
          final packageName =
              state.uri.queryParameters['package'] ?? 'Application';
          final taskTitle =
              state.uri.queryParameters['task'] ?? extraTask?.title;
          return RestrictionScreen(
            blockedPackage: packageName,
            activeTaskTitle: taskTitle,
            activeTask: extraTask,
          );
        },
      ),
      GoRoute(
        path: '/movement',
        builder: (context, state) {
          final occurrenceId = state.uri.queryParameters['occurrenceId'];
          final taskTitle = state.uri.queryParameters['taskTitle'];
          final scheduleWindow = state.uri.queryParameters['scheduleWindow'];
          return MovementProgressScreen(
            occurrenceId: occurrenceId,
            taskTitle: taskTitle,
            scheduleWindow: scheduleWindow,
          );
        },
      ),
    ],
    redirect: (BuildContext context, GoRouterState state) {
      final onboardingAsync = ref.read(onboardingControllerProvider);
      final authAsync = ref.read(authControllerProvider);
      // a) If onboarding or auth is still initializing/loading, wait
      if (onboardingAsync.isLoading || authAsync.isLoading) {
        return null;
      }

      final isOnboardingCompleted = onboardingAsync.value ?? false;
      final user = authAsync.value;

      final location = state.uri.path;

      final isOnboardingRoute = location == '/onboarding';
      final isAuthRoute =
          location == '/login' ||
          location == '/register' ||
          location == '/forgot-password' ||
          location == '/reset-password';

      // Exception: The user must be able to create a task or schedule to escape the lock
      final isEscapeRoute =
          location.startsWith('/tasks') ||
          location.startsWith('/schedules') ||
          location == '/planning' ||
          location == '/locked';

      // b) If onboarding is false, force redirect to /onboarding
      if (!isOnboardingCompleted) {
        return isOnboardingRoute ? null : '/onboarding';
      }

      // If onboarding is completed and user is on /onboarding, navigate out
      if (isOnboardingRoute) {
        return user != null ? '/home' : '/login';
      }

      // c) If onboarding is true but auth has no user, force redirect to /login
      if (user == null) {
        return isAuthRoute ? null : '/login';
      }

      // d) If user is logged in, wait for lockdown state if still loading
      final lockdownAsync = ref.read(lockdownControllerProvider);
      if (lockdownAsync.isLoading) {
        return null;
      }

      final isLocked = lockdownAsync.value ?? false;

      // If user is logged in, but isLocked is true, trap them in /locked
      if (isLocked) {
        // Only allow them on the locked screen or the task creation screen
        if (!isEscapeRoute) {
          return '/locked';
        }
        return null;
      }

      // Active application restriction must resolve to the existing restriction wall.
      final enforcementAsync = ref.read(enforcementControllerProvider);
      final enforcementResult = enforcementAsync.value;
      final hasActiveRestriction = enforcementResult?.hasRestrictions ?? false;
      if (hasActiveRestriction &&
          location != '/restricted' &&
          !location.startsWith('/payments')) {
        final pkg =
            (enforcementResult != null &&
                enforcementResult.restrictedApps.isNotEmpty)
            ? enforcementResult.restrictedApps.first
            : 'Application';
        return '/restricted?package=$pkg';
      }

      // e) If onboarding is true, auth has a user, and NO lock is active
      if (isAuthRoute || location == '/locked') {
        return '/home'; // Prevent access to auth or lock screens if they shouldn't be there
      }

      // Allow access to requested route (e.g. /home, /permissions)
      return null;
    },
  );

  Future<void> navigateToRestriction(String blockedPackage) async {
    if (blockedPackage.isEmpty) return;
    try {
      await ref.read(lockdownControllerProvider.notifier).reevaluate();
      if (ref.read(lockdownControllerProvider).value == true) {
        AppLogger.instance.info(
          'navigateToRestriction suppressed for $blockedPackage: unplanned-day lockdown is active.',
        );
        return;
      }

      final allowed = await ref
          .read(enforcementControllerProvider.notifier)
          .revalidateRestrictionTrigger(blockedPackage: blockedPackage);
      if (!allowed) {
        AppLogger.instance.info(
          'navigateToRestriction suppressed for $blockedPackage: no active eligible occurrence/task.',
        );
        return;
      }

      final currentUri = router.routerDelegate.currentConfiguration.uri;
      if (currentUri.path == '/restricted' &&
          currentUri.queryParameters['package'] == blockedPackage) {
        return;
      }
      AppLogger.instance.info(
        'navigateToRestriction: navigating to /restricted?package=$blockedPackage',
      );
      router.go('/restricted?package=$blockedPackage');
    } catch (e, st) {
      AppLogger.instance.error('Failed to navigate to restriction: $e', e, st);
    }
  }

  try {
    final sub = ref
        .read(enforcementPlatformServiceProvider)
        .appBlockedStream
        .listen((blockedPackage) {
          navigateToRestriction(blockedPackage);
        });

    ref.onDispose(() {
      sub.cancel();
    });
  } catch (_) {}

  WidgetsBinding.instance.addPostFrameCallback((_) async {
    try {
      final pending = await ref
          .read(enforcementPlatformServiceProvider)
          .getLatestBlockedPackage();
      if (pending != null && pending.isNotEmpty) {
        await navigateToRestriction(pending);
      }
    } catch (_) {}
  });

  return router;
});
