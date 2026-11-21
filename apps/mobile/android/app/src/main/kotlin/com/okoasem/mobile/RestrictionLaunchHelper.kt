package com.okoasem.mobile

import android.accessibilityservice.AccessibilityService
import android.app.ActivityOptions
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.util.Log
import androidx.core.app.NotificationCompat

/**
 * Centralizes launching [MainActivity] (`RESTRICTION_LOCK`) across Android 14/15
 * Background Activity Launch (BAL) boundaries using AccessibilityService privileges,
 * explicit [ActivityOptions] creator/sender BAL opt-ins (when `SYSTEM_ALERT_WINDOW` is
 * granted), and high-priority full-screen intent alarm notifications as guaranteed fallback.
 */
object RestrictionLaunchHelper {
    private const val TAG = "OkoaRestrictionLaunch"
    private const val FALLBACK_CHANNEL_ID = "okoa_restriction_lock_channel"
    private const val FALLBACK_CHANNEL_NAME = "Restriction Lock Alerts"
    private const val FALLBACK_NOTIF_ID = 9101

    private fun buildBalOptionsBundle(): Bundle? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            return null
        }
        return try {
            ActivityOptions.makeBasic().apply {
                setPendingIntentCreatorBackgroundActivityStartMode(
                    ActivityOptions.MODE_BACKGROUND_ACTIVITY_START_ALLOWED,
                )
                setPendingIntentBackgroundActivityStartMode(
                    ActivityOptions.MODE_BACKGROUND_ACTIVITY_START_ALLOWED,
                )
            }.toBundle()
        } catch (_: Throwable) {
            null
        }
    }

    fun buildRestrictionPendingIntent(
        context: Context,
        requestCode: Int,
        lockIntent: Intent,
    ): PendingIntent {
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        val optionsBundle = buildBalOptionsBundle()
        return if (optionsBundle != null) {
            PendingIntent.getActivity(context, requestCode, lockIntent, flags, optionsBundle)
        } else {
            PendingIntent.getActivity(context, requestCode, lockIntent, flags)
        }
    }

    fun launchRestrictionWall(
        context: Context,
        lockIntent: Intent,
        performBackFirst: Boolean = false,
        performHomeFirst: Boolean = false,
        requestCode: Int = 9002,
        postFullScreenNotification: Boolean = false,
        notificationTitle: String = "Application Restricted",
        notificationBody: String = "Return to Okoa Sem to view your active focus rule.",
        notificationId: Int = FALLBACK_NOTIF_ID,
    ): Boolean {
        val appContext = context.applicationContext
        val optionsBundle = buildBalOptionsBundle()
        var launched = false

        // 1. Bound AccessibilityService is exempt from BAL and can dismiss the offending app window.
        val service = EnforcementAccessibilityService.instance
        if (service != null) {
            try {
                if (performBackFirst) {
                    service.performGlobalAction(AccessibilityService.GLOBAL_ACTION_BACK)
                    service.performGlobalAction(AccessibilityService.GLOBAL_ACTION_BACK)
                }
                if (performHomeFirst) {
                    service.performGlobalAction(AccessibilityService.GLOBAL_ACTION_HOME)
                }
            } catch (_: Throwable) {}

            try {
                if (optionsBundle != null) {
                    service.startActivity(lockIntent, optionsBundle)
                } else {
                    service.startActivity(lockIntent)
                }
                launched = true
            } catch (e: Throwable) {
                Log.w(TAG, "AccessibilityService.startActivity failed: ${e.message}")
            }
        }

        // 2. PendingIntent with explicit BAL opt-in (succeeds on Android 14/15 with SYSTEM_ALERT_WINDOW).
        val pendingIntent = buildRestrictionPendingIntent(appContext, requestCode, lockIntent)
        val canDrawOverlays = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            Settings.canDrawOverlays(appContext)
        } else {
            true
        }

        if (!launched || canDrawOverlays) {
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE && optionsBundle != null) {
                    pendingIntent.send(appContext, 0, null, null, null, null, optionsBundle)
                } else {
                    pendingIntent.send()
                }
                launched = true
            } catch (e: Throwable) {
                Log.w(TAG, "PendingIntent BAL send deferred: ${e.message}")
            }
        }

        // 3. Direct context startActivity fallback
        if (!launched) {
            try {
                if (optionsBundle != null) {
                    appContext.startActivity(lockIntent, optionsBundle)
                } else {
                    appContext.startActivity(lockIntent)
                }
                launched = true
            } catch (e: Throwable) {
                Log.w(TAG, "Direct context.startActivity blocked by OS: ${e.message}")
            }
        }

        // 4. Full-screen alarm notification fallback if requested or if direct launches failed
        if (postFullScreenNotification || !launched) {
            postFullScreenLockNotification(
                context = appContext,
                pendingIntent = pendingIntent,
                title = notificationTitle,
                body = notificationBody,
                notificationId = notificationId,
            )
        }

        return launched
    }

    fun postFullScreenLockNotification(
        context: Context,
        pendingIntent: PendingIntent,
        title: String,
        body: String,
        notificationId: Int = FALLBACK_NOTIF_ID,
    ) {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                FALLBACK_CHANNEL_ID,
                FALLBACK_CHANNEL_NAME,
                NotificationManager.IMPORTANCE_HIGH,
            ).apply {
                description = "Full-screen alerts displayed when a restricted app or focus session triggers"
                enableVibration(true)
                setBypassDnd(true)
            }
            manager.createNotificationChannel(channel)
        }

        val notification = NotificationCompat.Builder(context, FALLBACK_CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(body)
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setFullScreenIntent(pendingIntent, true)
            .setContentIntent(pendingIntent)
            .setAutoCancel(true)
            .build()

        try {
            manager.notify(notificationId, notification)
        } catch (e: Throwable) {
            Log.e(TAG, "Failed posting full-screen lock notification: ${e.message}")
        }
    }
}