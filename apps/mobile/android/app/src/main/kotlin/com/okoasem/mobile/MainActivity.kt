package com.okoasem.mobile

import android.accessibilityservice.AccessibilityServiceInfo
import android.app.AlarmManager
import android.app.AppOpsManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.os.Process
import android.provider.Settings
import android.view.accessibility.AccessibilityManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
private val ENFORCEMENT_CHANNEL = "com.okoasem/enforcement_channel"
private val CAPABILITY_CHANNEL = "com.okoasem/platform_capabilities"
private val LOCKDOWN_CHANNEL = "com.okoasem.mobile/lockdown"
private var stepSensorAdapter: StepSensorAdapter? = null
private var pendingBlockedPackage: String? = null

override fun onNewIntent(intent: Intent) {
    super.onNewIntent(intent)
    setIntent(intent)
    handleBlockedPackageIntent(intent)
}

override fun onResume() {
    super.onResume()
    handleBlockedPackageIntent(intent)
}

private fun handleBlockedPackageIntent(intent: Intent?) {
    val blockedPackage = intent?.getStringExtra("blocked_package")
    val taskTitle = intent?.getStringExtra("active_task_title")
    val isTaskStarted = intent?.getBooleanExtra("task_started_trigger", false) ?: false
    if (!blockedPackage.isNullOrEmpty() || isTaskStarted) {
        intent.removeExtra("blocked_package")
        intent.removeExtra("task_started_trigger")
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

    MethodChannel(flutterEngine.dartExecutor.binaryMessenger, LOCKDOWN_CHANNEL).setMethodCallHandler { call, result ->
        when (call.method) {
            "enableLockdown" -> { EnforcementAccessibilityService.isTotalLockdownActive = true; result.success(null) }
            "disableLockdown" -> { EnforcementAccessibilityService.isTotalLockdownActive = false; result.success(null) }
            else -> result.notImplemented()
        }
    }

    val enforcementChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, ENFORCEMENT_CHANNEL)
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
            "isEnforcementActive" -> result.success(EnforcementAccessibilityService.isEnforcementActive)
            "setEnforcementActive" -> {
                val active = call.argument<Boolean>("active") ?: false
                EnforcementAccessibilityService.isEnforcementActive = active
                try {
                    val prefs = applicationContext.getSharedPreferences("okoa_enforcement_prefs", Context.MODE_PRIVATE)
                    prefs.edit().putBoolean("is_enforcement_active", active).apply()
                } catch (e: Exception) {}
                result.success(active)
            }
            "updateRestrictedPackages" -> {
                val packages = call.argument<List<String>>("packages") ?: emptyList()
                EnforcementAccessibilityService.updateRestrictedPackages(packages, applicationContext)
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
                val packages = call.argument<List<String>>("restrictedPackages") ?: emptyList()

                if (taskId.isNotEmpty() && startEpochMs > System.currentTimeMillis()) {
                    scheduleTaskStartAlarm(
                        context = applicationContext,
                        taskId = taskId,
                        taskTitle = taskTitle,
                        startTime = startTime,
                        endTime = endTime,
                        startEpochMs = startEpochMs,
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
            else -> result.notImplemented()
        }
    }

    MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CAPABILITY_CHANNEL).setMethodCallHandler { call, result ->
        when (call.method) {
            "checkCapabilityAvailability" -> {
                val capabilityName = call.argument<String>("capabilityName")
                when (capabilityName) {
                    "ACCESSIBILITY_SERVICE" -> result.success(if (isAccessibilityServiceEnabled()) "SUPPORTED" else "PERMISSION_REQUIRED")
                    "USAGE_STATS" -> result.success(if (isUsageAccessGranted()) "SUPPORTED" else "PERMISSION_REQUIRED")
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
                    "USAGE_STATS" -> {
                        startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS).apply { flags = Intent.FLAG_ACTIVITY_NEW_TASK })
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

private fun scheduleTaskStartAlarm(
    context: Context,
    taskId: String,
    taskTitle: String,
    startTime: String,
    endTime: String,
    startEpochMs: Long,
    restrictedPackages: ArrayList<String>
) {
    val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
    val intent = Intent(context, TaskStartReceiver::class.java).apply {
        action = TaskStartReceiver.ACTION_TASK_START
        putExtra(TaskStartReceiver.EXTRA_TASK_ID, taskId)
        putExtra(TaskStartReceiver.EXTRA_TASK_TITLE, taskTitle)
        putExtra(TaskStartReceiver.EXTRA_START_TIME, startTime)
        putExtra(TaskStartReceiver.EXTRA_END_TIME, endTime)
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
    if (EnforcementAccessibilityService.isServiceRunning) return true
    val am = getSystemService(Context.ACCESSIBILITY_SERVICE) as? AccessibilityManager ?: return false
    val enabledServices = am.getEnabledAccessibilityServiceList(AccessibilityServiceInfo.FEEDBACK_ALL_MASK)
    return enabledServices.any { it.resolveInfo?.serviceInfo?.packageName == packageName }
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
