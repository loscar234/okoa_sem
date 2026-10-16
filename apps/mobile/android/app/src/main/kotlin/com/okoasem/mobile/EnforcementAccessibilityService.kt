package com.okoasem.mobile

import android.accessibilityservice.AccessibilityService
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.view.accessibility.AccessibilityEvent

class EnforcementAccessibilityService : AccessibilityService() {

    companion object {
        var isServiceRunning: Boolean = false
        var isEnforcementActive: Boolean = false
        var restrictedPackages: MutableSet<String> = mutableSetOf("com.android.chrome")
        var blockedAppCallback: ((String) -> Unit)? = null
    }

    override fun onServiceConnected() {
        super.onServiceConnected()
        isServiceRunning = true
        Log.d("OkoaEnforcement", "EnforcementAccessibilityService connected")
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null || !isEnforcementActive) return

        if (event.eventType == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) {
            val packageName = event.packageName?.toString() ?: return

            // Never block our own app or system launcher during recovery
            if (packageName == applicationContext.packageName) return

            if (restrictedPackages.contains(packageName)) {
                Log.d("OkoaEnforcement", "Active lock triggered for package: $packageName")

                // Step 1: Eject from target app immediately to Home screen
                performGlobalAction(GLOBAL_ACTION_HOME)

                // Step 2: Post notification to Flutter UI
                Handler(Looper.getMainLooper()).post {
                    blockedAppCallback?.invoke(packageName)
                }

                // Step 3: Bring OKOA SEM to foreground with block payload
                val lockIntent = Intent(applicationContext, MainActivity::class.java).apply {
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
                    putExtra("blocked_package", packageName)
                }
                startActivity(lockIntent)
            }
        }
    }

    override fun onInterrupt() {
        Log.d("OkoaEnforcement", "EnforcementAccessibilityService interrupted")
    }

    override fun onDestroy() {
        super.onDestroy()
        isServiceRunning = false
    }
}
