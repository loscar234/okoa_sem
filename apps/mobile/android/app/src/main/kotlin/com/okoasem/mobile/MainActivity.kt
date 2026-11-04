package com.okoasem.mobile

import android.accessibilityservice.AccessibilityServiceInfo
import android.app.AppOpsManager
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
    private val LOCKDOWN_CHANNEL = "com.okoasem.mobile/lockdown" // NEW: The 7:00 AM Lockdown Channel
    
    private var stepSensorAdapter: StepSensorAdapter? = null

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
        if (!blockedPackage.isNullOrEmpty()) {
            intent.removeExtra("blocked_package")
            flutterEngine?.dartExecutor?.binaryMessenger?.let { messenger ->
                MethodChannel(messenger, ENFORCEMENT_CHANNEL).invokeMethod(
                    "onAppBlocked",
                    mapOf("packageName" to blockedPackage)
                )
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        stepSensorAdapter = StepSensorAdapter(applicationContext, flutterEngine.dartExecutor.binaryMessenger).apply {
            setup()
        }

        // =========================================================================
        // NEW: Accessibility-based Lockdown Handler (No Pop-ups!)
        // =========================================================================
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, LOCKDOWN_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "enableLockdown" -> {
                    EnforcementAccessibilityService.isTotalLockdownActive = true
                    result.success(null)
                }
                "disableLockdown" -> {
                    EnforcementAccessibilityService.isTotalLockdownActive = false
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        // =========================================================================

        val enforcementChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, ENFORCEMENT_CHANNEL)
        EnforcementAccessibilityService.blockedAppCallback = { blockedPackage ->
            enforcementChannel.invokeMethod("onAppBlocked", mapOf("packageName" to blockedPackage))
        }

        enforcementChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "isAccessibilityServiceActive" -> {
                    result.success(EnforcementAccessibilityService.isServiceRunning)
                }
                "isAccessibilityServiceEnabled" -> {
                    result.success(isAccessibilityServiceEnabled())
                }
                "isEnforcementActive" -> {
                    result.success(EnforcementAccessibilityService.isEnforcementActive)
                }
                "setEnforcementActive" -> {
                    val active = call.argument<Boolean>("active") ?: false
                    EnforcementAccessibilityService.isEnforcementActive = active
                    result.success(active)
                }
                "updateRestrictedPackages" -> {
                    val packages = call.argument<List<String>>("packages") ?: emptyList()
                    EnforcementAccessibilityService.updateRestrictedPackages(packages, applicationContext)
                    result.success(null)
                }
                "getRestrictedPackages" -> {
                    result.success(EnforcementAccessibilityService.restrictedPackages.toList())
                }
                "requestAccessibilitySettings" -> {
                    val intent = Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS).apply {
                        flags = Intent.FLAG_ACTIVITY_NEW_TASK
                    }
                    startActivity(intent)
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
                        "ACCESSIBILITY_SERVICE" -> {
                            val isEnabled = isAccessibilityServiceEnabled()
                            result.success(if (isEnabled) "SUPPORTED" else "PERMISSION_REQUIRED")
                        }
                        "USAGE_STATS" -> {
                            val isGranted = isUsageAccessGranted()
                            result.success(if (isGranted) "SUPPORTED" else "PERMISSION_REQUIRED")
                        }
                        "STEP_COUNTER" -> {
                            val isAvailable = stepSensorAdapter?.isSensorAvailable() ?: false
                            val hasPermission = stepSensorAdapter?.hasActivityRecognitionPermission() ?: false
                            if (!isAvailable) {
                                result.success("UNSUPPORTED")
                            } else if (!hasPermission) {
                                result.success("PERMISSION_REQUIRED")
                            } else {
                                result.success("SUPPORTED")
                            }
                        }
                        else -> {
                            result.success("UNSUPPORTED")
                        }
                    }
                }
                "requestCapabilityEnvironment" -> {
                    val capabilityName = call.argument<String>("capabilityName")
                    when (capabilityName) {
                        "ACCESSIBILITY_SERVICE" -> {
                            val intent = Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS).apply {
                                flags = Intent.FLAG_ACTIVITY_NEW_TASK
                            }
                            startActivity(intent)
                            result.success(null)
                        }
                        "USAGE_STATS" -> {
                            val intent = Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS).apply {
                                flags = Intent.FLAG_ACTIVITY_NEW_TASK
                            }
                            startActivity(intent)
                            result.success(null)
                        }
                        else -> {
                            result.error("INVALID_CAPABILITY", "Unknown capability: $capabilityName", null)
                        }
                    }
                }
                "getInstalledApplications" -> {
                    val intent = Intent(Intent.ACTION_MAIN, null).apply {
                        addCategory(Intent.CATEGORY_LAUNCHER)
                    }
                    val pm = packageManager
                    val resolveInfos = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        pm.queryIntentActivities(
                            intent,
                            PackageManager.ResolveInfoFlags.of(0L)
                        )
                    } else {
                        @Suppress("DEPRECATION")
                        pm.queryIntentActivities(intent, 0)
                    }

                    val appsList = resolveInfos
                        .mapNotNull { resolveInfo ->
                            val pkg = resolveInfo.activityInfo?.packageName
                            if (pkg != null && pkg != packageName) {
                                val label = resolveInfo.loadLabel(pm).toString()
                                mapOf("packageName" to pkg, "appName" to label)
                            } else null
                        }
                        .distinctBy { it["packageName"] }
                        .sortedBy { it["appName"]?.lowercase() ?: "" }

                    result.success(appsList)
                }
                else -> result.notImplemented()
            }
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
            appOps.unsafeCheckOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                Process.myUid(),
                packageName
            )
        } else {
            @Suppress("DEPRECATION")
            appOps.checkOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                Process.myUid(),
                packageName
            )
        }
        return mode == AppOpsManager.MODE_ALLOWED
    }

   // =====================================================================
    // THE BOUNCE-BACK ATTACK: Intercept Home & Recent Apps Button
    // =====================================================================
    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        if (EnforcementAccessibilityService.isTotalLockdownActive) {
            // The exact millisecond the user presses Home, bounce them back!
            val lockIntent = Intent(this, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_REORDER_TO_FRONT)
            }
            startActivity(lockIntent)
        }
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (!hasFocus && EnforcementAccessibilityService.isTotalLockdownActive) {
            // If they try to pull down the notification shade or open Recent Apps, pull focus back!
            val lockIntent = Intent(this, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_REORDER_TO_FRONT)
            }
            startActivity(lockIntent)
        }
    }
    // =====================================================================

    override fun onDestroy() {
        stepSensorAdapter?.cleanup()
        stepSensorAdapter = null
        super.onDestroy()
    }
}

