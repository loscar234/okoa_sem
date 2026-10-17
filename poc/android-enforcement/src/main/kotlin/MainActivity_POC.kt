package com.okoasem.mobile

import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val ENFORCEMENT_CHANNEL = "com.okoasem/enforcement_channel"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, ENFORCEMENT_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "isAccessibilityServiceEnabled" -> {
                    result.success(EnforcementAccessibilityService.isServiceRunning)
                }
                "setEnforcementActive" -> {
                    val active = call.argument<Boolean>("active") ?: false
                    EnforcementAccessibilityService.isEnforcementActive = active
                    result.success(active)
                }
                else -> result.notImplemented()
            }
        }
    }
}
