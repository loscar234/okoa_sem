package com.okoasem.mobile

import android.accessibilityservice.AccessibilityService
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.view.accessibility.AccessibilityEvent

class EnforcementAccessibilityService : AccessibilityService() {

    companion object {
        private const val TAG = "OkoaEnforcement"
        private const val PREFS_NAME = "okoa_enforcement_prefs"
        private const val KEY_RESTRICTED_PACKAGES = "restricted_packages"

        // ONLY OKOA SEM and Android Settings are safe. No Home Screen launchers allowed!
        val SYSTEM_WHITELIST = setOf(
            "com.okoasem.mobile",
            "com.android.settings" 
        )

        @Volatile
        var isServiceRunning: Boolean = false

        @Volatile
        var isEnforcementActive: Boolean = false

        @Volatile
        var isTotalLockdownActive: Boolean = false

        @Volatile
        var restrictedPackages: Set<String> = emptySet()

        var blockedAppCallback: ((String) -> Unit)? = null

        fun updateRestrictedPackages(packages: Collection<String>, context: Context? = null) {
            val newSnapshot = packages.toSet()
            restrictedPackages = newSnapshot
            Log.d(TAG, "Restricted packages snapshot updated: count=${newSnapshot.size}")

            context?.let { ctx ->
                try {
                    val prefs = ctx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                    prefs.edit().putStringSet(KEY_RESTRICTED_PACKAGES, newSnapshot).apply()
                } catch (e: Exception) {
                    Log.e(TAG, "Failed to persist restricted packages cache: ${e.message}")
                }
            }
        }

        fun loadRestrictedPackages(context: Context): Set<String> {
            return try {
                val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                val cached = prefs.getStringSet(KEY_RESTRICTED_PACKAGES, emptySet()) ?: emptySet()
                restrictedPackages = cached
                Log.d(TAG, "Restricted packages loaded from cache: count=${cached.size}")
                cached
            } catch (e: Exception) {
                Log.e(TAG, "Failed to load cached restricted packages: ${e.message}")
                emptySet()
            }
        }

        fun resetEnforcement(context: Context) {
            isEnforcementActive = false
            isTotalLockdownActive = false
            restrictedPackages = emptySet()
            try {
                val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                prefs.edit().clear().apply()
                Log.d(TAG, "Enforcement preferences and cache reset successfully.")
            } catch (e: Exception) {
                Log.e(TAG, "Failed to clear enforcement preferences: ${e.message}")
            }
        }
    }

    override fun onServiceConnected() {
        super.onServiceConnected()
        isServiceRunning = true
        if (restrictedPackages.isEmpty()) {
            loadRestrictedPackages(applicationContext)
        }
        Log.d(TAG, "EnforcementAccessibilityService connected")
    }

    override fun onUnbind(intent: Intent?): Boolean {
        isServiceRunning = false
        Log.d(TAG, "EnforcementAccessibilityService unbound")
        return super.onUnbind(intent)
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null) return

        if (event.eventType == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED ||
            event.eventType == AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED) {
            
            val packageName = event.packageName?.toString() ?: return

            // Never block OKOA SEM itself or System Settings
            if (SYSTEM_WHITELIST.contains(packageName)) return

            var shouldBlock = false

            // Scenario 1: Total 7:00 AM Lockdown is active. Block EVERYTHING (including Home Screen).
            if (isTotalLockdownActive) {
                shouldBlock = true
                Log.d(TAG, "Total Lockdown triggered for package: $packageName")
            } 
            // Scenario 2: Normal task-based enforcement is active
            else if (isEnforcementActive) {
                if (restrictedPackages.contains(packageName)) {
                    shouldBlock = true
                    Log.d(TAG, "Active restriction triggered for package: $packageName")
                }
            }

            if (shouldBlock) {
                // Step 1: Destroy the escape attempt
                if (!isTotalLockdownActive) {
                    performGlobalAction(GLOBAL_ACTION_HOME) // Normal enforcement
                } else {
                    // Total Lockdown: Smash the back button twice to close the app drawer and recent apps!
                    performGlobalAction(GLOBAL_ACTION_BACK)
                    performGlobalAction(GLOBAL_ACTION_BACK) 
                }

                // Step 2: Post notification
                Handler(Looper.getMainLooper()).post {
                    blockedAppCallback?.invoke(packageName)
                }

                // Step 3: Bring OKOA SEM forcefully to the foreground
                val lockIntent = Intent(applicationContext, MainActivity::class.java).apply {
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
                    putExtra("blocked_package", packageName)
                }
                startActivity(lockIntent)
            }
        }
    }

    override fun onInterrupt() {
        Log.d(TAG, "EnforcementAccessibilityService interrupted")
    }

    override fun onDestroy() {
        super.onDestroy()
        isServiceRunning = false
        Log.d(TAG, "EnforcementAccessibilityService destroyed")
    }
}