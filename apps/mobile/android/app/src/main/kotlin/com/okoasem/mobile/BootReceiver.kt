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
            Log.d("OkoaBackground", "BootReceiver triggered with action: $action. Resetting stale enforcement preferences.")

            // Reset stale in-memory and persistent enforcement snapshots so stale blocks
            // are never applied across reboots or app upgrades before Flutter reconciles active schedules.
            EnforcementAccessibilityService.resetEnforcement(context)
            Log.d("OkoaBackground", "BootReceiver: Device rebooted. Stale enforcement preferences cleared; movement sensors will detect counter reset and reconcile on resume.")
        }
    }
}
