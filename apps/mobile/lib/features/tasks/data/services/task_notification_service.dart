import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../../../../core/logging/app_logger.dart';
import '../../../enforcement/data/enforcement_platform_service.dart';
import '../../../enforcement/domain/services/enforcement_policy_engine.dart';
import '../../domain/entities/task_entity.dart';

/// Service responsible for scheduling and managing exact local notifications
/// that warn students 1 minute prior to task start times, as well as triggering
/// system-level full-screen enforcement alerts at the exact start timestamp.
class TaskNotificationService {
  static final TaskNotificationService _instance =
      TaskNotificationService._internal();

  factory TaskNotificationService({
    FlutterLocalNotificationsPlugin? notificationsPlugin,
  }) {
    if (notificationsPlugin != null) {
      return TaskNotificationService._internal(
        notificationsPlugin: notificationsPlugin,
      );
    }
    return _instance;
  }

  final FlutterLocalNotificationsPlugin _notificationsPlugin;
  bool _isInitialized = false;
  String? _configuredTimeZone;

  TaskNotificationService._internal({
    FlutterLocalNotificationsPlugin? notificationsPlugin,
  }) : _notificationsPlugin =
           notificationsPlugin ?? FlutterLocalNotificationsPlugin();

  static const String channelId = 'okoa_task_warnings';
  static const String channelName = 'Task Start Warnings';
  static const String channelDescription =
      'Alerts that notify you 1 minute before task restrictions begin';

  static const String startChannelId = 'okoa_task_start_enforcement';
  static const String startChannelName = 'Task Enforcement Alerts';
  static const String startChannelDescription =
      'Fullscreen alerts displayed when scheduled tasks begin';

  Future<void> _configureLocalTimeZone() async {
    try {
      tz.initializeTimeZones();
      if (!kIsWeb) {
        try {
          WidgetsFlutterBinding.ensureInitialized();
          final info = await FlutterTimezone.getLocalTimezone();
          final String currentTimeZone = info.identifier;
          _configuredTimeZone = currentTimeZone;
          tz.setLocalLocation(tz.getLocation(currentTimeZone));
          AppLogger.instance.info(
            'Configured local timezone: $currentTimeZone (tz.local: ${tz.local.name})',
          );
        } catch (e) {
          AppLogger.instance.warning(
            'Could not configure timezone via flutter_timezone: $e',
          );
          try {
            final timeZoneName = DateTime.now().timeZoneName;
            _configuredTimeZone = timeZoneName;
            tz.setLocalLocation(tz.getLocation(timeZoneName));
          } catch (_) {}
        }
      }
    } catch (_) {}
  }

  /// Initializes timezone data and notification plugin platform settings.
  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      await _configureLocalTimeZone();

