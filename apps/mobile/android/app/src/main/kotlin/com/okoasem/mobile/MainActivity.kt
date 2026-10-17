package com.okoasem.mobile

import android.app.AppOpsManager
import android.content.Context
import android.content.Intent
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.location.LocationManager
import android.net.Uri
import android.os.Build
import android.os.Process
import android.provider.Settings
import androidx.annotation.NonNull
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val USAGE_CHANNEL = "com.okoasem/usage_monitor"
    private val ENFORCEMENT_CHANNEL = "com.okoasem/enforcement_channel"
    private val MOVEMENT_CHANNEL = "com.okoasem/movement_channel"
    private val STEP_STREAM = "com.okoasem/step_stream"

    private var sensorManager: SensorManager? = null
    private var stepSensor: Sensor? = null

    override fun configureFlutterEngine(@NonNull flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        sensorManager = getSystemService(Context.SENSOR_SERVICE) as SensorManager
        stepSensor = sensorManager?.getDefaultSensor(Sensor.TYPE_STEP_COUNTER)

        // 1. Usage Monitor
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, USAGE_CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "checkUsagePermission") result.success(hasUsageStatsPermission())
            else result.notImplemented()
        }

        // 2. Enforcement
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, ENFORCEMENT_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "isAccessibilityServiceEnabled" -> result.success(EnforcementAccessibilityService.isServiceRunning)
                "setEnforcementActive" -> {
                    val active = call.argument<Boolean>("active") ?: false
                    EnforcementAccessibilityService.isEnforcementActive = active
                    result.success(active)
                }
                else -> result.notImplemented()
            }
        }

        // 3. Movement & Sensors
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, MOVEMENT_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "checkSensors" -> {
                    val locationManager = getSystemService(Context.LOCATION_SERVICE) as LocationManager
                    result.success(mapOf(
                        "hasStepCounter" to (stepSensor != null),
                        "hasAccelerometer" to (sensorManager?.getDefaultSensor(Sensor.TYPE_ACCELEROMETER) != null),
                        "isGpsEnabled" to locationManager.isProviderEnabled(LocationManager.GPS_PROVIDER)
                    ))
                }
                "requestPermissions" -> {
                    requestPermissions(arrayOf(
                        android.Manifest.permission.ACTIVITY_RECOGNITION,
                        android.Manifest.permission.ACCESS_FINE_LOCATION
                    ), 101)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        // 4. Live Step Counter Stream
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, STEP_STREAM).setStreamHandler(
            object : EventChannel.StreamHandler, SensorEventListener {
                private var eventSink: EventChannel.EventSink? = null

                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                    stepSensor?.let {
                        sensorManager?.registerListener(this, it, SensorManager.SENSOR_DELAY_NORMAL)
                    } ?: events?.error("UNAVAILABLE", "Step counter not available", null)
                }

                override fun onCancel(arguments: Any?) {
                    sensorManager?.unregisterListener(this)
                    eventSink = null
                }

                override fun onSensorChanged(event: SensorEvent?) {
                    if (event?.sensor?.type == Sensor.TYPE_STEP_COUNTER) {
                        eventSink?.success(event.values[0])
                    }
                }

                override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
            }
        )
    }

    private fun hasUsageStatsPermission(): Boolean {
        val appOps = getSystemService(Context.APP_OPS_SERVICE) as? AppOpsManager ?: return false
        val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            appOps.unsafeCheckOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), packageName)
        } else {
            appOps.checkOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), packageName)
        }
        return mode == AppOpsManager.MODE_ALLOWED
    }
}
