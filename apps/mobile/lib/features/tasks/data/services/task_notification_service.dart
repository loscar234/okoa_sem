import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../../../../core/logging/app_logger.dart';
import '../../domain/entities/task_entity.dart';

/// Service responsible for scheduling and managing exact local notifications
/// that warn students 1 minute prior to task restriction start times.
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
              'Task warning notification tapped with payload: ${response.payload}',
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
        } catch (_) {}
      }

      _isInitialized = true;
      AppLogger.instance.info(
        'TaskNotificationService initialized successfully with channel $channelId.',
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
  ///
  /// Content requirements:
  /// 1. Task Name ([task.title])
  /// 2. Task Description ([task.description])
  /// 3. Exact execution time ([task.startTime])
  /// 4. List of restricted applications ([task.restrictedApps])
  Future<void> scheduleTaskWarningNotification(TaskEntity task) async {
    if (task.startTime == null ||
        task.startTime!.trim().isEmpty ||
        task.isArchived) {
      return;
    }

    try {
      _ensureTimeZonesInitialized();

      final startParts = task.startTime!.trim().split(':');
      if (startParts.length != 2) return;

      final startHour = int.tryParse(startParts[0]);
      final startMinute = int.tryParse(startParts[1]);
      if (startHour == null || startMinute == null) return;

      final now = tz.TZDateTime.now(tz.local);
      var scheduledStart = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day,
        startHour,
        startMinute,
      );

      // If task is actively running right now, no 1-min advance warning is needed
      if (task.isRunning) {
        AppLogger.instance.info(
          'Skipping 1-min notification for "${task.title}": task is actively running right now.',
        );
        return;
      }

      // If scheduled time for today has already elapsed, target tomorrow (daily planning for next day)
      if (scheduledStart.isBefore(now)) {
        scheduledStart = scheduledStart.add(const Duration(days: 1));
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

      final notificationDetails = NotificationDetails(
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
            notificationDetails: notificationDetails,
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
        notificationDetails: notificationDetails,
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

  /// Cancels any scheduled notification associated with the given [taskId].
  Future<void> cancelTaskNotification(String taskId) async {
    try {
      final notificationId = generateNotificationId(taskId);
      await _notificationsPlugin.cancel(id: notificationId);
      AppLogger.instance.info(
        'Cancelled notification ID $notificationId for task $taskId',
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
}

/// Riverpod provider exposing the [TaskNotificationService] singleton.
final taskNotificationServiceProvider = Provider<TaskNotificationService>((
  ref,
) {
  return TaskNotificationService();
});
