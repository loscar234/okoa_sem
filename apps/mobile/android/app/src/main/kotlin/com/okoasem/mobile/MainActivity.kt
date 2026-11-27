package com.okoasem.mobile

import android.app.AlarmManager
import android.app.AppOpsManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.os.Process
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
private val ENFORCEMENT_CHANNEL = "com.okoasem/enforcement_channel"
private val CAPABILITY_CHANNEL = "com.okoasem/platform_capabilities"
private val LOCKDOWN_CHANNEL = "com.okoasem.mobile/lockdown"
private var stepSensorAdapter: StepSensorAdapter? = null
private var pendingBlockedPackage: String? = null
private var pendingTotalLockdownTrigger: Boolean = false

override fun onCreate(savedInstanceState: Bundle?) {
    super.onCreate(savedInstanceState)
    val prefs = applicationContext.getSharedPreferences(EnforcementPolicyValidator.PREFS_NAME, Context.MODE_PRIVATE)
    EnforcementPolicyValidator.evaluateAndSyncUnplannedLockdown(
        context = applicationContext,
        prefs = prefs,
        nowWallMs = System.currentTimeMillis(),
        forceRefresh = true,
    )
    DailyLockdownReceiver.scheduleNextAlarms(applicationContext)
    // Start autonomous enforcement foreground service on launch
    EnforcementForegroundService.start(applicationContext)
}

override fun onNewIntent(intent: Intent) {
    super.onNewIntent(intent)
    setIntent(intent)
    handleBlockedPackageIntent(intent)
}

override fun onResume() {
    super.onResume()
    val prefs = applicationContext.getSharedPreferences(EnforcementPolicyValidator.PREFS_NAME, Context.MODE_PRIVATE)
    EnforcementPolicyValidator.evaluateAndSyncUnplannedLockdown(
        context = applicationContext,
        prefs = prefs,
        nowWallMs = System.currentTimeMillis(),
        forceRefresh = true,
    )
    DailyLockdownReceiver.scheduleNextAlarms(applicationContext)
    handleBlockedPackageIntent(intent)
    EnforcementForegroundService.start(applicationContext)
}

private fun handleBlockedPackageIntent(intent: Intent?) {
    val safeIntent = intent ?: return
    val isTotalLockdownTrigger = safeIntent.getBooleanExtra("is_total_lockdown", false)
    if (isTotalLockdownTrigger) {
        safeIntent.removeExtra("is_total_lockdown")
        safeIntent.removeExtra("blocked_package")
        safeIntent.removeExtra("task_started_trigger")
        pendingBlockedPackage = null
        val messenger = flutterEngine?.dartExecutor?.binaryMessenger
        if (messenger != null) {
            MethodChannel(messenger, LOCKDOWN_CHANNEL).invokeMethod("onTotalLockdownTriggered", null)
        } else {
            pendingTotalLockdownTrigger = true
        }
        return
    }

    val blockedPackage = safeIntent.getStringExtra("blocked_package")
    val taskTitle = safeIntent.getStringExtra("active_task_title")
    val isTaskStarted = safeIntent.getBooleanExtra("task_started_trigger", false)
    if (!blockedPackage.isNullOrEmpty() || isTaskStarted) {
        safeIntent.removeExtra("blocked_package")
        safeIntent.removeExtra("task_started_trigger")
        val pkg = if (!blockedPackage.isNullOrEmpty()) blockedPackage else "Application"
        pendingBlockedPackage = pkg
        val messenger = flutterEngine?.dartExecutor?.binaryMessenger
        if (messenger != null) {
            MethodChannel(messenger, ENFORCEMENT_CHANNEL).invokeMethod(
                "onAppBlocked",
                mapOf("packageName" to pkg, "taskTitle" to taskTitle)
            )
        }
    }
}

