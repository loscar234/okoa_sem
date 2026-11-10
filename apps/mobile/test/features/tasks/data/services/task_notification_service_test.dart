import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile/features/tasks/data/services/task_notification_service.dart';
import 'package:mobile/features/tasks/domain/entities/task_entity.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

class MockFlutterLocalNotificationsPlugin extends Mock
    implements FlutterLocalNotificationsPlugin {}

void main() {
  late MockFlutterLocalNotificationsPlugin mockPlugin;
  late TaskNotificationService service;

  setUpAll(() {
    tz.initializeTimeZones();
    registerFallbackValue(tz.TZDateTime.now(tz.local));
    registerFallbackValue(const NotificationDetails());
    registerFallbackValue(AndroidScheduleMode.exactAllowWhileIdle);
  });

  setUp(() {
    mockPlugin = MockFlutterLocalNotificationsPlugin();
    service = TaskNotificationService(notificationsPlugin: mockPlugin);

    when(
      () => mockPlugin.zonedSchedule(
        id: any(named: 'id'),
        title: any(named: 'title'),
        body: any(named: 'body'),
        scheduledDate: any(named: 'scheduledDate'),
        notificationDetails: any(named: 'notificationDetails'),
        androidScheduleMode: any(named: 'androidScheduleMode'),
        payload: any(named: 'payload'),
      ),
    ).thenAnswer((_) async {});

    when(() => mockPlugin.cancel(id: any(named: 'id')))
        .thenAnswer((_) async {});
  });

  group('TaskNotificationService Tests', () {
    test(
      'generateNotificationId produces deterministic positive 31-bit integer',
      () {
        const taskId1 = 'f47ac10b-58cc-4372-a567-0e02b2c3d479';
        const taskId2 = 'b694f6f2-39c2-4876-8806-69165319808a';

        final id1 = service.generateNotificationId(taskId1);
        final id1Again = service.generateNotificationId(taskId1);
        final id2 = service.generateNotificationId(taskId2);

        expect(id1, equals(id1Again));
        expect(id1, isNonNegative);
        expect(id2, isNonNegative);
        expect(id1, isNot(equals(id2)));
      },
    );

    test('scheduleTaskWarningNotification formats content and schedules 1 minute prior', () async {
      // Choose a time 2 hours from now to guarantee triggerTime is well in the future
      final now = DateTime.now();
      final targetDt = now.add(const Duration(hours: 2));
      final targetHour = targetDt.hour;
      final dateKeyStr =
          '${targetDt.year.toString().padLeft(4, '0')}-${targetDt.month.toString().padLeft(2, '0')}-${targetDt.day.toString().padLeft(2, '0')}';
      final startTimeStr = '${targetHour.toString().padLeft(2, '0')}:30';

      final task = TaskEntity(
        id: 'study-chem-101',
        title: 'Chemistry Revision',
        description: 'Read organic chemistry chapter 4',
        taskType: TaskType.time,
        dateKey: dateKeyStr,
        startTime: startTimeStr,
        durationMinutes: 60,
        restrictedApps: const [
          'com.instagram.android',
          'com.google.android.youtube',
        ],
        createdAt: now.toUtc(),
        updatedAt: now.toUtc(),
      );

      await service.scheduleTaskWarningNotification(task);

      final captured = verify(
        () => mockPlugin.zonedSchedule(
          id: service.generateNotificationId(task.id),
          title: captureAny(named: 'title'),
          body: captureAny(named: 'body'),
          scheduledDate: captureAny(named: 'scheduledDate'),
          notificationDetails: captureAny(named: 'notificationDetails'),
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          payload: task.id,
        ),
      ).captured;

      final strings = captured.whereType<String>().toList();
      final title = strings.firstWhere((s) => s.contains('⚠️'));
      final body = strings.firstWhere((s) => s.startsWith('Starts at'));
      final scheduledDate = captured.whereType<tz.TZDateTime>().first;
      final details = captured.whereType<NotificationDetails>().first;

      // Verify title contains task title
      expect(title, contains('Chemistry Revision'));
      expect(title, contains('1 min'));

      // Verify body contains start time and restricted apps
      expect(body, contains(startTimeStr));
      expect(body, contains('com.instagram.android'));
      expect(body, contains('com.google.android.youtube'));

      // Verify trigger time is exactly 1 minute before scheduled start minute (:29)
      expect(scheduledDate.minute, equals(29));
      expect(scheduledDate.hour, equals(targetHour));

      // Verify BigTextStyleInformation contains all 4 required fields
      final styleInfo =
          details.android?.styleInformation as BigTextStyleInformation?;
      expect(styleInfo, isNotNull);
      expect(styleInfo!.bigText, contains('Start Time: $startTimeStr'));
      expect(
        styleInfo.bigText,
        contains('Description: Read organic chemistry chapter 4'),
      );
      expect(
        styleInfo.bigText,
        contains(
          'Restricted Apps: com.instagram.android, com.google.android.youtube',
        ),
      );
      expect(styleInfo.contentTitle, contains('Chemistry Revision'));
    });

    test('scheduleTaskWarningNotification skips tasks with no startTime or archived', () async {
      final taskNoTime = TaskEntity(
        id: 'task-no-time',
        title: 'Unscheduled Task',
        description: 'No start time',
        taskType: TaskType.time,
        createdAt: DateTime.now().toUtc(),
        updatedAt: DateTime.now().toUtc(),
      );

      final taskArchived = TaskEntity(
        id: 'task-archived',
        title: 'Archived Task',
        description: 'Archived',
        taskType: TaskType.time,
        startTime: '10:00',
        isArchived: true,
        createdAt: DateTime.now().toUtc(),
        updatedAt: DateTime.now().toUtc(),
      );

      await service.scheduleTaskWarningNotification(taskNoTime);
      await service.scheduleTaskWarningNotification(taskArchived);

      verifyNever(
        () => mockPlugin.zonedSchedule(
          id: any(named: 'id'),
          title: any(named: 'title'),
          body: any(named: 'body'),
          scheduledDate: any(named: 'scheduledDate'),
          notificationDetails: any(named: 'notificationDetails'),
          androidScheduleMode: any(named: 'androidScheduleMode'),
          payload: any(named: 'payload'),
        ),
      );
    });

    test('cancelTaskNotification invokes plugin cancel with correct notificationId', () async {
      const taskId = 'cancel-test-id-123';
      final expectedId = service.generateNotificationId(taskId);

      await service.cancelTaskNotification(taskId);

      verify(() => mockPlugin.cancel(id: expectedId)).called(1);
    });
  });
}
