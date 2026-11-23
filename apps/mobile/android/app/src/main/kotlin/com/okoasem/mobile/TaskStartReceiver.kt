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
import org.json.JSONArray
import org.json.JSONObject

/**
 * Durable store for unacknowledged restriction payloads so cold starts, warm starts,
 * process recreation, and late Flutter listener registration never lose an active trigger
 * and never re-trigger expired or already-acknowledged tasks.
 */
object PendingRestrictionStore {
    private const val KEY_PAYLOAD_JSON = "pending_restriction_payload_json"
    private const val KEY_LAST_ACK_EVENT_ID = "last_acknowledged_restriction_event_id"

    data class Payload(
        val eventId: String,
        val packageName: String,
        val taskId: String,
        val taskTitle: String,
        val startTime: String,
        val endTime: String,
        val startEpochMs: Long,
        val endEpochMs: Long,
        val triggeredAtMs: Long,
        val isTaskStart: Boolean,
        val isMovementTask: Boolean,
        val restrictedPackages: List<String>,
    ) {
        fun isExpired(nowMs: Long = System.currentTimeMillis()): Boolean {
            return endEpochMs > 0L && nowMs >= endEpochMs
        }

        fun toMap(): Map<String, Any?> {
            return mapOf(
                "eventId" to eventId,
                "packageName" to packageName,
                "taskId" to taskId,
                "taskTitle" to taskTitle,
                "startTime" to startTime,
                "endTime" to endTime,
                "startEpochMs" to startEpochMs,
                "endEpochMs" to endEpochMs,
                "triggeredAtMs" to triggeredAtMs,
                "isTaskStart" to isTaskStart,
                "isMovementTask" to isMovementTask,
                "restrictedPackages" to restrictedPackages,
            )
        }

        fun toJsonString(): String {
            val packagesArray = JSONArray()
            restrictedPackages.forEach { packagesArray.put(it) }
            return JSONObject().apply {
                put("eventId", eventId)
                put("packageName", packageName)
                put("taskId", taskId)
                put("taskTitle", taskTitle)
                put("startTime", startTime)
                put("endTime", endTime)
                put("startEpochMs", startEpochMs)
                put("endEpochMs", endEpochMs)
                put("triggeredAtMs", triggeredAtMs)
                put("isTaskStart", isTaskStart)
                put("isMovementTask", isMovementTask)
                put("restrictedPackages", packagesArray)
            }.toString()
        }

        companion object {
            fun fromJsonString(raw: String): Payload? {
                return try {
                    val obj = JSONObject(raw)
                    val arr = obj.optJSONArray("restrictedPackages")
                    val pkgs = mutableListOf<String>()
                    if (arr != null) {
                        for (i in 0 until arr.length()) {
                            val item = arr.optString(i, "").trim()
                            if (item.isNotEmpty()) pkgs.add(item)
                        }
                    }
                    Payload(
                        eventId = obj.optString("eventId", ""),
                        packageName = obj.optString("packageName", "Application").ifEmpty { "Application" },
                        taskId = obj.optString("taskId", ""),
                        taskTitle = obj.optString("taskTitle", ""),
                        startTime = obj.optString("startTime", ""),
                        endTime = obj.optString("endTime", ""),
                        startEpochMs = obj.optLong("startEpochMs", 0L),
                        endEpochMs = obj.optLong("endEpochMs", 0L),
                        triggeredAtMs = obj.optLong("triggeredAtMs", 0L),
                        isTaskStart = obj.optBoolean("isTaskStart", false),
                        isMovementTask = obj.optBoolean("isMovementTask", false),
                        restrictedPackages = pkgs,
                    )
                } catch (_: Throwable) {
                    null
                }
            }
        }
    }

    fun buildEventId(
        taskId: String,
        packageName: String,
        startEpochMs: Long,
        triggeredAtMs: Long,
        isTaskStart: Boolean,
    ): String {
        return if (isTaskStart && taskId.isNotEmpty()) {
            val anchor = if (startEpochMs > 0L) startEpochMs else (triggeredAtMs / 60_000L)
            "task:$taskId:$anchor"
        } else {
            "pkg:$packageName:$triggeredAtMs"
        }
    }