override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)

    stepSensorAdapter = StepSensorAdapter(applicationContext, flutterEngine.dartExecutor.binaryMessenger).apply { setup() }

    val lockdownChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, LOCKDOWN_CHANNEL)
    lockdownChannel.setMethodCallHandler { call, result ->
        when (call.method) {
            "enableLockdown" -> {
                val dayKey = call.argument<String>("dayKey")
                EnforcementPolicyValidator.setLockdownStateFromFlutter(applicationContext, true, dayKey)
                result.success(null)
            }
            "disableLockdown" -> {
                val dayKey = call.argument<String>("dayKey")
                EnforcementPolicyValidator.setLockdownStateFromFlutter(applicationContext, false, dayKey)
                result.success(null)
            }
            "setUserAuthenticated" -> {
                val authenticated = call.argument<Boolean>("authenticated") ?: false
                EnforcementPolicyValidator.setUserAuthenticated(applicationContext, authenticated)
                result.success(null)
            }
            "evaluateTotalLockdownNow" -> {
                val prefs = applicationContext.getSharedPreferences(EnforcementPolicyValidator.PREFS_NAME, Context.MODE_PRIVATE)
                val decision = EnforcementPolicyValidator.evaluateAndSyncUnplannedLockdown(
                    context = applicationContext,
                    prefs = prefs,
                    nowWallMs = System.currentTimeMillis(),
                    forceRefresh = true,
                )
                result.success(decision.isTotalLockdownActive)
            }
            else -> result.notImplemented()
        }
    }

    if (pendingTotalLockdownTrigger) {
        pendingTotalLockdownTrigger = false
        lockdownChannel.invokeMethod("onTotalLockdownTriggered", null)
    }

    val enforcementChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, ENFORCEMENT_CHANNEL)
    EnforcementAccessibilityService.accessibilityStatusCallback = { status ->
        enforcementChannel.invokeMethod("onAccessibilityStatusChanged", status)
    }
    enforcementChannel.invokeMethod(
        "onAccessibilityStatusChanged",
        EnforcementAccessibilityService.getAccessibilityStatus(applicationContext),
    )
    EnforcementAccessibilityService.blockedAppCallback = { blockedPackage ->
        enforcementChannel.invokeMethod("onAppBlocked", mapOf("packageName" to blockedPackage))
    }

    val pending = pendingBlockedPackage
    if (pending != null) {
        pendingBlockedPackage = null
        enforcementChannel.invokeMethod("onAppBlocked", mapOf("packageName" to pending))
    }

    enforcementChannel.setMethodCallHandler { call, result ->
        when (call.method) {
            "isAccessibilityServiceActive" -> result.success(EnforcementAccessibilityService.isServiceRunning)
            "isAccessibilityServiceEnabled" -> result.success(isAccessibilityServiceEnabled())
            "getAccessibilityServiceStatus" -> result.success(
                EnforcementAccessibilityService.getAccessibilityStatus(applicationContext),
            )
            "isEnforcementActive" -> result.success(EnforcementAccessibilityService.isEnforcementActive)
            "setEnforcementActive" -> {
                val active = call.argument<Boolean>("active") ?: false
                EnforcementAccessibilityService.isEnforcementActive = active
                try {
                    val prefs = applicationContext.getSharedPreferences("okoa_enforcement_prefs", Context.MODE_PRIVATE)
                    prefs.edit().putBoolean("is_enforcement_active", active).apply()
                } catch (e: Exception) {}
                EnforcementForegroundService.notifyPolicyUpdated(applicationContext)
                result.success(active)
            }
            "updateRestrictedPackages" -> {
                val packages = call.argument<List<String>>("packages") ?: emptyList()
                EnforcementAccessibilityService.updateRestrictedPackages(packages, applicationContext)
                EnforcementForegroundService.notifyPolicyUpdated(applicationContext)
                result.success(null)
            }
            "getRestrictedPackages" -> result.success(EnforcementAccessibilityService.restrictedPackages.toList())
            "getLatestBlockedPackage" -> {
                val pkg = pendingBlockedPackage
                pendingBlockedPackage = null
                result.success(pkg)
            }
            "requestAccessibilitySettings" -> {
                startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS).apply { flags = Intent.FLAG_ACTIVITY_NEW_TASK })
                result.success(null)
            }
            "scheduleTaskStartTrigger" -> {
                val taskId = call.argument<String>("taskId") ?: ""
                val taskTitle = call.argument<String>("taskTitle") ?: ""
                val startTime = call.argument<String>("startTime") ?: ""
                val endTime = call.argument<String>("endTime") ?: ""
                val startEpochMs = call.argument<Number>("startEpochMs")?.toLong() ?: 0L
                val explicitEndEpochMs = call.argument<Number>("endEpochMs")?.toLong() ?: 0L
                val packages = call.argument<List<String>>("restrictedPackages") ?: emptyList()

                if (taskId.isNotEmpty() && startEpochMs > System.currentTimeMillis()) {
                    val derivedEndMs = if (explicitEndEpochMs > startEpochMs) {
                        explicitEndEpochMs
                    } else {
                        computeEndEpochMs(startEpochMs, startTime, endTime)
                    }
                    scheduleTaskStartAlarm(
                        context = applicationContext,
                        taskId = taskId,
                        taskTitle = taskTitle,
                        startTime = startTime,
                        endTime = endTime,
                        startEpochMs = startEpochMs,
                        endEpochMs = derivedEndMs,
                        restrictedPackages = ArrayList(packages)
                    )
                }
                result.success(null)
            }
            "cancelTaskStartTrigger" -> {
                val taskId = call.argument<String>("taskId") ?: ""
                if (taskId.isNotEmpty()) {
                    cancelTaskStartAlarm(applicationContext, taskId)
                }
                result.success(null)
            }
            "startForegroundService" -> {
                EnforcementForegroundService.start(applicationContext)
                result.success(true)
            }
            "stopForegroundService" -> {
                EnforcementForegroundService.stop(applicationContext)
                result.success(true)
            }
            "isForegroundServiceRunning" -> {
                result.success(EnforcementForegroundService.isRunning)
            }
            "getMovementState" -> {
                result.success(NativeMovementRuntime.currentSnapshot(applicationContext).toMap())
            }
            "syncScheduledTasksPolicy" -> {
                val tasksJson = call.argument<String>("tasksJson") ?: "[]"
                val overrideExpiresAt = call.argument<Number>("overrideExpiresAt")?.toLong() ?: 0L
                val activeTitle = call.argument<String>("activeTaskTitle")
                val activeWindowEndEpochMs = call.argument<Number>("activeWindowEndEpochMs")?.toLong() ?: 0L
                try {
                    val prefs = applicationContext.getSharedPreferences("okoa_enforcement_prefs", Context.MODE_PRIVATE)
                    prefs.edit()
                        .putString("scheduled_tasks_json", tasksJson)
                        .putLong("override_expires_at", overrideExpiresAt)
                        .putString("active_task_title", activeTitle)
                        .putLong("active_window_end_ms", activeWindowEndEpochMs)
                        .apply()
                    EnforcementForegroundService.notifyPolicyUpdated(applicationContext)
                } catch (e: Exception) {}
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CAPABILITY_CHANNEL).setMethodCallHandler { call, result ->
        when (call.method) {
            "checkCapabilityAvailability" -> {
                val capabilityName = call.argument<String>("capabilityName")
                when (capabilityName) {
                    "ACCESSIBILITY_SERVICE" -> result.success(
                        EnforcementAccessibilityService.getAccessibilityStatus(applicationContext).uppercase(),
                    )
                    "USAGE_STATS", "PACKAGE_USAGE_STATS" -> result.success(if (isUsageAccessGranted()) "SUPPORTED" else "PERMISSION_REQUIRED")
                    "SYSTEM_ALERT_WINDOW", "DRAW_OVERLAYS" -> result.success(if (canDrawOverlays()) "SUPPORTED" else "PERMISSION_REQUIRED")
                    "IGNORE_BATTERY_OPTIMIZATIONS", "BATTERY_OPTIMIZATIONS" -> result.success(if (isIgnoringBatteryOptimizations()) "SUPPORTED" else "PERMISSION_REQUIRED")
                    "STEP_COUNTER" -> {
                        val isAvailable = stepSensorAdapter?.isSensorAvailable() ?: false
                        val hasPermission = stepSensorAdapter?.hasActivityRecognitionPermission() ?: false
                        if (!isAvailable) result.success("UNSUPPORTED")
                        else if (!hasPermission) result.success("PERMISSION_REQUIRED")
                        else result.success("SUPPORTED")
                    }
                    else -> result.success("UNSUPPORTED")
                }
            }
            "requestCapabilityEnvironment" -> {
                val capabilityName = call.argument<String>("capabilityName")
                when (capabilityName) {
                    "ACCESSIBILITY_SERVICE" -> {
                        startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS).apply { flags = Intent.FLAG_ACTIVITY_NEW_TASK })
                        result.success(null)
                    }
                    "USAGE_STATS", "PACKAGE_USAGE_STATS" -> {
                        startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS).apply { flags = Intent.FLAG_ACTIVITY_NEW_TASK })
                        result.success(null)
                    }
                    "SYSTEM_ALERT_WINDOW", "DRAW_OVERLAYS" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            startActivity(Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:$packageName")).apply { flags = Intent.FLAG_ACTIVITY_NEW_TASK })
                        }
                        result.success(null)
                    }
                    "IGNORE_BATTERY_OPTIMIZATIONS", "BATTERY_OPTIMIZATIONS" -> {
                        openBackgroundRestrictionSettings()
                        result.success(null)
                    }
                    "BACKGROUND_RESTRICTIONS" -> {
                        openBackgroundRestrictionSettings()
                        result.success(null)
                    }
                    else -> result.error("INVALID_CAPABILITY", "Unknown capability: $capabilityName", null)
                }
            }
            "getInstalledApplications" -> {
                val intent = Intent(Intent.ACTION_MAIN, null).apply { addCategory(Intent.CATEGORY_LAUNCHER) }
                val pm = packageManager
                val resolveInfos = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    pm.queryIntentActivities(intent, PackageManager.ResolveInfoFlags.of(0L))
                } else {
                    @Suppress("DEPRECATION")
                    pm.queryIntentActivities(intent, 0)
                }
                val appsList = resolveInfos.mapNotNull {
                    val pkg = it.activityInfo?.packageName
                    if (pkg != null && pkg != packageName) mapOf("packageName" to pkg, "appName" to it.loadLabel(pm).toString()) else null
                }.distinctBy { it["packageName"] }.sortedBy { it["appName"]?.lowercase() ?: "" }
                result.success(appsList)
            }
            else -> result.notImplemented()
        }
    }
}

