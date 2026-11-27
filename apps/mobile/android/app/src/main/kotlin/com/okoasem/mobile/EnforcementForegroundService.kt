package com.okoasem.mobile

import android.Manifest
import android.app.KeyguardManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Build
import android.os.Handler
import android.os.HandlerThread
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import android.provider.Settings
import android.util.Log
import androidx.core.app.NotificationCompat

/**
 * Autonomous, persistent Android Foreground Service that owns both background
 * movement cadence verification and foreground app enforcement, independent of
 * Flutter isolates or screen lock state.
 *
 * Architecture:
 * - Hardware step sensors (`TYPE_STEP_COUNTER` + optional `TYPE_STEP_DETECTOR`) push
 *   event-driven callbacks to [MovementLeaseManager] only while movement monitoring is needed.
 * - The 750ms monitor loop checks monotonic lease expiration, evaluates strict vs
 *   movement-gated restrictions, updates the ongoing notification, and immediately re-locks
 *   any open restricted app when a movement lease expires.
 */
class EnforcementForegroundService : Service(), SensorEventListener {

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
            } catch (_: Exception) {}
        }

        fun notifyPolicyUpdated(context: Context) {
            val intent = Intent(context, EnforcementForegroundService::class.java).apply {
                action = ACTION_UPDATE_POLICY
            }
            try {
                context.startService(intent)
            } catch (_: Exception) {}
        }
    }

    private var handlerThread: HandlerThread? = null
    private var backgroundHandler: Handler? = null

    private var sensorManager: SensorManager? = null
    private var stepCounterSensor: Sensor? = null
    private var stepDetectorSensor: Sensor? = null
    private var isSensorRegistered: Boolean = false
    private var hasStepDetector: Boolean = false

    private var leaseManager: MovementLeaseManager? = null
    private var lastNotificationSignature: String = ""
    private var hasAlertedMalfunctioning: Boolean = false

    private val monitorRunnable = object : Runnable {
        override fun run() {
            try {
                checkAndEnforce()
                checkAccessibilityServiceHealth()
            } catch (t: Throwable) {
                Log.e(TAG, "Error in enforcement loop: ${t.message}", t)
            }
            backgroundHandler?.postDelayed(this, 750L)
        }
    }

    override fun onCreate() {
        super.onCreate()
        isRunning = true
        createNotificationChannel()
        startForeground(
            NOTIFICATION_ID,
            buildNotification("OKOA SEM Focus Guard", "Standing by • Monitoring scheduled tasks"),
        )

        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        leaseManager = MovementLeaseManager(
            cadenceDetector = MovementCadenceDetector(),
            store = SharedPrefsMovementStateStore(prefs),
            bootSessionProvider = AndroidBootSessionProvider(applicationContext),
            initialNowElapsedMs = SystemClock.elapsedRealtime(),
        ).also { mgr ->
            NativeMovementRuntime.publishSnapshot(
                mgr.snapshotAt(SystemClock.elapsedRealtime(), System.currentTimeMillis()),
            )
        }

        sensorManager = getSystemService(Context.SENSOR_SERVICE) as? SensorManager
        stepCounterSensor = sensorManager?.getDefaultSensor(Sensor.TYPE_STEP_COUNTER)
        stepDetectorSensor = sensorManager?.getDefaultSensor(Sensor.TYPE_STEP_DETECTOR)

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
                unregisterSensors()
                backgroundHandler?.removeCallbacks(monitorRunnable)
                handlerThread?.quitSafely()
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                    stopForeground(STOP_FOREGROUND_REMOVE)
                } else {
                    @Suppress("DEPRECATION")
                    stopForeground(true)
                }
                stopSelf()
                return START_NOT_STICKY
            }
            ACTION_UPDATE_POLICY -> {
                DailyLockdownReceiver.scheduleNextAlarms(applicationContext)
                backgroundHandler?.post {
                    try {
                        checkAndEnforce()
                    } catch (e: Exception) {
                        Log.e(TAG, "Policy update check failed: ${e.message}")
                    }
                }
            }
            ACTION_START -> {
                DailyLockdownReceiver.scheduleNextAlarms(applicationContext)
                if (backgroundHandler == null) {
                    handlerThread = HandlerThread("OkoaEnforcementThread").apply {
                        start()
                        backgroundHandler = Handler(looper)
                        backgroundHandler?.post(monitorRunnable)
                    }
                }
                backgroundHandler?.post {
                    try {
                        checkAndEnforce()
                    } catch (_: Exception) {}
                }
            }
        }
        return START_STICKY
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onDestroy() {
        isRunning = false
        unregisterSensors()
        backgroundHandler?.removeCallbacks(monitorRunnable)
        handlerThread?.quitSafely()
        super.onDestroy()
        Log.d(TAG, "EnforcementForegroundService destroyed.")
    }

    override fun onSensorChanged(event: SensorEvent?) {
        if (event == null) return
        val mgr = leaseManager ?: return
        val nowElapsed = SystemClock.elapsedRealtime()
        val nowWall = System.currentTimeMillis()

        when (event.sensor.type) {
            Sensor.TYPE_STEP_COUNTER -> {
                val rawSteps = event.values.firstOrNull()?.toLong() ?: return
                val snapshot = mgr.onRawStepCounterReading(
                    rawSteps = rawSteps,
                    nowMs = nowElapsed,
                    useForCadence = !hasStepDetector,
                    nowWallMs = nowWall,
                )
                NativeMovementRuntime.publishRawSteps(rawSteps.toInt())
                NativeMovementRuntime.publishSnapshot(snapshot)
                enforceWithCurrentState(nowWall, nowElapsed, snapshot)
            }
            Sensor.TYPE_STEP_DETECTOR -> {
                val snapshot = mgr.onStepDetectorPulse(
                    nowMs = nowElapsed,
                    nowWallMs = nowWall,
                )
                NativeMovementRuntime.publishSnapshot(snapshot)
                enforceWithCurrentState(nowWall, nowElapsed, snapshot)
            }
        }
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {
        // Do not tear down tracking on temporary accuracy calibration hints.
    }

    private fun canReadHardwareSteps(): Boolean {
        if (stepCounterSensor == null) return false
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            checkSelfPermission(Manifest.permission.ACTIVITY_RECOGNITION) == PackageManager.PERMISSION_GRANTED
        } else {
            true
        }
    }

    private fun updateSensorRegistration(shouldListen: Boolean) {
        if (shouldListen) {
            if (!canReadHardwareSteps()) {
                if (isSensorRegistered) unregisterSensors()
                return
            }
            if (!isSensorRegistered) {
                val sm = sensorManager ?: return
                val counter = stepCounterSensor ?: return
                val registered = sm.registerListener(
                    this,
                    counter,
                    SensorManager.SENSOR_DELAY_NORMAL,
                    backgroundHandler,
                )
                var detectorRegistered = false
                if (stepDetectorSensor != null) {
                    detectorRegistered = sm.registerListener(
                        this,
                        stepDetectorSensor,
                        SensorManager.SENSOR_DELAY_NORMAL,
                        backgroundHandler,
                    )
                }
                isSensorRegistered = registered
                hasStepDetector = detectorRegistered
                NativeMovementRuntime.isServiceSensorOwnerActive = registered
                Log.d(TAG, "Registered movement hardware sensors (counter=$registered, detector=$detectorRegistered)")
            }
        } else if (isSensorRegistered) {
            unregisterSensors()
        }
    }

    private fun unregisterSensors() {
        if (isSensorRegistered) {
            try {
                sensorManager?.unregisterListener(this)
            } catch (_: Exception) {}
            isSensorRegistered = false
            hasStepDetector = false
            NativeMovementRuntime.isServiceSensorOwnerActive = false
            Log.d(TAG, "Unregistered movement hardware sensors to save battery.")
        }
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                CHANNEL_NAME,
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = "Persistent autonomous service maintaining focus sessions and movement-gated restrictions"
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
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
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

    private fun refreshNotificationIfNeeded(
        isOverridden: Boolean,
        policy: EvaluatedEnforcementPolicy,
        movementSnapshot: MovementNativeSnapshot?,
        isTotalLockdown: Boolean = false,
    ) {
        val (title, text) = when {
            isTotalLockdown -> Pair(
                "7:00 AM Plan Required • Device Restricted",
                "Create at least one valid task for today to unlock applications.",
            )
            isOverridden -> Pair(
                "OKOA SEM Focus Guard",
                "Override Active • Restrictions temporarily paused",
            )
            policy.activeMovementOccurrences.isNotEmpty() && movementSnapshot != null -> {
                val steps = movementSnapshot.accumulatedSteps
                val target = movementSnapshot.targetSteps
                when {
                    !movementSnapshot.sensorAvailable -> Pair(
                        "Movement Sensor Unavailable",
                        "Apps remain restricted until step permissions/sensor recover",
                    )
                    policy.strictRestrictedApps.isNotEmpty() && movementSnapshot.isMoving -> Pair(
                        "Moving • Strict Apps Locked",
                        "$steps / $target steps • Movement apps unlocked, strict rules active",
                    )
                    movementSnapshot.isMoving -> Pair(
                        "Moving • Restricted Apps Unlocked",
                        "$steps / $target steps • Keep walking to stay unlocked",
                    )
                    movementSnapshot.activityStatus == MovementActivityStatus.VERIFYING -> Pair(
                        "Verifying Movement • ${movementSnapshot.recentStepsInWindow}/12 steps",
                        "$steps / $target steps • Walk continuously to unlock apps",
                    )
                    policy.hasAnyRestrictions -> Pair(
                        "Movement Paused • Apps Restricted",
                        "$steps / $target steps • Start walking to unlock apps",
                    )
                    else -> Pair(
                        "Movement Tracking Active",
                        "$steps / $target steps recorded",
                    )
                }
            }
            policy.hasAnyRestrictions -> {
                val label = policy.primaryTaskTitle.ifEmpty { "Focus Session" }
                Pair("Focus Active: $label", "Restricted applications are locked.")
            }
            else -> Pair("OKOA SEM Focus Guard", "Standing by • Monitoring scheduled tasks")
        }

        val signature = "$title|$text"
        if (signature == lastNotificationSignature) return
        lastNotificationSignature = signature
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
        manager?.notify(NOTIFICATION_ID, buildNotification(title, text))
    }

    private fun checkAndEnforce() {
        val nowWall = System.currentTimeMillis()
        val nowElapsed = SystemClock.elapsedRealtime()
        enforceWithCurrentState(nowWall, nowElapsed, null)
    }

    /**
     * Monitors accessibility service health: detects when system setting is ON
     * but binder is dead (MALFUNCTIONING state). Logs, attempts resync, and
     * alerts user via high-priority notification (once per malfunction episode).
     */
    private fun checkAccessibilityServiceHealth() {
        try {
            val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val enabledSetting = Settings.Secure.getString(contentResolver, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES) ?: ""
            val componentName = ComponentName(packageName, EnforcementAccessibilityService::class.java.name).flattenToString()
            val settingEnabled = enabledSetting.contains(componentName)

            val binderAlive = EnforcementAccessibilityService.isBinderConnected
            val internalRunning = EnforcementAccessibilityService.isServiceRunning

            // MALFUNCTIONING: setting ON but binder dead
            val isMalfunctioning = settingEnabled && (!binderAlive || !internalRunning)

            if (isMalfunctioning) {
                Log.w(TAG, "ACCESSIBILITY MALFUNCTIONING: Setting=ON, Binder=$binderAlive, InternalRunning=$internalRunning")
                // Attempt to resync policy to see if it self-recovers
                EnforcementForegroundService.notifyPolicyUpdated(applicationContext)
                // Alert user via high-priority notification (ONCE per episode)
                if (!hasAlertedMalfunctioning) {
                    showMalfunctioningAlert()
                    hasAlertedMalfunctioning = true
                }
            } else if (hasAlertedMalfunctioning) {
                // Service recovered to ENABLED/DISABLED — reset guard for next episode
                hasAlertedMalfunctioning = false
            }
        } catch (t: Throwable) {
            Log.e(TAG, "Failed to check accessibility service health", t)
        }
    }

    private fun showMalfunctioningAlert() {
        try {
            val notificationManager = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return
            val channelId = "okoa_malfunctioning_alert"
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val channel = NotificationChannel(
                    channelId,
                    "Accessibility Service Alerts",
                    NotificationManager.IMPORTANCE_HIGH
                ).apply {
                    description = "Critical alerts when accessibility service binder dies unexpectedly"
                    enableVibration(true)
                    setBypassDnd(true)
                }
                notificationManager.createNotificationChannel(channel)
            }

            val intent = Intent(applicationContext, MainActivity::class.java).apply {
                action = "com.okoasem.mobile.MALFUNCTIONING_ALERT"
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
            }
            val pendingIntent = PendingIntent.getActivity(
                this,
                9999,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            val notification = NotificationCompat.Builder(this, channelId)
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle("⚠️ Accessibility Service Malfunctioning")
                .setContentText("Tap to open settings and toggle the service OFF then ON to restore enforcement.")
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .setCategory(NotificationCompat.CATEGORY_ALARM)
                .setFullScreenIntent(pendingIntent, true)
                .setContentIntent(pendingIntent)
                .setAutoCancel(true)
                .setOngoing(true)
                .build()

            notificationManager.notify(9999, notification)
        } catch (t: Throwable) {
            Log.e(TAG, "Failed to show malfunctioning alert", t)
        }
    }

    private fun isDeviceInteractiveAndUnlocked(): Boolean {
        val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager
        if (pm != null && !pm.isInteractive) return false
        val km = getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
        if (km != null && km.isKeyguardLocked) return false
        return true
    }

    private fun enforceWithCurrentState(
        nowWall: Long,
        nowElapsed: Long,
        existingSnapshot: MovementNativeSnapshot?,
    ) {
        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val mgr = leaseManager ?: return

        // Evaluate 7:00 AM unplanned-day lockdown completely offline and separately from task policies
        val unplannedDecision = EnforcementPolicyValidator.evaluateAndSyncUnplannedLockdown(
            context = applicationContext,
            prefs = prefs,
            nowWallMs = nowWall,
        )
        if (unplannedDecision.isTotalLockdownActive) {
            updateSensorRegistration(false)
            if (EnforcementAccessibilityService.isEnforcementActive ||
                EnforcementAccessibilityService.restrictedPackages.isNotEmpty()
            ) {
                EnforcementPolicyValidator.clearStaleEnforcement(applicationContext, prefs)
            }
            refreshNotificationIfNeeded(
                isOverridden = false,
                policy = EvaluatedEnforcementPolicy(),
                movementSnapshot = null,
                isTotalLockdown = true,
            )

            if (!isDeviceInteractiveAndUnlocked()) {
                return
            }
            val currentForeground = getForegroundPackage(applicationContext) ?: return
            if (EnforcementAccessibilityService.SYSTEM_WHITELIST.contains(currentForeground)) {
                return
            }
            if (nowWall - lastBlockTime < 1000L && lastBlockedPackage == currentForeground) {
                return
            }
            lastBlockTime = nowWall
            lastBlockedPackage = currentForeground
            Log.d(TAG, "Unplanned-day total lockdown intercepting foreground package $currentForeground")

            val lockIntent = Intent(applicationContext, MainActivity::class.java).apply {
                action = "com.okoasem.mobile.RESTRICTION_LOCK"
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra("is_total_lockdown", true)
            }

            EnforcementAccessibilityService.instance?.let { service ->
                try {
                    service.performGlobalAction(android.accessibilityservice.AccessibilityService.GLOBAL_ACTION_HOME)
                } catch (_: Exception) {}
                try {
                    service.startActivity(lockIntent)
                } catch (_: Exception) {}
            }

            try {
                startActivity(lockIntent)
            } catch (e: Exception) {
                Log.e(TAG, "Failed to launch unplanned-day lockdown activity: ${e.message}")
            }
            return
        }

        val isOverridden = EnforcementPolicyValidator.isOverrideActive(prefs, nowWall)
        if (isOverridden) {
            updateSensorRegistration(false)
            mgr.evaluateTick(nowElapsed, nowWall)
            refreshNotificationIfNeeded(true, EvaluatedEnforcementPolicy(), null)
            return
        }

        // Re-sync lease manager with active scheduled movement tasks + any manual UI session
        val basePolicy = EnforcementPolicyValidator.resolveActivePolicy(
            context = applicationContext,
            prefs = prefs,
            nowWallMs = nowWall,
            leaseManager = mgr,
            nowElapsedMs = nowElapsed,
        )

        val combinedMovementSpecs = mutableListOf<MovementOccurrenceSpec>().apply {
            addAll(basePolicy.activeMovementOccurrences)
            NativeMovementRuntime.getManualSession()?.let { manual ->
                if (none { it.occurrenceId == manual.occurrenceId } &&
                    !mgr.getCompletedOccurrenceIds().contains(manual.occurrenceId)
                ) {
                    add(manual)
                }
            }
        }

        val sensorHealthy = canReadHardwareSteps()
        updateSensorRegistration(combinedMovementSpecs.isNotEmpty())

        val snapshot = existingSnapshot ?: mgr.syncActiveOccurrences(
            specs = combinedMovementSpecs,
            sensorAvailable = sensorHealthy,
            nowElapsedMs = nowElapsed,
            nowWallMs = nowWall,
        )
        NativeMovementRuntime.publishSnapshot(snapshot)

        // Resolve final policy using latest completed IDs & unlock lease
        val finalPolicy = EnforcementPolicyValidator.resolveActivePolicy(
            context = applicationContext,
            prefs = prefs,
            nowWallMs = nowWall,
            leaseManager = mgr,
            nowElapsedMs = nowElapsed,
        )

        var restrictedPackages = finalPolicy.effectiveRestrictedApps
        var isEnforcementActive = finalPolicy.hasAnyRestrictions
        var activeTaskTitle = finalPolicy.primaryTaskTitle

        if (isEnforcementActive) {
            EnforcementAccessibilityService.isEnforcementActive = true
            EnforcementAccessibilityService.restrictedPackages = restrictedPackages
            val editor = prefs.edit()
                .putStringSet(KEY_RESTRICTED_PACKAGES, restrictedPackages)
                .putBoolean(KEY_ENFORCEMENT_ACTIVE, true)
                .putString(KEY_ACTIVE_TASK_TITLE, activeTaskTitle)
            if (finalPolicy.maxEndEpochMs > 0L) {
                editor.putLong(EnforcementPolicyValidator.KEY_ACTIVE_WINDOW_END_MS, finalPolicy.maxEndEpochMs)
            }
            editor.apply()
        } else {
            val activeWindowEndMs = prefs.getLong(EnforcementPolicyValidator.KEY_ACTIVE_WINDOW_END_MS, 0L)
            val hasAuthoritativeStore =
                prefs.contains(KEY_SCHEDULED_TASKS) ||
                EnforcementPolicyValidator.getDatabaseFile(applicationContext).exists() ||
                (activeWindowEndMs > 0L && nowWall >= activeWindowEndMs)

            if (hasAuthoritativeStore && (EnforcementAccessibilityService.isEnforcementActive || EnforcementAccessibilityService.restrictedPackages.isNotEmpty())) {
                EnforcementPolicyValidator.clearStaleEnforcement(applicationContext, prefs)
            } else if (!hasAuthoritativeStore) {
                restrictedPackages = EnforcementAccessibilityService.restrictedPackages
                if (restrictedPackages.isEmpty()) {
                    restrictedPackages = prefs.getStringSet(KEY_RESTRICTED_PACKAGES, emptySet()) ?: emptySet()
                }
                isEnforcementActive = (EnforcementAccessibilityService.isEnforcementActive || prefs.getBoolean(KEY_ENFORCEMENT_ACTIVE, false)) &&
                    restrictedPackages.isNotEmpty()
                activeTaskTitle = prefs.getString(KEY_ACTIVE_TASK_TITLE, null) ?: "Scheduled Focus Session"
            }
        }

        refreshNotificationIfNeeded(false, finalPolicy, snapshot)

        if (!isEnforcementActive || restrictedPackages.isEmpty()) {
            return
        }

        // Check foreground package using UsageStatsManager; immediately re-locks open app if lease expired!
        val currentForeground = getForegroundPackage(applicationContext) ?: return
        if (EnforcementAccessibilityService.SYSTEM_WHITELIST.contains(currentForeground)) {
            return
        }

        val shouldBlock = restrictedPackages.contains(currentForeground)
        if (shouldBlock) {
            if (nowWall - lastBlockTime < 1000L && lastBlockedPackage == currentForeground) {
                return
            }
            lastBlockTime = nowWall
            lastBlockedPackage = currentForeground
            Log.d(TAG, "Autonomous interception: blocking foreground package $currentForeground")

            val lockIntent = Intent(applicationContext, MainActivity::class.java).apply {
                action = "com.okoasem.mobile.RESTRICTION_LOCK"
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra("blocked_package", currentForeground)
                putExtra("active_task_title", activeTaskTitle.ifEmpty { "Scheduled Focus Session" })
                putExtra("is_movement_task", finalPolicy.movementRestrictedApps.contains(currentForeground))
                putExtra("active_occurrence_id", snapshot.occurrenceId)
                putExtra("accumulated_steps", snapshot.accumulatedSteps)
                putExtra("target_steps", snapshot.targetSteps)
                putExtra("movement_status", snapshot.activityStatus.wireName)
                putExtra("is_moving", snapshot.isMoving)
            }

            EnforcementAccessibilityService.instance?.let { service ->
                try {
                    service.performGlobalAction(android.accessibilityservice.AccessibilityService.GLOBAL_ACTION_HOME)
                } catch (_: Exception) {}
                try {
                    service.startActivity(lockIntent)
                } catch (_: Exception) {}
            }

            try {
                startActivity(lockIntent)
            } catch (e: Exception) {
                Log.e(TAG, "Failed to launch restriction activity: ${e.message}")
            }

            Handler(Looper.getMainLooper()).post {
                EnforcementAccessibilityService.blockedAppCallback?.invoke(currentForeground)
            }
        }
    }

    private fun getForegroundPackage(context: Context): String? {
        val usm = context.getSystemService(Context.USAGE_STATS_SERVICE) as? UsageStatsManager ?: return null
        val now = System.currentTimeMillis()
        val events = usm.queryEvents(now - 4000L, now)
        val event = UsageEvents.Event()
        var topPackage: String? = null

        while (events.hasNextEvent()) {
            events.getNextEvent(event)
            if (event.eventType == UsageEvents.Event.ACTIVITY_RESUMED ||
                event.eventType == UsageEvents.Event.MOVE_TO_FOREGROUND
            ) {
                topPackage = event.packageName
            }
        }

        if (topPackage != null) return topPackage

        val stats = usm.queryUsageStats(UsageStatsManager.INTERVAL_DAILY, now - 30000L, now)
        if (!stats.isNullOrEmpty()) {
            val mostRecent = stats.maxByOrNull { it.lastTimeUsed }
            if (mostRecent != null && (now - mostRecent.lastTimeUsed) < 5000L) {
                return mostRecent.packageName
            }
        }
        return null
    }
}
