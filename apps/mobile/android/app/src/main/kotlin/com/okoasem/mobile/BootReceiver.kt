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
            Log.d("OkoaBackground", "BootReceiver: system boot detected ($action). Initializing autonomous EnforcementForegroundService...")

            // Start autonomous foreground service on device reboot
            EnforcementForegroundService.start(context)
        }
    }
}