private fun computeEndEpochMs(startEpochMs: Long, startTime: String, endTime: String): Long {
    val startParts = startTime.trim().split(":")
    val endParts = endTime.trim().split(":")
    if (startParts.size != 2 || endParts.size != 2) return 0L
    val sH = startParts[0].toIntOrNull() ?: return 0L
    val sM = startParts[1].toIntOrNull() ?: return 0L
    val eH = endParts[0].toIntOrNull() ?: return 0L
    val eM = endParts[1].toIntOrNull() ?: return 0L
    var diffMin = (eH * 60 + eM) - (sH * 60 + sM)
    if (diffMin <= 0) diffMin += 24 * 60
    return startEpochMs + diffMin * 60_000L
}

private fun scheduleTaskStartAlarm(
    context: Context,
    taskId: String,
    taskTitle: String,
    startTime: String,
    endTime: String,
    startEpochMs: Long,
    endEpochMs: Long,
    restrictedPackages: ArrayList<String>
) {
    val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
    val intent = Intent(context, TaskStartReceiver::class.java).apply {
        action = TaskStartReceiver.ACTION_TASK_START
        putExtra(TaskStartReceiver.EXTRA_TASK_ID, taskId)
        putExtra(TaskStartReceiver.EXTRA_TASK_TITLE, taskTitle)
        putExtra(TaskStartReceiver.EXTRA_START_TIME, startTime)
        putExtra(TaskStartReceiver.EXTRA_END_TIME, endTime)
        putExtra(TaskStartReceiver.EXTRA_END_EPOCH_MS, endEpochMs)
        putStringArrayListExtra(TaskStartReceiver.EXTRA_RESTRICTED_PACKAGES, restrictedPackages)
    }
    val requestCode = (taskId.hashCode() and 0x7FFFFFFF)
    val pendingIntent = PendingIntent.getBroadcast(
        context,
        requestCode,
        intent,
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    )

    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            if (alarmManager.canScheduleExactAlarms()) {
                alarmManager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, startEpochMs, pendingIntent)
            } else {
                alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, startEpochMs, pendingIntent)
            }
        } else {
            alarmManager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, startEpochMs, pendingIntent)
        }
    } else {
        alarmManager.setExact(AlarmManager.RTC_WAKEUP, startEpochMs, pendingIntent)
    }
}

