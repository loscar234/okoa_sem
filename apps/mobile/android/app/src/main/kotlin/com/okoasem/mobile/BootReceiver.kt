package com.okoasem.mobile

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log

class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_BOOT_COMPLETED || intent.action == "android.intent.action.QUICKBOOT_POWERON") {
            Log.d("OkoaBackground", "Device booted. Attempting to restore OKOA SEM enforcement state.")
            
            // In a production app, we read SharedPreferences here to see if a task was active.
            // For the POC, we verify that the BroadcastReceiver fires successfully on the Infinix device.
            
            val launchIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK
            }
            // context.startActivity(launchIntent) // Disabled for POC to prevent aggressive popups
        }
    }
}
