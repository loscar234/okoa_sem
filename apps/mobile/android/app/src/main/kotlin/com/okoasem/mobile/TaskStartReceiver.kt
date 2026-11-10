package com.okoasem.mobile

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log
import androidx.core.app.NotificationCompat

/**
 * BroadcastReceiver triggered by exact AlarmManager alarms at the exact start timestamp
 * of a scheduled task. Immediately enforces application restrictions and brings the
 * restriction wall to the foreground via full-screen intent and accessibility service redirection.
 */
class TaskStartReceiver : BroadcastReceiver() {
    companion object {
        const val ACTION_TASK_START = "com.okoasem.mobile.TASK_START"
        const val EXTRA_TASK_ID = "task_id"
        const val EXTRA_TASK_TITLE = "task_title"
        const val EXTRA_RESTRICTED_PACKAGES = "restricted_packages"
        const val EXTRA_START_TIME = "start_time"
        const val EXTRA_END_TIME = "end_time"
        const val EXTRA_END_EPOCH_MS = "end_epoch_ms"
        const val CHANNEL_ID = "okoa_task_start_enforcement"
        const val CHANNEL_NAME = "Task Enforcement Alerts"
    }

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == ACTION_TASK_START) {
            val taskId = intent.getStringExtra(EXTRA_TASK_ID) ?: ""
            val taskTitle = intent.getStringExtra(EXTRA_TASK_TITLE) ?: "Scheduled Focus Session"
            val restrictedPackages = intent.getStringArrayListExtra(EXTRA_RESTRICTED_PACKAGES) ?: arrayListOf()
            val startTime = intent.getStringExtra(EXTRA_START_TIME) ?: ""
            val endTime = intent.getStringExtra(EXTRA_END_TIME) ?: ""
            val endEpochMs = intent.getLongExtra(EXTRA_END_EPOCH_MS, 0L)
            val now = System.currentTimeMillis()

            val prefs = context.getSharedPreferences(EnforcementPolicyValidator.PREFS_NAME, Context.MODE_PRIVATE)
            if (!EnforcementPolicyValidator.canActivateForTaskStartAlarm(context, prefs, taskId, now, endEpochMs)) {
                Log.i(
                    "OkoaTaskStart",
                    "Suppressed TaskStartReceiver for $taskTitle ($taskId): completed, overridden, expired, or non-current date.",
                )
                return
            }

            Log.d("OkoaTaskStart", "TaskStartReceiver triggered for: $taskTitle ($taskId), restricted=${restrictedPackages.size}")

            // Ensure foreground service starts/re-evaluates movement sensors and policies immediately
            EnforcementForegroundService.start(context.applicationContext)
            EnforcementForegroundService.notifyPolicyUpdated(context.applicationContext)

            val policy = EnforcementPolicyValidator.resolveActivePolicy(
                context = context,
                prefs = prefs,
                nowWallMs = now,
            )
            val resolvedRestricted = if (policy.hasAnyRestrictions) {
                policy.effectiveRestrictedApps.toCollection(ArrayList())
            } else {
                restrictedPackages
            }

            // 1. Update native accessibility service restricted packages ONLY when packages exist
            if (resolvedRestricted.isNotEmpty()) {
                EnforcementAccessibilityService.updateRestrictedPackages(resolvedRestricted, context)
                if (endEpochMs > now) {
                    prefs.edit().putLong(EnforcementPolicyValidator.KEY_ACTIVE_WINDOW_END_MS, endEpochMs).apply()
                }
            } else {
                EnforcementAccessibilityService.updateRestrictedPackages(emptyList(), context)
            }

            // 2. Prepare full-screen lock intent targeting MainActivity
            val firstBlocked = resolvedRestricted.firstOrNull() ?: "Application"
            val lockIntent = Intent(context, MainActivity::class.java).apply {
                action = "com.okoasem.mobile.RESTRICTION_LOCK"
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra("blocked_package", firstBlocked)
                putExtra("active_task_id", taskId)
                putExtra("active_task_title", taskTitle)
                putExtra("start_time", startTime)
                putExtra("end_time", endTime)
                putStringArrayListExtra("restricted_packages", resolvedRestricted)
                putExtra("task_started_trigger", true)
                putExtra("is_movement_task", policy.activeMovementOccurrences.isNotEmpty())
            }

            // 3. Attempt direct activity launch via EnforcementAccessibilityService or Context
            try {
                val serviceInstance = EnforcementAccessibilityService.instance
                if (serviceInstance != null) {
                    serviceInstance.startActivity(lockIntent)
                    Log.d("OkoaTaskStart", "Launched restriction screen via EnforcementAccessibilityService")
                } else {
                    context.startActivity(lockIntent)
                    Log.d("OkoaTaskStart", "Launched restriction screen via Context")
                }
            } catch (e: Exception) {
                Log.w("OkoaTaskStart", "Direct startActivity deferred or restricted: ${e.message}")
            }

            // 4. In addition, post high-priority full-screen intent notification to guarantee system-level interruption
            try {
                showFullScreenStartNotification(context, taskId, taskTitle, lockIntent)
            } catch (e: Exception) {
                Log.e("OkoaTaskStart", "Failed to post full-screen notification: ${e.message}")
            }
        }
    }

    private fun showFullScreenStartNotification(
        context: Context,
        taskId: String,
        taskTitle: String,
        lockIntent: Intent
    ) {
        val notificationManager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                CHANNEL_NAME,
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Fullscreen alerts displayed when scheduled tasks begin"
                enableVibration(true)
                setBypassDnd(true)
            }
            notificationManager.createNotificationChannel(channel)
        }

        val pendingIntent = PendingIntent.getActivity(
            context,
            (taskId.hashCode() and 0x7FFFFFFF) + 10,
            lockIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val notification = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("🔒 Task Started: $taskTitle")
            .setContentText("Application restrictions are now active.")
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setFullScreenIntent(pendingIntent, true)
            .setContentIntent(pendingIntent)
            .setAutoCancel(true)
            .setOngoing(true)
            .build()

        val notifId = (taskId.hashCode() and 0x7FFFFFFF) + 100
        notificationManager.notify(notifId, notification)
    }
}