private fun cancelTaskStartAlarm(context: Context, taskId: String) {
    val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
    val intent = Intent(context, TaskStartReceiver::class.java).apply {
        action = TaskStartReceiver.ACTION_TASK_START
    }
    val requestCode = (taskId.hashCode() and 0x7FFFFFFF)
    val pendingIntent = PendingIntent.getBroadcast(
        context,
        requestCode,
        intent,
        PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
    )
    if (pendingIntent != null) {
        alarmManager.cancel(pendingIntent)
        pendingIntent.cancel()
    }
}

private fun isAccessibilityServiceEnabled(): Boolean {
    return EnforcementAccessibilityService.getAccessibilityStatus(applicationContext) != "disabled"
}

private fun openBackgroundRestrictionSettings() {
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
        try {
            startActivity(Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                data = Uri.parse("package:$packageName")
                flags = Intent.FLAG_ACTIVITY_NEW_TASK
            })
        } catch (requestError: Exception) {
            try {
                startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS).apply {
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK
                })
            } catch (batteryError: Exception) {
                android.util.Log.w("OkoaMainActivity", "Battery settings unavailable", batteryError)
            }
        }
    }

    try {
        val xosIntent = Intent().apply {
            component = android.content.ComponentName(
                "com.transsion.phonemaster",
                "com.transsion.phonemaster.autostart.AutoStartManagementActivity",
            )
            flags = Intent.FLAG_ACTIVITY_NEW_TASK
        }
        startActivity(xosIntent)
    } catch (oemError: Exception) {
        android.util.Log.i("OkoaMainActivity", "Transsion auto-start screen unavailable", oemError)
    }
}