    @Synchronized
    fun saveIfValid(
        context: Context,
        payload: Payload,
        nowMs: Long = System.currentTimeMillis(),
    ): Boolean {
        if (payload.isExpired(nowMs)) {
            clear(context, markAcknowledgedEventId = payload.eventId)
            return false
        }
        val prefs = context.applicationContext.getSharedPreferences(
            EnforcementPolicyValidator.PREFS_NAME,
            Context.MODE_PRIVATE,
        )
        val lastAckId = prefs.getString(KEY_LAST_ACK_EVENT_ID, null)
        if (!lastAckId.isNullOrEmpty() && lastAckId == payload.eventId) {
            return false
        }
        prefs.edit()
            .putString(KEY_PAYLOAD_JSON, payload.toJsonString())
            .apply()
        return true
    }

    @Synchronized
    fun getValid(
        context: Context,
        nowMs: Long = System.currentTimeMillis(),
    ): Payload? {
        val prefs = context.applicationContext.getSharedPreferences(
            EnforcementPolicyValidator.PREFS_NAME,
            Context.MODE_PRIVATE,
        )
        val raw = prefs.getString(KEY_PAYLOAD_JSON, null) ?: return null
        val payload = Payload.fromJsonString(raw)
        if (payload == null) {
            prefs.edit().remove(KEY_PAYLOAD_JSON).apply()
            return null
        }
        if (payload.isExpired(nowMs)) {
            clear(context, markAcknowledgedEventId = payload.eventId)
            return null
        }
        val lastAckId = prefs.getString(KEY_LAST_ACK_EVENT_ID, null)
        if (!lastAckId.isNullOrEmpty() && lastAckId == payload.eventId) {
            prefs.edit().remove(KEY_PAYLOAD_JSON).apply()
            return null
        }
        return payload
    }

    @Synchronized
    fun acknowledge(
        context: Context,
        eventId: String? = null,
        packageName: String? = null,
    ) {
        val current = getRaw(context)
        val resolvedEventId = when {
            !eventId.isNullOrEmpty() -> eventId
            current != null && (packageName.isNullOrEmpty() || current.packageName == packageName) -> current.eventId
            else -> current?.eventId
        }
        if (current != null) {
            val matchesEvent = eventId.isNullOrEmpty() || current.eventId == eventId
            val matchesPkg = packageName.isNullOrEmpty() || current.packageName == packageName
            if (matchesEvent || matchesPkg) {
                clear(context, markAcknowledgedEventId = resolvedEventId)
            }
        } else if (!resolvedEventId.isNullOrEmpty()) {
            val prefs = context.applicationContext.getSharedPreferences(
                EnforcementPolicyValidator.PREFS_NAME,
                Context.MODE_PRIVATE,
            )
            prefs.edit().putString(KEY_LAST_ACK_EVENT_ID, resolvedEventId).apply()
        }
    }

    @Synchronized
    fun clearForTask(context: Context, taskId: String) {
        if (taskId.isEmpty()) return
        val current = getRaw(context)
        if (current != null && current.taskId == taskId) {
            clear(context, markAcknowledgedEventId = current.eventId)
        }
        try {
            val nm = context.applicationContext.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            val notifId = (taskId.hashCode() and 0x7FFFFFFF) + 100
            nm?.cancel(notifId)
        } catch (_: Throwable) {}
    }

    @Synchronized
    fun clear(context: Context, markAcknowledgedEventId: String? = null) {
        val appCtx = context.applicationContext
        val current = getRaw(appCtx)
        val prefs = appCtx.getSharedPreferences(
            EnforcementPolicyValidator.PREFS_NAME,
            Context.MODE_PRIVATE,
        )
        val editor = prefs.edit().remove(KEY_PAYLOAD_JSON)
        if (!markAcknowledgedEventId.isNullOrEmpty()) {
            editor.putString(KEY_LAST_ACK_EVENT_ID, markAcknowledgedEventId)
        }
        editor.apply()

        val taskIdToCancel = current?.taskId
        if (!taskIdToCancel.isNullOrEmpty()) {
            try {
                val nm = appCtx.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
                val notifId = (taskIdToCancel.hashCode() and 0x7FFFFFFF) + 100
                nm?.cancel(notifId)
            } catch (_: Throwable) {}
        }
    }

    private fun getRaw(context: Context): Payload? {
        val prefs = context.applicationContext.getSharedPreferences(
            EnforcementPolicyValidator.PREFS_NAME,
            Context.MODE_PRIVATE,
        )
        val raw = prefs.getString(KEY_PAYLOAD_JSON, null) ?: return null
        return Payload.fromJsonString(raw)
    }
}