      const androidSettings = AndroidInitializationSettings(
        '@mipmap/ic_launcher',
      );
      const iosSettings = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );

      const initSettings = InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      );

      try {
        await _notificationsPlugin.initialize(
          settings: initSettings,
          onDidReceiveNotificationResponse: (NotificationResponse response) {
            AppLogger.instance.info(
              'Task notification tapped with payload: ${response.payload}',
            );
          },
        );
      } catch (_) {}

      if (!kIsWeb && Platform.isAndroid) {
        try {
          final androidPlugin = _notificationsPlugin
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >();
          await androidPlugin?.createNotificationChannel(
            const AndroidNotificationChannel(
              channelId,
              channelName,
              description: channelDescription,
              importance: Importance.max,
              playSound: true,
              enableVibration: true,
            ),
          );
          await androidPlugin?.createNotificationChannel(
            const AndroidNotificationChannel(
              startChannelId,
              startChannelName,
              description: startChannelDescription,
              importance: Importance.max,
              playSound: true,
              enableVibration: true,
            ),
          );
        } catch (_) {}
      }

      _isInitialized = true;
      AppLogger.instance.info(
        'TaskNotificationService initialized successfully with channels $channelId, $startChannelId.',
      );
    } catch (e, st) {
      AppLogger.instance.error(
        'Failed to initialize TaskNotificationService: $e',
        e,
        st,
      );
    }
  }

  /// Requests notification and exact alarm permissions on Android (API 31/33/34+).
  Future<bool> requestPermissions() async {
    try {
      if (!_isInitialized) {
        await initialize();
      }

      if (!kIsWeb && Platform.isAndroid) {
        final androidPlugin = _notificationsPlugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();

        if (androidPlugin != null) {
          // Request POST_NOTIFICATIONS (Android 13+ / API 33+)
          final notifGranted =
              await androidPlugin.requestNotificationsPermission() ?? false;

          // Request SCHEDULE_EXACT_ALARM permission (Android 12+ / API 31+)
          final alarmGranted =
              await androidPlugin.requestExactAlarmsPermission() ?? false;

          AppLogger.instance.info(
            'Android permissions granted: [POST_NOTIFICATIONS: $notifGranted, EXACT_ALARM: $alarmGranted]',
          );
          return notifGranted;
        }
      } else if (!kIsWeb && Platform.isIOS) {
        final iosPlugin = _notificationsPlugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >();
        return await iosPlugin?.requestPermissions(
              alert: true,
              badge: true,
              sound: true,
            ) ??
            false;
      }
    } catch (e, st) {
      AppLogger.instance.error(
        'Failed to request notification permissions: $e',
        e,
        st,
      );
    }
    return false;
  }

  void _ensureTimeZonesInitialized() {
    try {
      if (_configuredTimeZone != null) {
        tz.setLocalLocation(tz.getLocation(_configuredTimeZone!));
      } else {
        final tzName = tz.local.name;
        if (tzName == 'Etc/UTC') {
          try {
            final localName = DateTime.now().timeZoneName;
            tz.setLocalLocation(tz.getLocation(localName));
          } catch (_) {}
        }
      }
    } catch (_) {}
  }

  /// Schedules a high-priority heads-up warning notification 1 minute before [task.startTime].
  /// Also triggers native alarm registration for exact task start redirection.
  Future<void> scheduleTaskWarningNotification(
    TaskEntity task, [
    EnforcementPlatformService? platformService,
  ]) async {
    if (task.startTime == null ||
        task.startTime!.trim().isEmpty ||
        !EnforcementPolicyEngine.isTaskStatusEligible(task)) {
      return;
    }

    try {
      _ensureTimeZonesInitialized();

      final startParts = task.startTime!.trim().split(':');
      if (startParts.length != 2) return;

      final startHour = int.tryParse(startParts[0]);
      final startMinute = int.tryParse(startParts[1]);
      if (startHour == null || startMinute == null) return;

      final targetDate = EnforcementPolicyEngine.resolveTaskDate(
        task,
        allowCreatedAtFallback: true,
      );
      if (targetDate == null) return;

      final now = tz.TZDateTime.now(tz.local);
      final scheduledStart = tz.TZDateTime(
        tz.local,
        targetDate.year,
        targetDate.month,
        targetDate.day,
        startHour,
        startMinute,
      );

      // Never reschedule elapsed/historical tasks onto the next calendar day.
      if (!scheduledStart.isAfter(now)) {
        AppLogger.instance.info(
          'Skipping notification scheduling for "${task.title}": scheduledStart=$scheduledStart is not in the future (now=$now).',
        );
        return;
      }

      // Schedule native start trigger and full-screen alarm at exact start time
      await scheduleTaskStartNotification(
        task,
        scheduledStart: scheduledStart,
        platformService: platformService,
      );

      // If task is actively running right now, no 1-min advance warning is needed
      if (EnforcementPolicyEngine.isTaskCurrentlyEnforceable(task, now)) {
        AppLogger.instance.info(
          'Skipping 1-min notification for "${task.title}": task is actively running right now.',
        );
        return;
      }

      // Exactly 1 minute before task start
      final triggerTime = scheduledStart.subtract(const Duration(minutes: 1));

      final restrictedAppsText = task.restrictedApps.isEmpty
          ? 'None'
          : task.restrictedApps.join(', ');

      final descriptionText = task.description.trim().isEmpty
          ? 'No description provided.'
          : task.description.trim();

      // BigTextStyle allows expanding to see all 4 required details without truncation
      final bigTextStyleInformation = BigTextStyleInformation(
        '• Start Time: ${task.startTime}\n'
        '• Description: $descriptionText\n'
        '• Restricted Apps: $restrictedAppsText',
        contentTitle: '⚠️ Starting in 1 min: ${task.title}',
        summaryText: 'Okoa Sem Task Warning',
        htmlFormatContentTitle: false,
        htmlFormatBigText: false,
      );

      final androidDetails = AndroidNotificationDetails(
        channelId,
        channelName,
        channelDescription: channelDescription,
        importance: Importance.max,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
        styleInformation: bigTextStyleInformation,
        category: AndroidNotificationCategory.reminder,
        playSound: true,
        enableVibration: true,
        fullScreenIntent: false,
      );

      final warningNotificationDetails = NotificationDetails(
        android: androidDetails,
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      );

      final notificationId = generateNotificationId(task.id);

      // If trigger time has already passed (e.g. task starts in less than 1 minute)
      if (triggerTime.isBefore(now)) {
        if (scheduledStart.isAfter(now)) {
          await _notificationsPlugin.show(
            id: notificationId,
            title: '⚠️ Starting in <1 min: ${task.title}',
            body:
                'Starts at ${task.startTime}. Restricted: $restrictedAppsText',
            notificationDetails: warningNotificationDetails,
            payload: task.id,
          );
          AppLogger.instance.info(
            'Immediate warning displayed for "${task.title}" (starts in <1 min)',
          );
        } else {
          AppLogger.instance.info(
            'Skipping 1-minute notification for "${task.title}": start time is within 1 minute or passed.',
          );
        }
        return;
      }

      await _notificationsPlugin.zonedSchedule(
        id: notificationId,
        title: '⚠️ Starting in 1 min: ${task.title}',
        body: 'Starts at ${task.startTime}. Restricted: $restrictedAppsText',
        scheduledDate: triggerTime,
        notificationDetails: warningNotificationDetails,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        payload: task.id,
      );

      AppLogger.instance.info(
        'Scheduled 1-min warning for "${task.title}" at $triggerTime (local: ${tz.local.name}, Notification ID: $notificationId)',
      );
    } catch (e, st) {
      if (!e.toString().contains('LateInitializationError')) {
        AppLogger.instance.error(
          'Failed to schedule notification for task: ${task.id} (${task.title}): $e',
          e,
          st,
        );
      }
    }
  }

  /// Schedules an exact system-level start trigger at [task.startTime] that brings up
  /// the restriction wall via full-screen intent and native AlarmManager.
  Future<void> scheduleTaskStartNotification(
    TaskEntity task, {
    tz.TZDateTime? scheduledStart,
    EnforcementPlatformService? platformService,
  }) async {
    if (!EnforcementPolicyEngine.isTaskStatusEligible(task)) return;

    try {
      _ensureTimeZonesInitialized();

      tz.TZDateTime startDateTime;
      if (scheduledStart != null) {
        startDateTime = scheduledStart;
      } else {
        if (task.startTime == null || task.startTime!.trim().isEmpty) return;
        final startParts = task.startTime!.trim().split(':');
        if (startParts.length != 2) return;
        final startHour = int.tryParse(startParts[0]);
        final startMinute = int.tryParse(startParts[1]);
        if (startHour == null || startMinute == null) return;

        final targetDate = EnforcementPolicyEngine.resolveTaskDate(
          task,
          allowCreatedAtFallback: true,
        );
        if (targetDate == null) return;

        startDateTime = tz.TZDateTime(
          tz.local,
          targetDate.year,
          targetDate.month,
          targetDate.day,
          startHour,
          startMinute,
        );
      }

      final now = tz.TZDateTime.now(tz.local);
      if (!startDateTime.isAfter(now)) return;

      // 1. Schedule exact native alarm via EnforcementPlatformService
      if (platformService != null) {
        final duration = task.durationMinutes ?? 30;
        final endDateTime = startDateTime.add(Duration(minutes: duration));
        final endH = endDateTime.hour.toString().padLeft(2, '0');
        final endM = endDateTime.minute.toString().padLeft(2, '0');
        await platformService.scheduleTaskStartTrigger(
          taskId: task.id,
          taskTitle: task.title,
          startTime: task.startTime ?? '',
          endTime: '$endH:$endM',
          startEpochMs: startDateTime.millisecondsSinceEpoch,
          restrictedPackages: task.restrictedApps,
        );
      }

      // 2. Schedule full-screen alert notification via flutter_local_notifications
      final startNotificationId = generateStartNotificationId(task.id);
      const androidDetails = AndroidNotificationDetails(
        startChannelId,
        startChannelName,
        channelDescription: startChannelDescription,
        importance: Importance.max,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
        category: AndroidNotificationCategory.alarm,
        playSound: true,
        enableVibration: true,
        fullScreenIntent: true,
      );

      const notificationDetails = NotificationDetails(
        android: androidDetails,
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      );

      await _notificationsPlugin.zonedSchedule(
        id: startNotificationId,
        title: '🔒 Task Started: ${task.title}',
        body: 'Scheduled focus session has officially started.',
        scheduledDate: startDateTime,
        notificationDetails: notificationDetails,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        payload: task.id,
      );

      AppLogger.instance.info(
        'Scheduled exact start trigger for "${task.title}" at $startDateTime (Notification ID: $startNotificationId)',
      );
    } catch (e, st) {
      AppLogger.instance.error(
        'Failed to schedule start trigger for task ${task.id}: $e',
        e,
        st,
      );
    }
  }

  /// Cancels all scheduled warning and start notifications associated with the given [taskId].
  Future<void> cancelTaskNotification(
    String taskId, [
    EnforcementPlatformService? platformService,
  ]) async {
    try {
      final warningId = generateNotificationId(taskId);
      final startId = generateStartNotificationId(taskId);
      await _notificationsPlugin.cancel(id: warningId);
      await _notificationsPlugin.cancel(id: startId);

      if (platformService != null) {
        await platformService.cancelTaskStartTrigger(taskId);
      }

      AppLogger.instance.info(
        'Cancelled notifications (warning: $warningId, start: $startId) for task $taskId',
      );
    } catch (e, st) {
      if (!e.toString().contains('LateInitializationError')) {
        AppLogger.instance.error(
          'Failed to cancel notification for task $taskId: $e',
          e,
          st,
        );
      }
    }
  }

  /// Converts a task UUID into a deterministic positive 31-bit integer notification ID.
  int generateNotificationId(String taskId) {
    return taskId.hashCode.abs() % 0x7FFFFFFF;
  }

  /// Converts a task UUID into a deterministic positive integer notification ID for start triggers.
  int generateStartNotificationId(String taskId) {
    return (taskId.hashCode.abs() + 1000) % 0x7FFFFFFF;
  }
}

/// Riverpod provider exposing the [TaskNotificationService] singleton.
final taskNotificationServiceProvider = Provider<TaskNotificationService>((
  ref,
) {
  return TaskNotificationService();
});
