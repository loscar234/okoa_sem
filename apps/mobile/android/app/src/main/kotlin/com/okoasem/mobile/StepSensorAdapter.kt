package com.okoasem.mobile

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Adapter bridging Android's hardware step-counter sensor with Flutter.
 *
 * Implements low-overhead event streaming and polling for Sensor.TYPE_STEP_COUNTER.
 * Unregisters listeners when not in active use to conserve battery.
 */
class StepSensorAdapter(
    private val context: Context,
    private val messenger: BinaryMessenger
) : SensorEventListener, MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    companion object {
        const val METHOD_CHANNEL_NAME = "com.okoasem/movement_sensor"
        const val EVENT_CHANNEL_NAME = "com.okoasem/step_sensor_events"
    }

    private var methodChannel: MethodChannel? = null
    private var eventChannel: EventChannel? = null
    private var eventSink: EventChannel.EventSink? = null

    private val sensorManager: SensorManager? by lazy {
        context.getSystemService(Context.SENSOR_SERVICE) as? SensorManager
    }

    private val stepCounterSensor: Sensor? by lazy {
        sensorManager?.getDefaultSensor(Sensor.TYPE_STEP_COUNTER)
    }

    @Volatile
    private var isListening: Boolean = false

    @Volatile
    private var lastKnownStepCount: Long? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    fun setup() {
        methodChannel = MethodChannel(messenger, METHOD_CHANNEL_NAME).apply {
            setMethodCallHandler(this@StepSensorAdapter)
        }
        eventChannel = EventChannel(messenger, EVENT_CHANNEL_NAME).apply {
            setStreamHandler(this@StepSensorAdapter)
        }
    }

    fun isSensorAvailable(): Boolean {
        return stepCounterSensor != null
    }

    fun hasActivityRecognitionPermission(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            ContextCompat.checkSelfPermission(
                context,
                Manifest.permission.ACTIVITY_RECOGNITION
            ) == PackageManager.PERMISSION_GRANTED
        } else {
            true
        }
    }

    @Synchronized
    fun startListening(): Boolean {
        if (isListening) return true
        val sm = sensorManager ?: return false
        val sensor = stepCounterSensor ?: return false

        // Register with SENSOR_DELAY_UI for responsive step counter events
        val registered = sm.registerListener(this, sensor, SensorManager.SENSOR_DELAY_UI)
        isListening = registered
        return registered
    }

    @Synchronized
    fun stopListening() {
        if (!isListening) return
        sensorManager?.unregisterListener(this)
        isListening = false
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "isStepCounterAvailable" -> {
                result.success(isSensorAvailable())
            }
            "hasPermission" -> {
                result.success(hasActivityRecognitionPermission())
            }
            "startTracking" -> {
                val success = startListening()
                result.success(success)
            }
            "stopTracking" -> {
                stopListening()
                result.success(true)
            }
            "getCurrentStepCount" -> {
                if (lastKnownStepCount == null) {
                    startListening()
                }
                result.success(lastKnownStepCount)
            }
            else -> result.notImplemented()
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
        startListening()
        // If we already have a previous sensor reading, deliver it immediately
        lastKnownStepCount?.let { count ->
            mainHandler.post {
                eventSink?.success(count)
            }
        }
    }

    override fun onCancel(arguments: Any?) {
        stopListening()
        eventSink = null
    }

    override fun onSensorChanged(event: SensorEvent?) {
        if (event?.sensor?.type == Sensor.TYPE_STEP_COUNTER) {
            val count = event.values.firstOrNull()?.toLong() ?: return
            lastKnownStepCount = count
            mainHandler.post {
                eventSink?.success(count)
            }
        }
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {
        // Step counter accuracy changes require no state adjustments
    }

    fun cleanup() {
        stopListening()
        methodChannel?.setMethodCallHandler(null)
        methodChannel = null
        eventChannel?.setStreamHandler(null)
        eventChannel = null
        eventSink = null
    }
}
