package com.okoasem.mobile

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log

class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_BOOT_COMPLETED || intent.action == "android.intent.action.QUICKBOOT_POWERON") {
            Log.d("OkoaBackground", "Device booted. OKOA SEM BootReceiver triggered.")
            
            // Note: If the Accessibility Service was active before the reboot, 
            // the Android OS automatically restarts it. 
            // In the production app, we will use this receiver to rebuild scheduled WorkManager alarms.
        }
    }
}
