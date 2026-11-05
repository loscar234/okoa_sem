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
        private const val KEY_ENFORCEMENT_ACTIVE = "is_enforcement_active"

        val SYSTEM_WHITELIST = setOf("com.okoasem.mobile", "com.android.settings")

        @Volatile var isServiceRunning: Boolean = false
        @Volatile var isEnforcementActive: Boolean = false
        @Volatile var isTotalLockdownActive: Boolean = false
        @Volatile var restrictedPackages: Set<String> = emptySet()
        @Volatile var instance: EnforcementAccessibilityService? = null

        var blockedAppCallback: ((String) -> Unit)? = null
        private var lastBlockTime: Long = 0L
        private var lastBlockedPackage: String? = null

        fun updateRestrictedPackages(packages: Collection<String>, context: Context? = null) {
            val newSnapshot = packages.toSet()
            restrictedPackages = newSnapshot
            if (newSnapshot.isNotEmpty()) {
                isEnforcementActive = true
            }
            Log.d(TAG, "Restricted packages snapshot updated: count=${newSnapshot.size}")
            context?.let { ctx ->
                try {
                    val prefs = ctx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                    prefs.edit()
                        .putStringSet(KEY_RESTRICTED_PACKAGES, newSnapshot)
                        .putBoolean(KEY_ENFORCEMENT_ACTIVE, isEnforcementActive)
                        .apply()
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
                isEnforcementActive = prefs.getBoolean(KEY_ENFORCEMENT_ACTIVE, cached.isNotEmpty())
                Log.d(TAG, "Restricted packages loaded from cache: count=${cached.size}, active=$isEnforcementActive")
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
            } catch (e: Exception) {}
        }
    }

override fun onServiceConnected() {
    super.onServiceConnected()
    isServiceRunning = true
    instance = this
    if (restrictedPackages.isEmpty()) {
        loadRestrictedPackages(applicationContext)
    }
}

override fun onUnbind(intent: Intent?): Boolean {
    isServiceRunning = false
    instance = null
    return super.onUnbind(intent)
}

override fun onAccessibilityEvent(event: AccessibilityEvent?) {
    if (event == null) return
    if (event.eventType == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED ||
        event.eventType == AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED) {

        val packageName = event.packageName?.toString() ?: return
        if (SYSTEM_WHITELIST.contains(packageName)) return

        var shouldBlock = false
        if (isTotalLockdownActive) {
            shouldBlock = true
        } else if (isEnforcementActive) {
            if (restrictedPackages.contains(packageName)) {
                shouldBlock = true
            }
        }

        if (shouldBlock) {
            val now = System.currentTimeMillis()
            if (now - lastBlockTime < 1000L && lastBlockedPackage == packageName) {
                return
            }
            lastBlockTime = now
            lastBlockedPackage = packageName

            val lockIntent = Intent(applicationContext, MainActivity::class.java).apply {
                action = "com.okoasem.mobile.RESTRICTION_LOCK"
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra("blocked_package", packageName)
            }
            if (isTotalLockdownActive) {
                performGlobalAction(GLOBAL_ACTION_BACK)
                performGlobalAction(GLOBAL_ACTION_BACK)
            }
            try {
                startActivity(lockIntent)
            } catch (e: Exception) {
                Log.e(TAG, "Failed to start restriction activity directly: ${e.message}")
                performGlobalAction(GLOBAL_ACTION_HOME)
            }
            Handler(Looper.getMainLooper()).post {
                blockedAppCallback?.invoke(packageName)
            }
        }
    }
}

override fun onInterrupt() {}
override fun onDestroy() {
    super.onDestroy()
    isServiceRunning = false
    instance = null
}
}
