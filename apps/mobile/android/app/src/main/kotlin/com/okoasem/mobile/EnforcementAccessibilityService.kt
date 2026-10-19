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

        val SYSTEM_WHITELIST = setOf(
            "com.okoasem.mobile",
            "com.android.settings",
            "com.google.android.apps.nexuslauncher",
            "com.android.launcher",
            "com.android.launcher3",
            "com.google.android.googlequicksearchbox",
            "com.sec.android.app.launcher",
            "com.miui.home",
            "com.huawei.android.launcher",
            "com.oppo.launcher",
            "com.oneplus.launcher"
        )

        @Volatile
        var isServiceRunning: Boolean = false

        @Volatile
        var isEnforcementActive: Boolean = false

        @Volatile
        var restrictedPackages: Set<String> = emptySet()

        var blockedAppCallback: ((String) -> Unit)? = null

        /**
         * Thread-safe snapshot update of active restricted package identifiers.
         * Atomically swaps the in-memory Set reference for O(1) lock-free reads
         * in accessibility event callbacks, and asynchronously writes to SharedPreferences.
         */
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

        /**
         * Loads previously cached restricted package identifiers from SharedPreferences.
         */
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

        /**
         * Clears in-memory restricted packages and persistent SharedPreferences on device boot or update.
         */
        fun resetEnforcement(context: Context) {
            isEnforcementActive = false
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
        if (event == null || !isEnforcementActive) return

        if (event.eventType == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED ||
            event.eventType == AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED) {
            val packageName = event.packageName?.toString() ?: return

            // Never block OKOA SEM itself, system settings, or launchers (loop prevention)
            if (packageName == applicationContext.packageName || SYSTEM_WHITELIST.contains(packageName)) return

            // Fast lock-free check against active snapshot
            if (restrictedPackages.contains(packageName)) {
                Log.d(TAG, "Active restriction triggered for package: $packageName")

                // Step 1: Eject from target app immediately to Home screen
                performGlobalAction(GLOBAL_ACTION_HOME)

                // Step 2: Post notification to Flutter UI on main thread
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
        Log.d(TAG, "EnforcementAccessibilityService interrupted")
    }

    override fun onDestroy() {
        super.onDestroy()
        isServiceRunning = false
        Log.d(TAG, "EnforcementAccessibilityService destroyed")
    }
}
