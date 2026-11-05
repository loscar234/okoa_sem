package com.okoasem.mobile

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.database.sqlite.SQLiteDatabase
import android.os.Build
import android.os.Handler
import android.os.HandlerThread
import android.os.IBinder
import android.os.Looper
import android.util.Log
import androidx.core.app.NotificationCompat
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.Calendar

/**
 * Autonomous, persistent Android Foreground Service that runs task enforcement
 * continuously on the device, independent of ADB, USB debugging, or active Flutter isolates.
 *
 * Key Capabilities:
 * 1. Persistent Foreground Service with ongoing notification prevents OS from killing process.
 * 2. Uses UsageStatsManager (PACKAGE_USAGE_STATS) to accurately identify the active foreground app.
 * 3. Autonomous timestamp-based schedule evaluation (via SharedPreferences & fallback SQLite).
 * 4. Forcefully intercepts restricted apps and redirects to RestrictionScreen via SYSTEM_ALERT_WINDOW.
 */
class EnforcementForegroundService : Service() {

    companion object {
        private const val TAG = "OkoaForegroundService"
        const val CHANNEL_ID = "okoa_enforcement_service_channel"
        const val CHANNEL_NAME = "Okoa Sem Focus Guard"
        const val NOTIFICATION_ID = 9001

        const val ACTION_START = "com.okoasem.mobile.ACTION_START_ENFORCEMENT"
        const val ACTION_STOP = "com.okoasem.mobile.ACTION_STOP_ENFORCEMENT"
        const val ACTION_UPDATE_POLICY = "com.okoasem.mobile.ACTION_UPDATE_POLICY"

        private const val PREFS_NAME = "okoa_enforcement_prefs"
        private const val KEY_RESTRICTED_PACKAGES = "restricted_packages"
        private const val KEY_ENFORCEMENT_ACTIVE = "is_enforcement_active"
        private const val KEY_SCHEDULED_TASKS = "scheduled_tasks_json"
        private const val KEY_OVERRIDE_EXPIRES_AT = "override_expires_at"
        private const val KEY_ACTIVE_TASK_TITLE = "active_task_title"

        @Volatile var isRunning: Boolean = false
        private var lastBlockTime: Long = 0L
        private var lastBlockedPackage: String? = null

        fun start(context: Context) {
            val intent = Intent(context, EnforcementForegroundService::class.java).apply {
                action = ACTION_START
            }
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    context.startForegroundService(intent)
                } else {
                    context.startService(intent)
                }
                Log.d(TAG, "EnforcementForegroundService start requested.")
            } catch (e: Exception) {
                Log.e(TAG, "Failed to start EnforcementForegroundService: ${e.message}")
            }
        }

        fun stop(context: Context) {
            val intent = Intent(context, EnforcementForegroundService::class.java).apply {
                action = ACTION_STOP
            }
            try {
                context.startService(intent)
            } catch (e: Exception) {}
        }

        fun notifyPolicyUpdated(context: Context) {
            val intent = Intent(context, EnforcementForegroundService::class.java).apply {
                action = ACTION_UPDATE_POLICY
            }
            try {
                context.startService(intent)
            } catch (e: Exception) {}
        }
    }

    private var handlerThread: HandlerThread? = null
    private var backgroundHandler: Handler? = null

    private val monitorRunnable = object : Runnable {
        override fun run() {
            try {
                checkAndEnforce()
            } catch (e: Exception) {
                Log.e(TAG, "Error in enforcement loop: ${e.message}")
            }
            backgroundHandler?.postDelayed(this, 750L)
        }
    }

    override fun onCreate() {
        super.onCreate()
        isRunning = true
        createNotificationChannel()
        startForeground(NOTIFICATION_ID, buildNotification("OKOA SEM Focus Guard", "Standing by • Monitoring scheduled tasks"))

        handlerThread = HandlerThread("OkoaEnforcementThread").apply {
            start()
            backgroundHandler = Handler(looper)
            backgroundHandler?.post(monitorRunnable)
        }
        Log.d(TAG, "EnforcementForegroundService created and monitoring loop started.")
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val action = intent?.action ?: ACTION_START
        when (action) {
            ACTION_STOP -> {
                Log.d(TAG, "Stop action received. Terminating EnforcementForegroundService.")
                isRunning = false
                backgroundHandler?.removeCallbacks(monitorRunnable)
                handlerThread?.quitSafely()
                stopForeground(true)
                stopSelf()
                return START_NOT_STICKY
            }
            ACTION_UPDATE_POLICY -> {
                refreshNotification()
            }
            ACTION_START -> {
                if (backgroundHandler == null) {
                    handlerThread = HandlerThread("OkoaEnforcementThread").apply {
                        start()
                        backgroundHandler = Handler(looper)
                        backgroundHandler?.post(monitorRunnable)
                    }
                }
                refreshNotification()
            }
        }
        return START_STICKY
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onDestroy() {
        isRunning = false
        backgroundHandler?.removeCallbacks(monitorRunnable)
        handlerThread?.quitSafely()
        super.onDestroy()
        Log.d(TAG, "EnforcementForegroundService destroyed.")
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                CHANNEL_NAME,
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Persistent autonomous service maintaining focus sessions and app restrictions"
                setShowBadge(false)
            }
            val manager = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            manager?.createNotificationChannel(channel)
        }
    }

    private fun buildNotification(title: String, text: String): Notification {
        val openAppIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val pendingIntent = PendingIntent.getActivity(
            this,
            0,
            openAppIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(text)
            .setOngoing(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setContentIntent(pendingIntent)
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .build()
    }

    private fun refreshNotification() {
        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val now = System.currentTimeMillis()
        val overrideExpiresAt = prefs.getLong(KEY_OVERRIDE_EXPIRES_AT, 0L)
        val isOverridden = overrideExpiresAt > now

        val isEnforcementActive = EnforcementAccessibilityService.isEnforcementActive ||
                prefs.getBoolean(KEY_ENFORCEMENT_ACTIVE, false)
        val activeTaskTitle = prefs.getString(KEY_ACTIVE_TASK_TITLE, null)

        val notification = if (isOverridden) {
            buildNotification("OKOA SEM Focus Guard", "Override Active • Restrictions temporarily paused")
        } else if (isEnforcementActive) {
            val title = if (!activeTaskTitle.isNullOrEmpty()) "🔒 Focus Active: $activeTaskTitle" else "🔒 Focus Enforcement Active"
            buildNotification(title, "Restricted applications are locked.")
        } else {
            buildNotification("OKOA SEM Focus Guard", "Standing by • Monitoring scheduled tasks")
        }

        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
        manager?.notify(NOTIFICATION_ID, notification)
    }

    /**
     * Core monitoring logic:
     * 1. Evaluates overrides and schedule windows.
     * 2. Detects foreground package via UsageStatsManager.
     * 3. Intercepts and redirects if restricted application is active.
     */
    private fun checkAndEnforce() {
        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val now = System.currentTimeMillis()

        // 1. Check if temporary override is active
        val overrideExpiresAt = prefs.getLong(KEY_OVERRIDE_EXPIRES_AT, 0L)
        if (overrideExpiresAt > now) {
            return
        }

        // 2. Resolve active restriction policy (memory -> prefs -> fallback SQLite)
        val isTotalLockdown = EnforcementAccessibilityService.isTotalLockdownActive || prefs.getBoolean("is_total_lockdown", false)
        var isEnforcementActive = EnforcementAccessibilityService.isEnforcementActive || prefs.getBoolean(KEY_ENFORCEMENT_ACTIVE, false)
        var restrictedPackages = EnforcementAccessibilityService.restrictedPackages

        if (restrictedPackages.isEmpty()) {
            restrictedPackages = prefs.getStringSet(KEY_RESTRICTED_PACKAGES, emptySet()) ?: emptySet()
        }

        var activeTaskTitle = prefs.getString(KEY_ACTIVE_TASK_TITLE, null)

        // Autonomous timestamp-based schedule evaluation:
        // Even if Flutter is killed, check if an active task schedule window is running right now
        val activeTask = resolveActiveScheduledTask(prefs, now)
        if (activeTask != null) {
            isEnforcementActive = true
            if (activeTask.restrictedApps.isNotEmpty()) {
                restrictedPackages = activeTask.restrictedApps
            }
            if (activeTaskTitle.isNullOrEmpty()) {
                activeTaskTitle = activeTask.title
            }
        }

        if (!isTotalLockdown && (!isEnforcementActive || restrictedPackages.isEmpty())) {
            return
        }

        // 3. Detect current foreground package using UsageStatsManager (PACKAGE_USAGE_STATS)
        val currentForeground = getForegroundPackage(applicationContext) ?: return
        if (EnforcementAccessibilityService.SYSTEM_WHITELIST.contains(currentForeground)) {
            return
        }

        val shouldBlock = isTotalLockdown || restrictedPackages.contains(currentForeground)
        if (shouldBlock) {
            if (now - lastBlockTime < 1000L && lastBlockedPackage == currentForeground) {
                return
            }
            lastBlockTime = now
            lastBlockedPackage = currentForeground
            Log.d(TAG, "Autonomous interception: blocking foreground package $currentForeground")

            val lockIntent = Intent(applicationContext, MainActivity::class.java).apply {
                action = "com.okoasem.mobile.RESTRICTION_LOCK"
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra("blocked_package", currentForeground)
                putExtra("active_task_title", activeTaskTitle ?: "Scheduled Focus Session")
            }

            // Forcefully kick the user out of the restricted app via AccessibilityService if running
            EnforcementAccessibilityService.instance?.let { service ->
                try {
                    service.performGlobalAction(android.accessibilityservice.AccessibilityService.GLOBAL_ACTION_HOME)
                } catch (e: Exception) {}
                try {
                    service.startActivity(lockIntent)
                } catch (e: Exception) {}
            }

            // Also launch directly from application context (authorized via SYSTEM_ALERT_WINDOW / Foreground Service)
            try {
                startActivity(lockIntent)
            } catch (e: Exception) {
                Log.e(TAG, "Failed to launch restriction activity: ${e.message}")
            }

            // Dispatch callback to Flutter method channel if alive
            Handler(Looper.getMainLooper()).post {
                EnforcementAccessibilityService.blockedAppCallback?.invoke(currentForeground)
            }
        }
    }

    /**
     * Accurately determines the current top foreground application package using UsageStatsManager.
     * Operates completely autonomously without ADB or debugging tools.
     */
    private fun getForegroundPackage(context: Context): String? {
        val usm = context.getSystemService(Context.USAGE_STATS_SERVICE) as? UsageStatsManager ?: return null
        val now = System.currentTimeMillis()
        val events = usm.queryEvents(now - 4000L, now)
        val event = UsageEvents.Event()
        var topPackage: String? = null

        while (events.hasNextEvent()) {
            events.getNextEvent(event)
            if (event.eventType == UsageEvents.Event.ACTIVITY_RESUMED ||
                event.eventType == UsageEvents.Event.MOVE_TO_FOREGROUND) {
                topPackage = event.packageName
            }
        }

        if (topPackage != null) return topPackage

        // Fallback to queryUsageStats if no transition events in recent window
        val stats = usm.queryUsageStats(UsageStatsManager.INTERVAL_DAILY, now - 30000L, now)
        if (!stats.isNullOrEmpty()) {
            val mostRecent = stats.maxByOrNull { it.lastTimeUsed }
            if (mostRecent != null && (now - mostRecent.lastTimeUsed) < 5000L) {
                return mostRecent.packageName
            }
        }
        return null
    }

    data class ScheduledTaskInfo(
        val id: String,
        val title: String,
        val restrictedApps: Set<String>
    )

    /**
     * Resolves currently active task schedule based on wall-clock time:
     * 1. Checks SharedPreferences cached schedule array.
     * 2. Fallback to direct read-only query of local SQLite database (okoa_sem.sqlite).
     */
    private fun resolveActiveScheduledTask(prefs: android.content.SharedPreferences, now: Long): ScheduledTaskInfo? {
        // 1. Try SharedPreferences JSON cache
        val jsonStr = prefs.getString(KEY_SCHEDULED_TASKS, null)
        if (!jsonStr.isNullOrEmpty()) {
            try {
                val array = JSONArray(jsonStr)
                for (i in 0 until array.length()) {
                    val obj = array.getJSONObject(i)
                    val startEpochMs = obj.optLong("startEpochMs", 0L)
                    val endEpochMs = obj.optLong("endEpochMs", 0L)
                    if (now in startEpochMs..endEpochMs) {
                        val taskId = obj.optString("id", "")
                        val title = obj.optString("title", "Focus Session")
                        val appsArray = obj.optJSONArray("restrictedApps")
                        val apps = mutableSetOf<String>()
                        if (appsArray != null) {
                            for (j in 0 until appsArray.length()) {
                                apps.add(appsArray.getString(j))
                            }
                        }
                        return ScheduledTaskInfo(taskId, title, apps)
                    }
                }
            } catch (e: Exception) {
                Log.w(TAG, "Error parsing scheduled tasks JSON: ${e.message}")
            }
        }

        // 2. Fallback to reading the local SQLite database file directly
        try {
            val dbFile = File(applicationContext.filesDir.parentFile, "app_flutter/okoa_sem.sqlite")
            if (dbFile.exists()) {
                SQLiteDatabase.openDatabase(dbFile.absolutePath, null, SQLiteDatabase.OPEN_READONLY).use { db ->
                    val cal = Calendar.getInstance()
                    val currentHour = cal.get(Calendar.HOUR_OF_DAY)
                    val currentMinute = cal.get(Calendar.MINUTE)
                    val currentTotalMinutes = currentHour * 60 + currentMinute

                    val cursor = db.rawQuery(
                        "SELECT id, title, start_time, duration_minutes, restricted_apps FROM local_tasks WHERE is_archived = 0 AND start_time IS NOT NULL",
                        null
                    )
                    cursor.use { c ->
                        val idCol = c.getColumnIndex("id")
                        val titleCol = c.getColumnIndex("title")
                        val startCol = c.getColumnIndex("start_time")
                        val durCol = c.getColumnIndex("duration_minutes")
                        val appsCol = c.getColumnIndex("restricted_apps")

                        while (c.moveToNext()) {
                            val startStr = if (startCol >= 0) c.getString(startCol) else null
                            val duration = if (durCol >= 0) c.getInt(durCol) else 30
                            if (!startStr.isNullOrEmpty() && startStr.contains(":")) {
                                val parts = startStr.split(":")
                                val sHour = parts[0].toIntOrNull() ?: continue
                                val sMin = parts[1].toIntOrNull() ?: continue
                                val startMinTotal = sHour * 60 + sMin
                                val endMinTotal = startMinTotal + if (duration > 0) duration else 30

                                if (currentTotalMinutes in startMinTotal until endMinTotal) {
                                    val id = if (idCol >= 0) c.getString(idCol) else ""
                                    val title = if (titleCol >= 0) c.getString(titleCol) else "Focus Session"
                                    val appsRaw = if (appsCol >= 0) c.getString(appsCol) else "[]"
                                    val apps = mutableSetOf<String>()
                                    try {
                                        val jsonArr = JSONArray(appsRaw)
                                        for (k in 0 until jsonArr.length()) {
                                            apps.add(jsonArr.getString(k))
                                        }
                                    } catch (_: Exception) {}
                                    return ScheduledTaskInfo(id, title, apps)
                                }
                            }
                        }
                    }
                }
            }
        } catch (e: Exception) {
            Log.w(TAG, "Error querying SQLite database fallback: ${e.message}")
        }

        return null
    }
}
