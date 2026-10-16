package com.okoasem.mobile

import android.app.AppOpsManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Process
import android.provider.Settings
import androidx.annotation.NonNull
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val USAGE_CHANNEL = "com.okoasem/usage_monitor"
    private val ENFORCEMENT_CHANNEL = "com.okoasem/enforcement_channel"
    private var enforcementMethodChannel: MethodChannel? = null

    override fun configureFlutterEngine(@NonNull flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // Existing Usage Monitor Channel from Task 2
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, USAGE_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "checkUsagePermission" -> result.success(hasUsageStatsPermission())
                "openUsageSettings" -> {
                    startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS).apply {
                        flags = Intent.FLAG_ACTIVITY_NEW_TASK
                    })
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        // Active Enforcement Channel for Task 3
        enforcementMethodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, ENFORCEMENT_CHANNEL).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "isAccessibilityServiceEnabled" -> {
                        result.success(EnforcementAccessibilityService.isServiceRunning)
                    }
                    "openAccessibilitySettings" -> {
                        startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS).apply {
                            flags = Intent.FLAG_ACTIVITY_NEW_TASK
                        })
                        result.success(true)
                    }
                    "setEnforcementActive" -> {
                        val active = call.argument<Boolean>("active") ?: false
                        EnforcementAccessibilityService.isEnforcementActive = active
                        result.success(active)
                    }
                    "getEnforcementStatus" -> {
                        result.success(
                            mapOf(
                                "serviceRunning" to EnforcementAccessibilityService.isServiceRunning,
                                "enforcementActive" to EnforcementAccessibilityService.isEnforcementActive,
                                "restrictedPackages" to EnforcementAccessibilityService.restrictedPackages.toList()
                            )
                        )
                    }
                    "setRestrictedPackage" -> {
                        val pkg = call.argument<String>("package") ?: "com.android.chrome"
                        EnforcementAccessibilityService.restrictedPackages.clear()
                        EnforcementAccessibilityService.restrictedPackages.add(pkg)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
        }

        EnforcementAccessibilityService.blockedAppCallback = { blockedPkg ->
            runOnUiThread {
                enforcementMethodChannel?.invokeMethod("onAppBlocked", mapOf("package" to blockedPkg, "timestamp" to System.currentTimeMillis()))
            }
        }
    }

    private fun hasUsageStatsPermission(): Boolean {
        val appOps = getSystemService(Context.APP_OPS_SERVICE) as? AppOpsManager ?: return false
        val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            appOps.unsafeCheckOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), packageName)
        } else {
            appOps.checkOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), packageName)
        }
        return mode == AppOpsManager.MODE_ALLOWED
    }
}