private fun isUsageAccessGranted(): Boolean {
    val appOps = getSystemService(Context.APP_OPS_SERVICE) as? AppOpsManager ?: return false
    val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
        appOps.unsafeCheckOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), packageName)
    } else {
        @Suppress("DEPRECATION")
        appOps.checkOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), packageName)
    }
    return mode == AppOpsManager.MODE_ALLOWED
}

private fun canDrawOverlays(): Boolean {
    return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
        Settings.canDrawOverlays(this)
    } else {
        true
    }
}

private fun isIgnoringBatteryOptimizations(): Boolean {
    val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager ?: return true
    return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
        pm.isIgnoringBatteryOptimizations(packageName)
    } else {
        true
    }
}

override fun onUserLeaveHint() {
    super.onUserLeaveHint()
    if (EnforcementAccessibilityService.isTotalLockdownActive) {
        startActivity(Intent(this, MainActivity::class.java).apply { addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_REORDER_TO_FRONT) })
    }
}

override fun onWindowFocusChanged(hasFocus: Boolean) {
    super.onWindowFocusChanged(hasFocus)
    if (!hasFocus && EnforcementAccessibilityService.isTotalLockdownActive) {
        startActivity(Intent(this, MainActivity::class.java).apply { addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_REORDER_TO_FRONT) })
    }
}

override fun onDestroy() {
    stepSensorAdapter?.cleanup()
    stepSensorAdapter = null
    super.onDestroy()
}
}
