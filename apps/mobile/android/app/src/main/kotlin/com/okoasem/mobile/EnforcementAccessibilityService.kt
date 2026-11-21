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
                    Log.e(TAG, "Failed to persist restricted packages cache: ${e.message}")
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
            } catch (e: Exception) {}
        }

        /**
         * Queries live interactive Accessibility windows to identify the currently visible
         * application package even when the screen was turned off and back on without emitting
         * a new `ACTIVITY_RESUMED` event.
         */
        fun currentForegroundApplicationPackage(): String? {
            val svc = instance ?: return null
            val defaultImePkg = try {
                Settings.Secure.getString(
                    svc.contentResolver,
                    Settings.Secure.DEFAULT_INPUT_METHOD,
                )?.substringBefore('/')?.trim()
            } catch (_: Throwable) {
                null
            }

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
                try {
                    val appWindows = svc.windows
                        ?.filter { it.type == AccessibilityWindowInfo.TYPE_APPLICATION }
                        ?.sortedWith(
                            compareByDescending<AccessibilityWindowInfo> { it.isActive }
                                .thenByDescending { it.isFocused },
                        )
                        .orEmpty()
                    for (win in appWindows) {
                        val pkg = try {
                            win.root?.packageName?.toString()?.trim()
                        } catch (_: Throwable) {
                            null
                        }
                        if (!pkg.isNullOrEmpty() &&
                            pkg != "com.android.systemui" &&
                            (defaultImePkg.isNullOrEmpty() || pkg != defaultImePkg)
                        ) {
                            return pkg
                        }
                    }
                } catch (_: Throwable) {}
            }

            return try {
                val rootPkg = svc.rootInActiveWindow?.packageName?.toString()?.trim()
                if (!rootPkg.isNullOrEmpty() &&
                    rootPkg != "com.android.systemui" &&
                    (defaultImePkg.isNullOrEmpty() || rootPkg != defaultImePkg)
                ) {
                    rootPkg
                } else {
                    null
                }
            } catch (_: Throwable) {
                null
            }
        }
    }

override fun onServiceConnected() {
    super.onServiceConnected()
    isServiceRunning = true
    instance = this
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
}

override fun onUnbind(intent: Intent?): Boolean {
    isServiceRunning = false
    instance = null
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
    if (event == null) return
    if (event.eventType == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED ||
        event.eventType == AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED ||
        event.eventType == AccessibilityEvent.TYPE_WINDOWS_CHANGED) {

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

        val packageName = event.packageName?.toString()
            ?: currentForegroundApplicationPackage()
            ?: return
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
            val launched = RestrictionLaunchHelper.launchRestrictionWall(
                context = applicationContext,
                lockIntent = lockIntent,
                performBackFirst = totalLockdown,
                performHomeFirst = !totalLockdown,
                requestCode = if (totalLockdown) 70010 else 9003,
                postFullScreenNotification = false,
                notificationTitle = if (totalLockdown) {
                    "7:00 AM Plan Required"
                } else {
                    "Application Restricted"
                },
                notificationBody = if (totalLockdown) {
                    "Create at least one valid task for today to unlock your applications."
                } else {
                    "Return to Okoa Sem to view your active focus session."
                },
            )
            if (!launched) {
                Log.w(TAG, "Restriction activity launch deferred; retaining restriction state for retry.")
            }
            if (!totalLockdown) {
                Handler(Looper.getMainLooper()).post {
                    blockedAppCallback?.invoke(packageName)
                }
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
