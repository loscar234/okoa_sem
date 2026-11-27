package com.okoasem.mobile

import android.accessibilityservice.AccessibilityService
import android.app.KeyguardManager
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import android.util.Log
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityWindowInfo

class EnforcementAccessibilityService : AccessibilityService() {

    companion object {
        private const val TAG = "OkoaEnforcement"
        private const val PREFS_NAME = "okoa_enforcement_prefs"
        private const val KEY_RESTRICTED_PACKAGES = "restricted_packages"
        private const val KEY_ENFORCEMENT_ACTIVE = "is_enforcement_active"
        private const val KEY_SERVICE_BOUND = "service_bound"

        val SYSTEM_WHITELIST = setOf("com.okoasem.mobile", "com.android.settings")

        @Volatile var isServiceRunning: Boolean = false
        @Volatile var isEnforcementActive: Boolean = false
        @Volatile var isTotalLockdownActive: Boolean = false
        @Volatile var restrictedPackages: Set<String> = emptySet()
        @Volatile var instance: EnforcementAccessibilityService? = null
        @Volatile var isBinderConnected: Boolean = false

        var blockedAppCallback: ((String) -> Unit)? = null
        private var lastBlockTime: Long = 0L
        private var lastBlockedPackage: String? = null

        private fun persistBinderState(context: Context, bound: Boolean) {
            try {
                context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                    .edit().putBoolean(KEY_SERVICE_BOUND, bound).apply()
            } catch (t: Throwable) {
                Log.wtf(TAG, "Failed to persist binder state", t)
            }
        }

        fun isBinderPersistedAsBound(context: Context): Boolean {
            return try {
                context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                    .getBoolean(KEY_SERVICE_BOUND, false)
            } catch (t: Throwable) {
                false
            }
        }

        fun updateRestrictedPackages(packages: Collection<String>, context: Context? = null) {
            val newSnapshot = packages.toSet()
            restrictedPackages = newSnapshot
            isEnforcementActive = newSnapshot.isNotEmpty()
            Log.d(TAG, "Restricted packages snapshot updated: count=${newSnapshot.size}, active=$isEnforcementActive")
            context?.let { ctx ->
                try {
                    val prefs = ctx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                    val editor = prefs.edit()
                        .putStringSet(KEY_RESTRICTED_PACKAGES, newSnapshot)
                        .putBoolean(KEY_ENFORCEMENT_ACTIVE, isEnforcementActive)
                    if (!isEnforcementActive) {
                        editor.remove(EnforcementPolicyValidator.KEY_ACTIVE_WINDOW_END_MS)
                    }
                    editor.apply()
                } catch (t: Throwable) {
                    Log.wtf(TAG, "CRITICAL: updateRestrictedPackages failed to persist", t)
                }
            }
        }

        fun loadRestrictedPackages(context: Context): Set<String> {
            return try {
                val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                val now = System.currentTimeMillis()
                if (EnforcementPolicyValidator.isOverrideActive(prefs, now)) {
                    restrictedPackages = emptySet()
                    isEnforcementActive = false
                    return emptySet()
                }
                val activeTask = EnforcementPolicyValidator.resolveActiveScheduledTask(context, prefs, now)
                if (activeTask != null) {
                    restrictedPackages = activeTask.restrictedApps
                    isEnforcementActive = activeTask.restrictedApps.isNotEmpty()
                    Log.d(TAG, "Loaded active scheduled packages: count=${restrictedPackages.size}, active=$isEnforcementActive")
                    return restrictedPackages
                }
                val windowEndMs = prefs.getLong(EnforcementPolicyValidator.KEY_ACTIVE_WINDOW_END_MS, 0L)
                val hasAuthoritativeStore =
                    prefs.contains(EnforcementPolicyValidator.KEY_SCHEDULED_TASKS) ||
                    EnforcementPolicyValidator.getDatabaseFile(context).exists() ||
                    (windowEndMs > 0L && now >= windowEndMs)
                if (hasAuthoritativeStore) {
                    EnforcementPolicyValidator.clearStaleEnforcement(context, prefs)
                    Log.d(TAG, "Cleared stale cached restrictions on load (no active task at $now)")
                    return emptySet()
                }
                val cached = prefs.getStringSet(KEY_RESTRICTED_PACKAGES, emptySet()) ?: emptySet()
                restrictedPackages = cached
                isEnforcementActive = prefs.getBoolean(KEY_ENFORCEMENT_ACTIVE, cached.isNotEmpty())
                Log.d(TAG, "Restricted packages loaded from cache: count=${cached.size}, active=$isEnforcementActive")
                cached
            } catch (t: Throwable) {
                Log.wtf(TAG, "CRITICAL: loadRestrictedPackages crashed", t)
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
    try {
        super.onServiceConnected()
        isServiceRunning = true
        isBinderConnected = true
        instance = this
        persistBinderState(applicationContext, true)
        val prefs = applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        EnforcementPolicyValidator.evaluateAndSyncUnplannedLockdown(
            context = applicationContext,
            prefs = prefs,
            nowWallMs = System.currentTimeMillis(),
            forceRefresh = true,
        )
        if (restrictedPackages.isEmpty()) {
            loadRestrictedPackages(applicationContext)
        }
        Log.i(TAG, "Accessibility service connected successfully")
    } catch (t: Throwable) {
        Log.wtf(TAG, "CRITICAL: onServiceConnected crashed", t)
        isServiceRunning = false
        isBinderConnected = false
        instance = null
        persistBinderState(applicationContext, false)
    }
}

override fun onUnbind(intent: Intent?): Boolean {
    try {
        isServiceRunning = false
        isBinderConnected = false
        instance = null
        persistBinderState(applicationContext, false)
        Log.i(TAG, "Accessibility service unbound")
    } catch (t: Throwable) {
        Log.wtf(TAG, "CRITICAL: onUnbind crashed", t)
    }
    return super.onUnbind(intent)
}

private fun isScreenLockedOrOff(): Boolean {
    val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager
    if (pm != null && !pm.isInteractive) return true
    val km = getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
    return km?.isKeyguardLocked == true
}

private fun isInputMethodOrPassiveSystemEvent(
    event: AccessibilityEvent,
    packageName: String,
): Boolean {
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
        try {
            val matchingWindow = windows?.firstOrNull { it.id == event.windowId }
            if (matchingWindow?.type == AccessibilityWindowInfo.TYPE_INPUT_METHOD) {
                return true
            }
        } catch (_: Exception) {}
    }

    try {
        val defaultImePkg = Settings.Secure.getString(
            contentResolver,
            Settings.Secure.DEFAULT_INPUT_METHOD,
        )?.substringBefore('/')?.trim()
        if (!defaultImePkg.isNullOrEmpty() && packageName == defaultImePkg) {
            return true
        }
    } catch (_: Exception) {}

    if (packageName == "com.android.systemui" &&
        event.eventType == AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED
    ) {
        return true
    }
    return false
}

override fun onAccessibilityEvent(event: AccessibilityEvent?) {
    try {
        if (event == null) return
        if (event.eventType == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED ||
            event.eventType == AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED) {

            val now = System.currentTimeMillis()
            val prefs = applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val lockdownDecision = EnforcementPolicyValidator.evaluateAndSyncUnplannedLockdown(
                context = applicationContext,
                prefs = prefs,
                nowWallMs = now,
            )
            val totalLockdown = lockdownDecision.isTotalLockdownActive

            if (!totalLockdown &&
                !isEnforcementActive &&
                event.eventType == AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED
            ) {
                return
            }

            val packageName = event.packageName?.toString() ?: return
            if (SYSTEM_WHITELIST.contains(packageName)) return

            var shouldBlock = false
            if (totalLockdown) {
                if (isScreenLockedOrOff() || isInputMethodOrPassiveSystemEvent(event, packageName)) {
                    return
                }
                shouldBlock = true
            } else {
                if (!EnforcementPolicyValidator.isOverrideActive(prefs, now)) {
                    val policy = EnforcementPolicyValidator.resolveActivePolicy(
                        context = applicationContext,
                        prefs = prefs,
                        nowWallMs = now,
                    )
                    if (policy.hasAnyRestrictions) {
                        isEnforcementActive = true
                        restrictedPackages = policy.effectiveRestrictedApps
                        shouldBlock = policy.effectiveRestrictedApps.contains(packageName)
                    } else if (policy.activeMovementOccurrences.isNotEmpty()) {
                        // Movement task active and unlocked (and no strict restrictions active)
                        isEnforcementActive = false
                        restrictedPackages = emptySet()
                        shouldBlock = false
                    } else {
                        val windowEndMs = prefs.getLong(EnforcementPolicyValidator.KEY_ACTIVE_WINDOW_END_MS, 0L)
                        val hasAuthoritativeStore =
                            prefs.contains(EnforcementPolicyValidator.KEY_SCHEDULED_TASKS) ||
                            EnforcementPolicyValidator.getDatabaseFile(applicationContext).exists() ||
                            (windowEndMs > 0L && now >= windowEndMs)
                        if (hasAuthoritativeStore) {
                            if (isEnforcementActive || restrictedPackages.isNotEmpty()) {
                                EnforcementPolicyValidator.clearStaleEnforcement(applicationContext, prefs)
                            }
                            shouldBlock = false
                        } else if (isEnforcementActive && restrictedPackages.contains(packageName)) {
                            shouldBlock = true
                        }
                    }
                }
            }

            if (shouldBlock) {
                if (now - lastBlockTime < 1000L && lastBlockedPackage == packageName) {
                    return
                }
                lastBlockTime = now
                lastBlockedPackage = packageName

                val lockIntent = Intent(applicationContext, MainActivity::class.java).apply {
                    action = "com.okoasem.mobile.RESTRICTION_LOCK"
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
                    if (totalLockdown) {
                        putExtra("is_total_lockdown", true)
                    } else {
                        putExtra("blocked_package", packageName)
                    }
                }
                if (totalLockdown) {
                    performGlobalAction(GLOBAL_ACTION_BACK)
                    performGlobalAction(GLOBAL_ACTION_BACK)
                }
                try {
                    startActivity(lockIntent)
                } catch (e: Exception) {
                    Log.e(TAG, "Failed to start restriction activity directly: ${e.message}")
                    performGlobalAction(GLOBAL_ACTION_HOME)
                }
                if (!totalLockdown) {
                    Handler(Looper.getMainLooper()).post {
                        blockedAppCallback?.invoke(packageName)
                    }
                }
            }
        }
    } catch (t: Throwable) {
        Log.wtf(TAG, "CRITICAL: onAccessibilityEvent crashed - binder may die", t)
        // Attempt to preserve state but don't rethrow - let Android handle binder death
    }
}

override fun onInterrupt() {
    try {
        Log.w(TAG, "Accessibility service interrupted by system")
    } catch (t: Throwable) {
        Log.wtf(TAG, "CRITICAL: onInterrupt crashed", t)
    }
}

override fun onDestroy() {
    try {
        super.onDestroy()
        isServiceRunning = false
        isBinderConnected = false
        instance = null
        persistBinderState(applicationContext, false)
        Log.i(TAG, "Accessibility service destroyed")
    } catch (t: Throwable) {
        Log.wtf(TAG, "CRITICAL: onDestroy crashed", t)
    }
}
}
