package com.okoasem.mobile

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log
import androidx.core.app.NotificationCompat
import java.util.Calendar
import java.util.TimeZone

/**
 * Autonomous BroadcastReceiver evaluated at 07:00 AM and 00:00:05 local time
 * (as well as system time/timezone changes) so unplanned-day lockdown activates
 * and clears strictly offline even when Flutter UI is closed.
 */
class DailyLockdownReceiver : BroadcastReceiver() {

    companion object {
        private const val TAG = "OkoaDailyLockdown"
        const val ACTION_EVALUATE_DAILY_LOCKDOWN = "com.okoasem.mobile.DAILY_LOCKDOWN_EVALUATE"
        const val ACTION_MIDNIGHT_RESET_LOCKDOWN = "com.okoasem.mobile.DAILY_LOCKDOWN_MIDNIGHT_RESET"

        private const val REQ_SEVEN_AM = 70001
        private const val REQ_MIDNIGHT = 70002
        private const val NOTIF_ID_LOCKDOWN = 70010
        private const val CHANNEL_ID = "okoa_daily_lockdown_channel"
        private const val CHANNEL_NAME = "Daily Plan Deadline Alerts"

        /** Pure JVM-testable calculation for the next local 07:00:00.000 trigger timestamp. */
        fun nextSevenAmTriggerMs(
            nowWallMs: Long,
            timeZone: TimeZone = TimeZone.getDefault(),
        ): Long {
            val cal = Calendar.getInstance(timeZone).apply {
                timeInMillis = nowWallMs
                set(Calendar.HOUR_OF_DAY, EnforcementPolicyValidator.LOCKDOWN_START_HOUR)
                set(Calendar.MINUTE, 0)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }
            if (cal.timeInMillis <= nowWallMs) {
                cal.add(Calendar.DAY_OF_YEAR, 1)
            }
            return cal.timeInMillis
        }

        /** Pure JVM-testable calculation for the next local 00:00:05.000 rollover reset timestamp. */
        fun nextMidnightResetTriggerMs(
            nowWallMs: Long,
            timeZone: TimeZone = TimeZone.getDefault(),
        ): Long {
            val cal = Calendar.getInstance(timeZone).apply {
                timeInMillis = nowWallMs
                set(Calendar.HOUR_OF_DAY, 0)
                set(Calendar.MINUTE, 0)
                set(Calendar.SECOND, 5)
                set(Calendar.MILLISECOND, 0)
                add(Calendar.DAY_OF_YEAR, 1)
            }
            return cal.timeInMillis
        }

        fun scheduleNextAlarms(context: Context) {
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
            val nowWallMs = System.currentTimeMillis()
            scheduleAlarmAt(
                context = context,
                alarmManager = alarmManager,
                action = ACTION_EVALUATE_DAILY_LOCKDOWN,
                requestCode = REQ_SEVEN_AM,
                triggerAtMs = nextSevenAmTriggerMs(nowWallMs),
            )
            scheduleAlarmAt(
                context = context,
                alarmManager = alarmManager,
                action = ACTION_MIDNIGHT_RESET_LOCKDOWN,
                requestCode = REQ_MIDNIGHT,
                triggerAtMs = nextMidnightResetTriggerMs(nowWallMs),
            )
        }

        private fun scheduleAlarmAt(
            context: Context,
            alarmManager: AlarmManager,
            action: String,
            requestCode: Int,
            triggerAtMs: Long,
        ) {
            val intent = Intent(context, DailyLockdownReceiver::class.java).apply {
                this.action = action
            }
            val pendingIntent = PendingIntent.getBroadcast(
                context,
                requestCode,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        if (alarmManager.canScheduleExactAlarms()) {
                            alarmManager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMs, pendingIntent)
                        } else {
                            alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMs, pendingIntent)
                        }
                    } else {
                        alarmManager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMs, pendingIntent)
                    }
                } else {
                    alarmManager.setExact(AlarmManager.RTC_WAKEUP, triggerAtMs, pendingIntent)
                }
            } catch (e: Exception) {
                Log.w(TAG, "Failed scheduling $action alarm: ${e.message}")
            }
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action ?: return
        val prefs = context.getSharedPreferences(EnforcementPolicyValidator.PREFS_NAME, Context.MODE_PRIVATE)
        val nowWallMs = System.currentTimeMillis()
        val decision = EnforcementPolicyValidator.evaluateAndSyncUnplannedLockdown(
            context = context,
            prefs = prefs,
            nowWallMs = nowWallMs,
            forceRefresh = true,
        )

        Log.d(
            TAG,
            "onReceive($action): lockdown=${decision.isTotalLockdownActive}, reason=${decision.reason}, day=${decision.todayDateKey}",
        )

        scheduleNextAlarms(context)

        if (decision.isAuthenticated) {
            EnforcementForegroundService.start(context)
        }

        val notifManager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
        if (!decision.isTotalLockdownActive) {
            notifManager?.cancel(NOTIF_ID_LOCKDOWN)
            EnforcementForegroundService.notifyPolicyUpdated(context)
            return
        }

        val lockIntent = Intent(context, MainActivity::class.java).apply {
            this.action = "com.okoasem.mobile.RESTRICTION_LOCK"
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_SINGLE_TOP or
                Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra("is_total_lockdown", true)
        }

        RestrictionLaunchHelper.launchRestrictionWall(
            context = context.applicationContext,
            lockIntent = lockIntent,
            performBackFirst = true,
            requestCode = NOTIF_ID_LOCKDOWN,
            postFullScreenNotification = true,
            notificationTitle = "7:00 AM Plan Deadline Passed",
            notificationBody = "Create at least one valid task for today to unlock your applications.",
            notificationId = NOTIF_ID_LOCKDOWN,
        )
    }

    private fun showLockdownAlertNotification(
        context: Context,
        notifManager: NotificationManager?,
        lockIntent: Intent,
    ) {
        val manager = notifManager ?: return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                CHANNEL_NAME,
                NotificationManager.IMPORTANCE_HIGH,
            ).apply {
                description = "Alerts triggered when the 7:00 AM daily planning deadline passes without a plan"
                enableVibration(true)
                setBypassDnd(true)
            }
            manager.createNotificationChannel(channel)
        }

        val pendingIntent = PendingIntent.getActivity(
            context,
            NOTIF_ID_LOCKDOWN,
            lockIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val notification = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("7:00 AM Plan Deadline Passed")
            .setContentText("Create at least one valid task for today to unlock your applications.")
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setFullScreenIntent(pendingIntent, true)
            .setContentIntent(pendingIntent)
            .setAutoCancel(true)
            .build()

        manager.notify(NOTIF_ID_LOCKDOWN, notification)
    }
}
