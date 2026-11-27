package com.okoasem.mobile

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.AccessibilityServiceInfo
import android.app.KeyguardManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import android.util.Log
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityManager
import android.view.accessibility.AccessibilityWindowInfo
import java.util.concurrent.atomic.AtomicBoolean

class EnforcementAccessibilityService : AccessibilityService() {

    companion object {
        private const val TAG = "OkoaEnforcement"
        private const val PREFS_NAME = "okoa_enforcement_prefs"
        private const val KEY_RESTRICTED_PACKAGES = "restricted_packages"
        private const val KEY_ENFORCEMENT_ACTIVE = "is_enforcement_active"

        val SYSTEM_WHITELIST = setOf("com.okoasem.mobile", "com.android.settings")

        @Volatile var isServiceRunning: Boolean = false
        private val connectedState = AtomicBoolean(false)
        val isServiceConnected: Boolean
            get() = connectedState.get()
        @Volatile var isEnforcementActive: Boolean = false
        @Volatile var isTotalLockdownActive: Boolean = false
        @Volatile var restrictedPackages: Set<String> = emptySet()
        @Volatile var instance: EnforcementAccessibilityService? = null
        @Volatile var accessibilityStatusCallback: ((String) -> Unit)? = null

        var blockedAppCallback: ((String) -> Unit)? = null
        private var lastBlockTime: Long = 0L
        private var lastBlockedPackage: String? = null

        fun getAccessibilityStatus(context: Context): String {
            val component = ComponentName(context, EnforcementAccessibilityService::class.java)
            val toggleEnabled = try {
                val configured = Settings.Secure.getString(
                    context.contentResolver,
                    Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES,
                )
                configured?.split(':')?.any { value ->
                    val configuredComponent = ComponentName.unflattenFromString(value)
                    configuredComponent == component || value == component.flattenToString()
                } == true
            } catch (t: Throwable) {
                Log.e(TAG, "Unable to read accessibility toggle state", t)
                false
            }

            if (!toggleEnabled) return "disabled"

            val listedByAccessibilityManager = try {
                val manager = context.getSystemService(Context.ACCESSIBILITY_SERVICE) as? AccessibilityManager
                manager?.getEnabledAccessibilityServiceList(AccessibilityServiceInfo.FEEDBACK_ALL_MASK)
                    ?.any { info ->
                        val serviceInfo = info.resolveInfo?.serviceInfo ?: return@any false
                        ComponentName(serviceInfo.packageName, serviceInfo.name) == component
                    } == true
            } catch (t: Throwable) {
                Log.e(TAG, "Unable to inspect enabled accessibility services", t)
                false
            }

            return if (connectedState.get() && listedByAccessibilityManager) {
                "enabled"
            } else {
                "malfunctioning"
            }
        }

        fun publishAccessibilityStatus(context: Context) {
            val status = try {
                getAccessibilityStatus(context)
            } catch (t: Throwable) {
                Log.e(TAG, "Unable to publish accessibility status", t)
                "malfunctioning"
            }
            try {
                Handler(Looper.getMainLooper()).post {
                    try {
                        accessibilityStatusCallback?.invoke(status)
                    } catch (t: Throwable) {
                        Log.e(TAG, "Accessibility status callback failed", t)
                    }
                }
            } catch (t: Throwable) {
                Log.e(TAG, "Unable to enqueue accessibility status callback", t)
            }
        }

        private fun setConnected(context: Context, connected: Boolean) {
            connectedState.set(connected)
            isServiceRunning = connected
            if (!connected) instance = null
            publishAccessibilityStatus(context)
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
                } catch (e: Exception) {
                    Log.e(TAG, "Failed to persist restricted packages: ${e.message}")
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
            } catch (e: Exception) {
                Log.e(TAG, "Failed to reset enforcement", e)
            }
        }
    }

    override fun onServiceConnected() {
        try {
            super.onServiceConnected()
            instance = this
            setConnected(applicationContext, true)
            val prefs = applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            try {
                EnforcementPolicyValidator.evaluateAndSyncUnplannedLockdown(
                    context = applicationContext,
                    prefs = prefs,
                    nowWallMs = System.currentTimeMillis(),
                    forceRefresh = true,
                )
            } catch (t: Throwable) {
                Log.e(TAG, "Initial accessibility policy evaluation failed", t)
            }
            if (restrictedPackages.isEmpty()) {
                try {
                    loadRestrictedPackages(applicationContext)
                } catch (t: Throwable) {
                    Log.e(TAG, "Initial restricted-package load failed", t)
                }
            }
        } catch (t: Throwable) {
            Log.e(TAG, "Accessibility service connection failed", t)
            setConnected(applicationContext, false)
        } finally {
            publishAccessibilityStatus(applicationContext)
        }
    }

    override fun onUnbind(intent: Intent?): Boolean {
        return try {
            setConnected(applicationContext, false)
            super.onUnbind(intent)
        } catch (t: Throwable) {
            Log.e(TAG, "Accessibility service unbind failed", t)
            false
        }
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
            } catch (_: Exception) {
            }
        }

        try {
            val defaultImePkg = Settings.Secure.getString(
                contentResolver,
                Settings.Secure.DEFAULT_INPUT_METHOD,
            )?.substringBefore('/')?.trim()
            if (!defaultImePkg.isNullOrEmpty() && packageName == defaultImePkg) {
                return true
            }
        } catch (_: Exception) {
        }

        return packageName == "com.android.systemui" &&
            event.eventType == AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        try {
            if (event == null) return
            if (event.eventType != AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED &&
                event.eventType != AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED
            ) {
                return
            }

            val now = System.currentTimeMillis()
            val prefs = applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val lockdownDecision = try {
                EnforcementPolicyValidator.evaluateAndSyncUnplannedLockdown(
                    context = applicationContext,
                    prefs = prefs,
                    nowWallMs = now,
                )
            } catch (t: Throwable) {
                Log.e(TAG, "Accessibility policy evaluation failed; skipping event", t)
                return
            }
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
            } else if (!EnforcementPolicyValidator.isOverrideActive(prefs, now)) {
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
                    isEnforcementActive = false
                    restrictedPackages = emptySet()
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
                    } else if (isEnforcementActive && restrictedPackages.contains(packageName)) {
                        shouldBlock = true
                    }
                }
            }

            if (!shouldBlock) return
            if (now - lastBlockTime < 1000L && lastBlockedPackage == packageName) return
            lastBlockTime = now
            lastBlockedPackage = packageName

            val lockIntent = Intent(applicationContext, MainActivity::class.java).apply {
                action = "com.okoasem.mobile.RESTRICTION_LOCK"
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP
                if (totalLockdown) {
                    putExtra("is_total_lockdown", true)
                } else {
                    putExtra("blocked_package", packageName)
                }
            }
            if (totalLockdown) {
                try {
                    performGlobalAction(GLOBAL_ACTION_BACK)
                    performGlobalAction(GLOBAL_ACTION_BACK)
                } catch (t: Throwable) {
                    Log.e(TAG, "Global back action failed", t)
                }
            }
            try {
                startActivity(lockIntent)
            } catch (t: Throwable) {
                Log.e(TAG, "Failed to start restriction activity directly", t)
                try {
                    performGlobalAction(GLOBAL_ACTION_HOME)
                } catch (homeError: Throwable) {
                    Log.e(TAG, "Home action failed", homeError)
                }
            }
            if (!totalLockdown) {
                try {
                    Handler(Looper.getMainLooper()).post {
                        try {
                            blockedAppCallback?.invoke(packageName)
                        } catch (t: Throwable) {
                            Log.e(TAG, "Blocked-app callback failed", t)
                        }
                    }
                } catch (t: Throwable) {
                    Log.e(TAG, "Unable to post blocked-app callback", t)
                }
            }
        } catch (t: Throwable) {
            Log.e(TAG, "Unhandled accessibility event failure; binder callback contained", t)
        }
    }

    override fun onInterrupt() {
        try {
            Log.w(TAG, "Accessibility service interrupted")
            setConnected(applicationContext, false)
        } catch (t: Throwable) {
            Log.e(TAG, "Accessibility interrupt handling failed", t)
        }
    }

    override fun onDestroy() {
        try {
            setConnected(applicationContext, false)
        } catch (t: Throwable) {
            Log.e(TAG, "Accessibility service cleanup failed", t)
        } finally {
            try {
                super.onDestroy()
            } catch (t: Throwable) {
                Log.e(TAG, "Accessibility super.onDestroy failed", t)
            }
        }
    }
}
