package com.okoasem.mobile

import android.content.Context
import android.os.SystemClock
import java.util.concurrent.CopyOnWriteArraySet

/**
 * In-process coordinator sharing authoritative native movement snapshots between
 * [EnforcementForegroundService] (single hardware sensor owner) and [StepSensorAdapter].
 *
 * Eliminates duplicate hardware sensor listeners while giving Flutter instantaneous
 * access to the native lease, cadence, and occurrence completion state.
 */
object NativeMovementRuntime {
    private val snapshotListeners = CopyOnWriteArraySet<(MovementNativeSnapshot) -> Unit>()
    private val rawStepListeners = CopyOnWriteArraySet<(Int) -> Unit>()

    @Volatile
    private var latestSnapshot: MovementNativeSnapshot? = null

    @Volatile
    private var manualSessionSpec: MovementOccurrenceSpec? = null

    @Volatile
    var isServiceSensorOwnerActive: Boolean = false

    fun publishSnapshot(snapshot: MovementNativeSnapshot) {
        latestSnapshot = snapshot
        for (listener in snapshotListeners) {
            try {
                listener(snapshot)
            } catch (_: Throwable) {}
        }
    }

    fun publishRawSteps(rawSteps: Int) {
        for (listener in rawStepListeners) {
            try {
                listener(rawSteps)
            } catch (_: Throwable) {}
        }
    }

    fun addSnapshotListener(listener: (MovementNativeSnapshot) -> Unit) {
        snapshotListeners.add(listener)
    }

    fun removeSnapshotListener(listener: (MovementNativeSnapshot) -> Unit) {
        snapshotListeners.remove(listener)
    }

    fun addRawStepListener(listener: (Int) -> Unit) {
        rawStepListeners.add(listener)
    }

    fun removeRawStepListener(listener: (Int) -> Unit) {
        rawStepListeners.remove(listener)
    }

    fun getManualSession(): MovementOccurrenceSpec? = manualSessionSpec

    fun startManualSession(context: Context, spec: MovementOccurrenceSpec) {
        manualSessionSpec = spec
        EnforcementForegroundService.start(context.applicationContext)
        EnforcementForegroundService.notifyPolicyUpdated(context.applicationContext)
    }

    fun stopManualSession(context: Context) {
        manualSessionSpec = null
        EnforcementForegroundService.notifyPolicyUpdated(context.applicationContext)
    }

    fun currentSnapshot(context: Context): MovementNativeSnapshot {
        latestSnapshot?.let { cached ->
            val nowElapsed = SystemClock.elapsedRealtime()
            val prefs = context.getSharedPreferences(EnforcementPolicyValidator.PREFS_NAME, Context.MODE_PRIVATE)
            val storedBoot = prefs.getString(MovementLeaseManager.KEY_BOOT_SESSION_ID, null)
            val currentBoot = AndroidBootSessionProvider(context).currentBootSessionId()
            if (storedBoot == null || storedBoot == currentBoot) {
                if (!cached.isMoving || cached.movementLeaseUntilElapsedMs > nowElapsed) {
                    return cached
                }
            }
        }
        val prefs = context.getSharedPreferences(EnforcementPolicyValidator.PREFS_NAME, Context.MODE_PRIVATE)
        val manager = MovementLeaseManager(
            store = SharedPrefsMovementStateStore(prefs),
            bootSessionProvider = AndroidBootSessionProvider(context),
            initialNowElapsedMs = SystemClock.elapsedRealtime(),
        )
        return manager.evaluateTick(SystemClock.elapsedRealtime(), System.currentTimeMillis())
    }

    fun acknowledgeCompletion(context: Context, occurrenceId: String) {
        val prefs = context.getSharedPreferences(EnforcementPolicyValidator.PREFS_NAME, Context.MODE_PRIVATE)
        val manager = MovementLeaseManager(
            store = SharedPrefsMovementStateStore(prefs),
            bootSessionProvider = AndroidBootSessionProvider(context),
            initialNowElapsedMs = SystemClock.elapsedRealtime(),
        )
        manager.acknowledgeCompletedOccurrence(
            occurrenceId = occurrenceId,
            nowMs = SystemClock.elapsedRealtime(),
            nowWallMs = System.currentTimeMillis(),
        )
        latestSnapshot = manager.snapshotAt(SystemClock.elapsedRealtime(), System.currentTimeMillis())
        EnforcementForegroundService.notifyPolicyUpdated(context.applicationContext)
    }
}