/**
 * BroadcastReceiver triggered by exact AlarmManager alarms at the exact start timestamp
 * of a scheduled task. Immediately enforces application restrictions, persists the pending
 * trigger for cold/warm-start delivery, and brings the restriction wall to the foreground.
 */
class TaskStartReceiver : BroadcastReceiver() {
    companion object {
        const val ACTION_TASK_START = "com.okoasem.mobile.TASK_START"
        const val EXTRA_TASK_ID = "task_id"
        const val EXTRA_TASK_TITLE = "task_title"
        const val EXTRA_RESTRICTED_PACKAGES = "restricted_packages"
        const val EXTRA_START_TIME = "start_time"
        const val EXTRA_END_TIME = "end_time"
        const val EXTRA_START_EPOCH_MS = "start_epoch_ms"
        const val EXTRA_END_EPOCH_MS = "end_epoch_ms"
        const val EXTRA_EVENT_ID = "restriction_event_id"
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
            val startEpochMs = intent.getLongExtra(EXTRA_START_EPOCH_MS, 0L)
            val endEpochMs = intent.getLongExtra(EXTRA_END_EPOCH_MS, 0L)
            val now = System.currentTimeMillis()

            if (endEpochMs > 0L && now >= endEpochMs) {
                Log.i("OkoaTaskStart", "Dropped expired TaskStartReceiver alarm for $taskTitle ($taskId).")
                PendingRestrictionStore.clearForTask(context, taskId)
                return
            }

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

            // 2. Persist durable pending restriction trigger BEFORE launching UI so cold starts never lose it
            val firstBlocked = resolvedRestricted.firstOrNull() ?: "Application"
            val isMovementTask = policy.activeMovementOccurrences.isNotEmpty()
            val eventId = PendingRestrictionStore.buildEventId(
                taskId = taskId,
                packageName = firstBlocked,
                startEpochMs = startEpochMs,
                triggeredAtMs = now,
                isTaskStart = true,
            )
            val payload = PendingRestrictionStore.Payload(
                eventId = eventId,
                packageName = firstBlocked,
                taskId = taskId,
                taskTitle = taskTitle,
                startTime = startTime,
                endTime = endTime,
                startEpochMs = startEpochMs,
                endEpochMs = endEpochMs,
                triggeredAtMs = now,
                isTaskStart = true,
                isMovementTask = isMovementTask,
                restrictedPackages = resolvedRestricted.toList(),
            )
            val retained = PendingRestrictionStore.saveIfValid(context.applicationContext, payload, now)
            if (!retained) {
                Log.i("OkoaTaskStart", "Skipped duplicate/expired restriction event $eventId for $taskTitle.")
                return
            }

            // 3. Prepare full-screen lock intent targeting MainActivity
            val lockIntent = Intent(context, MainActivity::class.java).apply {
                action = "com.okoasem.mobile.RESTRICTION_LOCK"
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra(EXTRA_EVENT_ID, eventId)
                putExtra("blocked_package", firstBlocked)
                putExtra("active_task_id", taskId)
                putExtra("active_task_title", taskTitle)
                putExtra("start_time", startTime)
                putExtra("end_time", endTime)
                putExtra(EXTRA_START_EPOCH_MS, startEpochMs)
                putExtra(EXTRA_END_EPOCH_MS, endEpochMs)
                putStringArrayListExtra("restricted_packages", resolvedRestricted)
                putExtra("task_started_trigger", true)
                putExtra("is_movement_task", isMovementTask)
            }

            // 4. Launch restriction wall via Android 14/15 BAL-compliant helper + full-screen intent notification
            val reqCode = (taskId.hashCode() and 0x7FFFFFFF) + 10
            val notifId = (taskId.hashCode() and 0x7FFFFFFF) + 100
            RestrictionLaunchHelper.launchRestrictionWall(
                context = context.applicationContext,
                lockIntent = lockIntent,
                performHomeFirst = resolvedRestricted.isNotEmpty(),
                requestCode = reqCode,
                postFullScreenNotification = true,
                notificationTitle = "Task Started: $taskTitle",
                notificationBody = "Application restrictions are now active.",
                notificationId = notifId,
            )
        }
    }

    @Suppress("unused")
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
            .setContentTitle("Task Started: $taskTitle")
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