package com.okoasem.mobile

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.hardware.Sensor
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
 * Adapter bridging native Android movement sensors & authoritative [MovementLeaseManager]
 * state with Flutter.
 *
 * Hardware sensor listeners are owned centrally by [EnforcementForegroundService] and
 * shared via [NativeMovementRuntime] so there is never a duplicate hardware listener
 * when Flutter opens, backgrounds, or closes.
 */
class StepSensorAdapter(
    private val context: Context,
    private val messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    companion object {
        const val METHOD_CHANNEL_NAME = "com.okoasem/movement_sensor"
        const val EVENT_CHANNEL_NAME = "com.okoasem/step_sensor_events"
        const val STATE_EVENT_CHANNEL_NAME = "com.okoasem/movement_state_events"
    }

    private var methodChannel: MethodChannel? = null
    private var stepEventChannel: EventChannel? = null
    private var stateEventChannel: EventChannel? = null
    private var stepEventSink: EventChannel.EventSink? = null
    private var stateEventSink: EventChannel.EventSink? = null

    private val sensorManager: SensorManager? by lazy {
        context.getSystemService(Context.SENSOR_SERVICE) as? SensorManager
    }

    private val stepCounterSensor: Sensor? by lazy {
        sensorManager?.getDefaultSensor(Sensor.TYPE_STEP_COUNTER)
    }

    @Volatile
    private var lastKnownStepCount: Long? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    private val rawStepListener: (Int) -> Unit = { steps ->
        lastKnownStepCount = steps.toLong()
        mainHandler.post {
            stepEventSink?.success(steps)
        }
    }

    private val snapshotListener: (MovementNativeSnapshot) -> Unit = { snapshot ->
        mainHandler.post {
            stateEventSink?.success(snapshot.toMap())
        }
    }

    fun setup() {
        methodChannel = MethodChannel(messenger, METHOD_CHANNEL_NAME).apply {
            setMethodCallHandler(this@StepSensorAdapter)
        }
        stepEventChannel = EventChannel(messenger, EVENT_CHANNEL_NAME).apply {
            setStreamHandler(this@StepSensorAdapter)
        }
        stateEventChannel = EventChannel(messenger, STATE_EVENT_CHANNEL_NAME).apply {
            setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    stateEventSink = events
                    NativeMovementRuntime.addSnapshotListener(snapshotListener)
                    val initial = NativeMovementRuntime.currentSnapshot(context)
                    mainHandler.post {
                        stateEventSink?.success(initial.toMap())
                    }
                }

                override fun onCancel(arguments: Any?) {
                    NativeMovementRuntime.removeSnapshotListener(snapshotListener)
                    stateEventSink = null
                }
            })
        }
    }

    fun isSensorAvailable(): Boolean {
        return stepCounterSensor != null
    }

    fun hasActivityRecognitionPermission(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            ContextCompat.checkSelfPermission(
                context,
                Manifest.permission.ACTIVITY_RECOGNITION,
            ) == PackageManager.PERMISSION_GRANTED
        } else {
            true
        }
    }

    fun startListening(call: MethodCall? = null): Boolean {
        if (!isSensorAvailable() || !hasActivityRecognitionPermission()) {
            return false
        }
        NativeMovementRuntime.addRawStepListener(rawStepListener)
        val args = call?.arguments as? Map<*, *>
        val occId = (args?.get("occurrenceId") as? String)?.takeIf { it.isNotBlank() } ?: "manual_session"
        val taskId = args?.get("taskId") as? String
        val taskTitle = (args?.get("taskTitle") as? String)?.takeIf { it.isNotBlank() } ?: "Movement Session"
        val targetSteps = (args?.get("targetSteps") as? Number)?.toInt() ?: 2000
        val initialSteps = (args?.get("initialAccumulatedSteps") as? Number)?.toInt() ?: 0

        NativeMovementRuntime.startManualSession(
            context = context,
            spec = MovementOccurrenceSpec(
                occurrenceId = occId,
                taskId = taskId,
                taskTitle = taskTitle,
                targetSteps = targetSteps.coerceAtLeast(1),
                initialAccumulatedSteps = initialSteps.coerceAtLeast(0),
            ),
        )
        return true
    }

    fun stopListening() {
        NativeMovementRuntime.removeRawStepListener(rawStepListener)
        NativeMovementRuntime.stopManualSession(context)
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
                result.success(startListening(call))
            }
            "stopTracking" -> {
                stopListening()
                result.success(true)
            }
            "getCurrentStepCount" -> {
                result.success(lastKnownStepCount)
            }
            "getMovementState" -> {
                result.success(NativeMovementRuntime.currentSnapshot(context).toMap())
            }
            "acknowledgeMovementCompletion" -> {
                val occId = call.argument<String>("occurrenceId")
                if (!occId.isNullOrBlank()) {
                    NativeMovementRuntime.acknowledgeCompletion(context, occId)
                }
                result.success(true)
            }
            else -> result.notImplemented()
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        stepEventSink = events
        NativeMovementRuntime.addRawStepListener(rawStepListener)
        lastKnownStepCount?.let { count ->
            mainHandler.post {
                stepEventSink?.success(count.toInt())
            }
        }
    }

    override fun onCancel(arguments: Any?) {
        NativeMovementRuntime.removeRawStepListener(rawStepListener)
        stepEventSink = null
    }

    fun cleanup() {
        NativeMovementRuntime.removeRawStepListener(rawStepListener)
        NativeMovementRuntime.removeSnapshotListener(snapshotListener)
        methodChannel?.setMethodCallHandler(null)
        methodChannel = null
        stepEventChannel?.setStreamHandler(null)
        stepEventChannel = null
        stateEventChannel?.setStreamHandler(null)
        stateEventChannel = null
        stepEventSink = null
        stateEventSink = null
    }
}
