package com.okoasem.mobile

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log

class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action
        if (action == Intent.ACTION_BOOT_COMPLETED ||
            action == "android.intent.action.QUICKBOOT_POWERON" ||
            action == Intent.ACTION_MY_PACKAGE_REPLACED) {
            Log.d("OkoaBackground", "BootReceiver: system boot detected ($action). Evaluating unplanned-day lockdown & starting EnforcementForegroundService...")

            val prefs = context.getSharedPreferences(
                EnforcementPolicyValidator.PREFS_NAME,
                Context.MODE_PRIVATE,
            )
            EnforcementPolicyValidator.evaluateAndSyncUnplannedLockdown(
                context = context,
                prefs = prefs,
                nowWallMs = System.currentTimeMillis(),
                forceRefresh = true,
            )
            DailyLockdownReceiver.scheduleNextAlarms(context)

            // Start autonomous foreground service on device reboot
            EnforcementForegroundService.start(context)
        }
    }
}
