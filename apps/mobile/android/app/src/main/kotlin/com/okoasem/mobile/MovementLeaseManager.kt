package com.okoasem.mobile

import android.content.Context
import android.content.SharedPreferences
import android.os.SystemClock
import android.provider.Settings

/**
 * Real-time physical movement activity state monitored by native sensors.
 *
 * Intentionally orthogonal to [MovementTaskProgressStatus]: a completed task
 * cleanly coexists with [STATIONARY] without coupling task completion to live cadence.
 */
enum class MovementActivityStatus(val wireName: String) {
    INACTIVE("inactive"),
    STATIONARY("stationary"),
    VERIFYING("verifying"),
    MOVING("moving"),
    SENSOR_UNAVAILABLE("sensorUnavailable");

    companion object {
        fun fromWireName(value: String?): MovementActivityStatus {
            val normalized = value?.trim()?.lowercase() ?: return INACTIVE
            return entries.firstOrNull { it.wireName.lowercase() == normalized } ?: INACTIVE
        }
    }
}

/**
 * Per-occurrence movement progress status tracked independently per active occurrence.
 */
enum class MovementTaskProgressStatus(val wireName: String) {
    NOT_STARTED("notStarted"),
    IN_PROGRESS("inProgress"),
    COMPLETED("completed");

    companion object {
        fun fromWireName(value: String?): MovementTaskProgressStatus {
            val normalized = value?.trim()?.lowercase() ?: return NOT_STARTED
            return entries.firstOrNull { it.wireName.lowercase() == normalized } ?: NOT_STARTED
        }
    }
}

/**
 * Provides the active OS boot session identifier so service restarts in the
 * same boot can be distinguished from device reboots.
 */
interface BootSessionProvider {
    fun currentBootSessionId(): String
}

/**
 * Deterministic [BootSessionProvider] for JVM unit tests.
 */
class FixedBootSessionProvider(
    var bootSessionId: String = "boot-session-1",
) : BootSessionProvider {
    override fun currentBootSessionId(): String = bootSessionId
}

/**
 * Android implementation backed by `Settings.Global.BOOT_COUNT`, falling back
 * to boot epoch bucket if unavailable.
 */
class AndroidBootSessionProvider(
    private val context: Context,
) : BootSessionProvider {
    override fun currentBootSessionId(): String {
        val bootCount = try {
            Settings.Global.getInt(context.contentResolver, Settings.Global.BOOT_COUNT, -1)
        } catch (_: Throwable) {
            -1
        }
        if (bootCount >= 0) {
            return "boot_$bootCount"
        }
        val approxBootMs = System.currentTimeMillis() - SystemClock.elapsedRealtime()
        return "boot_epoch_${approxBootMs / 10_000L}"
    }
}

/**
 * Schedule configuration passed into native movement tracking for one occurrence.
 */
data class MovementOccurrenceSpec(
    val occurrenceId: String,
    val taskId: String?,
    val taskTitle: String?,
    val targetSteps: Int,
    val restrictedApps: Set<String> = emptySet(),
    val enforceWithTime: Boolean = false,
    val minimumQualifyingDurationMinutes: Int = 0,
    val allowEarlyCompletion: Boolean = true,
    val scheduledStartWallMs: Long = 0L,
    val scheduledEndWallMs: Long = 0L,
    val initialAccumulatedSteps: Int = 0,
)

/**
 * Mutable internal state for an individual scheduled movement occurrence.
 */
data class OccurrenceMovementProgress(
    val occurrenceId: String,
    val taskId: String?,
    val taskTitle: String?,
    val targetSteps: Int,
    val accumulatedSteps: Int,
    val progressStatus: MovementTaskProgressStatus,
    val restrictedApps: Set<String>,
    val enforceWithTime: Boolean = false,
    val minimumQualifyingDurationMinutes: Int = 0,
    val allowEarlyCompletion: Boolean = true,
    val startedElapsedMs: Long = 0L,
    val scheduledEndWallMs: Long = 0L,
) {
    fun toMap(): Map<String, Any?> = mapOf(
        "occurrenceId" to occurrenceId,
        "taskId" to taskId,
        "taskTitle" to taskTitle,
        "targetSteps" to targetSteps,
        "accumulatedSteps" to accumulatedSteps,
        "taskProgressStatus" to progressStatus.wireName,
        "completed" to (progressStatus == MovementTaskProgressStatus.COMPLETED),
        "restrictedApps" to restrictedApps.toList(),
    )
}

/**
 * Immutable snapshot representing the authoritative native movement, lease, and
 * per-occurrence progress state published to enforcement and Flutter UI listeners.
 */
data class MovementNativeSnapshot(
    val occurrenceId: String?,
    val taskId: String?,
    val taskTitle: String?,
    val accumulatedSteps: Int,
    val targetSteps: Int,
    val activityStatus: MovementActivityStatus,
    val taskProgressStatus: MovementTaskProgressStatus,
    val isMoving: Boolean,
    val leaseRemainingMs: Long,
    val movementLeaseUntilElapsedMs: Long,
    val movementLeaseUntilWallMs: Long,
    val sensorAvailable: Boolean,
    val bootSessionId: String,
    val recentStepsInWindow: Int,
    val stepsNeededToVerify: Int,
    val pendingCompletedOccurrenceId: String?,
    val pendingCompletedOccurrenceIds: Set<String>,
    val completedOccurrenceIds: Set<String>,
    val occurrences: List<OccurrenceMovementProgress>,
    val updatedAtElapsedMs: Long,
    val updatedAtWallMs: Long,
) {
    fun toMap(): Map<String, Any?> = mapOf(
        "occurrenceId" to occurrenceId,
        "taskId" to taskId,
        "taskTitle" to taskTitle,
        "accumulatedSteps" to accumulatedSteps,
        "targetSteps" to targetSteps,
        "activityStatus" to activityStatus.wireName,
        "taskProgressStatus" to taskProgressStatus.wireName,
        // Legacy compatibility string representing effective state
        "movementStatus" to if (taskProgressStatus == MovementTaskProgressStatus.COMPLETED &&
            occurrences.none { it.progressStatus != MovementTaskProgressStatus.COMPLETED }
        ) {
            MovementTaskProgressStatus.COMPLETED.wireName
        } else {
            activityStatus.wireName
        },
        "isMoving" to isMoving,
        "leaseRemainingMs" to leaseRemainingMs,
        "movementLeaseUntilElapsed" to movementLeaseUntilElapsedMs,
        "movementLeaseUntil" to movementLeaseUntilWallMs,
        "sensorAvailable" to sensorAvailable,
        "bootSessionId" to bootSessionId,
        "recentStepsInWindow" to recentStepsInWindow,
        "stepsNeededToVerify" to stepsNeededToVerify,
        "pendingCompletedOccurrenceId" to pendingCompletedOccurrenceId,
        "pendingCompletedOccurrenceIds" to pendingCompletedOccurrenceIds.toList(),
        "completedOccurrenceIds" to completedOccurrenceIds.toList(),
        "occurrences" to occurrences.map { it.toMap() },
        "updatedAtElapsedMs" to updatedAtElapsedMs,
        "updatedAtMs" to updatedAtWallMs,
    )
}

/**
 * Storage abstraction so [MovementLeaseManager] can be unit-tested on the JVM without
 * Android framework dependencies while persisting runtime state cleanly in [SharedPreferences].
 */
interface MovementNativeStateStore {
    fun getString(key: String): String?
    fun getInt(key: String, defaultValue: Int): Int
    fun getLong(key: String, defaultValue: Long): Long
    fun getBoolean(key: String, defaultValue: Boolean): Boolean
    fun writeBatch(
        strings: Map<String, String?>,
        ints: Map<String, Int>,
        longs: Map<String, Long>,
        booleans: Map<String, Boolean>,
    )
}

class SharedPrefsMovementStateStore(
    private val prefs: SharedPreferences,
) : MovementNativeStateStore {
    override fun getString(key: String): String? = prefs.getString(key, null)
    override fun getInt(key: String, defaultValue: Int): Int = prefs.getInt(key, defaultValue)
    override fun getLong(key: String, defaultValue: Long): Long = prefs.getLong(key, defaultValue)
    override fun getBoolean(key: String, defaultValue: Boolean): Boolean = prefs.getBoolean(key, defaultValue)

    override fun writeBatch(
        strings: Map<String, String?>,
        ints: Map<String, Int>,
        longs: Map<String, Long>,
        booleans: Map<String, Boolean>,
    ) {
        val editor = prefs.edit()
        strings.forEach { (k, v) -> if (v == null) editor.remove(k) else editor.putString(k, v) }
        ints.forEach { (k, v) -> editor.putInt(k, v) }
        longs.forEach { (k, v) -> editor.putLong(k, v) }
        booleans.forEach { (k, v) -> editor.putBoolean(k, v) }
        editor.apply()
    }
}

/**
 * Authoritative native controller for background movement tracking, cadence verification,
 * monotonic lease management, multi-occurrence progress isolation, and reboot safety.
 *
 * Security invariants:
 * - Leases use strictly monotonic elapsed-realtime deadlines ([leaseExpiresAtElapsedMs]).
 * - Boot identity changes ALWAYS revoke any active unlock lease and reset raw baselines.
 * - Same-boot restarts recover valid baseline & checkpoints while rejecting expired/invalid leases.
 * - Fails closed (`BLOCK`) on sensor errors, counter jumps/resets, or lease expiry.
 */
class MovementLeaseManager(
    private val cadenceDetector: MovementCadenceDetector = MovementCadenceDetector(),
    private val store: MovementNativeStateStore? = null,
    private val bootSessionProvider: BootSessionProvider = FixedBootSessionProvider(),
    initialNowElapsedMs: Long = 0L,
) {
    companion object {
        const val KEY_MOVEMENT_OCCURRENCE_ID = "movement_occurrence_id"
        const val KEY_MOVEMENT_TASK_ID = "movement_task_id"
        const val KEY_MOVEMENT_TASK_TITLE = "movement_task_title"
        const val KEY_MOVEMENT_ACCUMULATED_STEPS = "movement_accumulated_steps"
        const val KEY_MOVEMENT_TARGET_STEPS = "movement_target_steps"
        const val KEY_MOVEMENT_ACTIVITY_STATUS = "movement_activity_status"
        const val KEY_MOVEMENT_PROGRESS_STATUS = "movement_progress_status"
        const val KEY_MOVEMENT_STATUS = "movement_status"
        const val KEY_MOVEMENT_ACTIVE = "movement_monitoring_active"
        const val KEY_MOVEMENT_SENSOR_AVAILABLE = "movement_sensor_available"
        const val KEY_MOVEMENT_PENDING_COMPLETED_OCC = "movement_pending_completed_occ_id"
        const val KEY_MOVEMENT_PENDING_COMPLETED_SET = "movement_pending_completed_set"
        const val KEY_MOVEMENT_COMPLETED_SET = "movement_completed_set"
        const val KEY_MOVEMENT_OCCURRENCE_STATES = "movement_occurrence_states"
        const val KEY_BOOT_SESSION_ID = "movement_boot_session_id"
        const val KEY_BASELINE_RAW_STEPS = "movement_baseline_raw_steps"
        const val KEY_LAST_RAW_STEPS = "movement_last_raw_steps"
        const val KEY_LAST_RAW_ELAPSED_MS = "movement_last_raw_elapsed_ms"
        const val KEY_MOVEMENT_LEASE_UNTIL_MS = "movement_lease_expires_at"

        /** Upper bound preventing clock manipulation or corrupted deadlines from keeping leases alive. */
        const val MAX_LEASE_LOOKAHEAD_MS = 60_000L
        private const val UNSET_RAW = -1L
    }

    private val occurrenceMap = linkedMapOf<String, OccurrenceMovementProgress>()
    private val completedOccurrenceIds = linkedSetOf<String>()
    private val pendingCompletedOccurrenceIds = linkedSetOf<String>()

    var currentBootSessionId: String = bootSessionProvider.currentBootSessionId()
        private set
    var leaseExpiresAtElapsedMs: Long = 0L
        private set
    var sensorAvailable: Boolean = true
        private set
    var activityStatus: MovementActivityStatus = MovementActivityStatus.INACTIVE
        private set
    var taskProgressStatus: MovementTaskProgressStatus = MovementTaskProgressStatus.NOT_STARTED
        private set

    var baselineRawSteps: Long? = null
        private set
    var lastRawSteps: Long? = null
        private set
    private var lastRawStepElapsedMs: Long? = null

    val activeOccurrenceId: String?
        get() = selectPrimaryOccurrence()?.occurrenceId
    val activeTaskId: String?
        get() = selectPrimaryOccurrence()?.taskId
    val activeTaskTitle: String?
        get() = selectPrimaryOccurrence()?.taskTitle
    val targetSteps: Int
        get() = selectPrimaryOccurrence()?.targetSteps ?: 0
    val accumulatedSteps: Int
        get() = selectPrimaryOccurrence()?.accumulatedSteps ?: 0
    val pendingCompletedOccurrenceId: String?
        get() = pendingCompletedOccurrenceIds.firstOrNull()

    init {
        restoreFromStore(initialNowElapsedMs)
    }

    /**
     * Synchronizes the active movement occurrence set from scheduler/SQLite policy.
     * Supports multiple concurrent movement occurrences advancing independently.
     */
    fun syncActiveOccurrences(
        specs: List<MovementOccurrenceSpec>,
        sensorAvailable: Boolean = this.sensorAvailable,
        nowElapsedMs: Long,
        nowWallMs: Long = nowElapsedMs,
    ): MovementNativeSnapshot {
        ensureBootSessionConsistency(nowElapsedMs)
        this.sensorAvailable = sensorAvailable

        if (specs.isEmpty()) {
            return deactivate(nowElapsedMs, nowWallMs)
        }

        val activeIds = specs.map { it.occurrenceId }.toSet()
        occurrenceMap.keys.retainAll(activeIds)

        for (spec in specs) {
            val safeTarget = spec.targetSteps.coerceAtLeast(1)
            val existing = occurrenceMap[spec.occurrenceId]
            val alreadyCompleted = completedOccurrenceIds.contains(spec.occurrenceId) ||
                existing?.progressStatus == MovementTaskProgressStatus.COMPLETED

            if (existing != null) {
                val mergedSteps = maxOf(existing.accumulatedSteps, spec.initialAccumulatedSteps.coerceAtLeast(0))
                val updated = existing.copy(
                    taskId = spec.taskId ?: existing.taskId,
                    taskTitle = spec.taskTitle ?: existing.taskTitle,
                    targetSteps = safeTarget,
                    accumulatedSteps = mergedSteps,
                    restrictedApps = spec.restrictedApps,
                    enforceWithTime = spec.enforceWithTime,
                    minimumQualifyingDurationMinutes = spec.minimumQualifyingDurationMinutes,
                    allowEarlyCompletion = spec.allowEarlyCompletion,
                    scheduledEndWallMs = spec.scheduledEndWallMs,
                    progressStatus = if (alreadyCompleted) {
                        MovementTaskProgressStatus.COMPLETED
                    } else {
                        MovementTaskProgressStatus.IN_PROGRESS
                    },
                )
                occurrenceMap[spec.occurrenceId] = checkAndApplyCompletion(updated, nowElapsedMs, nowWallMs)
            } else {
                val initialSteps = spec.initialAccumulatedSteps.coerceAtLeast(0)
                val initialEntry = OccurrenceMovementProgress(
                    occurrenceId = spec.occurrenceId,
                    taskId = spec.taskId,
                    taskTitle = spec.taskTitle,
                    targetSteps = safeTarget,
                    accumulatedSteps = initialSteps,
                    progressStatus = if (alreadyCompleted) {
                        MovementTaskProgressStatus.COMPLETED
                    } else {
                        MovementTaskProgressStatus.IN_PROGRESS
                    },
                    restrictedApps = spec.restrictedApps,
                    enforceWithTime = spec.enforceWithTime,
                    minimumQualifyingDurationMinutes = spec.minimumQualifyingDurationMinutes,
                    allowEarlyCompletion = spec.allowEarlyCompletion,
                    startedElapsedMs = nowElapsedMs,
                    scheduledEndWallMs = spec.scheduledEndWallMs,
                )
                occurrenceMap[spec.occurrenceId] = checkAndApplyCompletion(initialEntry, nowElapsedMs, nowWallMs)
            }
        }

        if (occurrenceMap.values.none { it.progressStatus != MovementTaskProgressStatus.COMPLETED }) {
            leaseExpiresAtElapsedMs = 0L
            cadenceDetector.reset()
        }

        return evaluateTick(nowElapsedMs, nowWallMs)
    }

    /**
     * Single-occurrence convenience wrapper for activating one active session.
     */
    fun activateSession(
        occurrenceId: String,
        taskId: String?,
        taskTitle: String?,
        targetSteps: Int,
        initialAccumulatedSteps: Int = 0,
        sensorAvailable: Boolean = true,
        nowMs: Long,
        nowWallMs: Long = nowMs,
    ): MovementNativeSnapshot {
        val currentSteps = occurrenceMap[occurrenceId]?.accumulatedSteps ?: initialAccumulatedSteps
        return syncActiveOccurrences(
            specs = listOf(
                MovementOccurrenceSpec(
                    occurrenceId = occurrenceId,
                    taskId = taskId,
                    taskTitle = taskTitle,
                    targetSteps = targetSteps,
                    initialAccumulatedSteps = maxOf(currentSteps, initialAccumulatedSteps),
                ),
            ),
            sensorAvailable = sensorAvailable,
            nowElapsedMs = nowMs,
            nowWallMs = nowWallMs,
        )
    }

    /**
     * Stops active movement tracking when no active movement occurrences remain.
     */
    fun deactivate(nowMs: Long, nowWallMs: Long = nowMs): MovementNativeSnapshot {
        cadenceDetector.reset()
        occurrenceMap.clear()
        baselineRawSteps = null
        lastRawSteps = null
        lastRawStepElapsedMs = null
        leaseExpiresAtElapsedMs = 0L
        activityStatus = MovementActivityStatus.INACTIVE
        taskProgressStatus = MovementTaskProgressStatus.NOT_STARTED
        return persistAndBuild(nowMs, nowWallMs)
    }

    /**
     * Processes cumulative step readings from [android.hardware.Sensor.TYPE_STEP_COUNTER].
     *
     * Set [useForCadence] to false when an independent [android.hardware.Sensor.TYPE_STEP_DETECTOR]
     * stream is simultaneously driving cadence timestamps to avoid double-counting steps.
     */
    fun onRawStepCounterReading(
        rawSteps: Long,
        nowMs: Long,
        useForCadence: Boolean = true,
        nowWallMs: Long = nowMs,
    ): MovementNativeSnapshot {
        ensureBootSessionConsistency(nowMs)

        if (occurrenceMap.isEmpty()) {
            return evaluateTick(nowMs, nowWallMs)
        }
        if (rawSteps < 0L) {
            return markSensorUnavailable(nowMs, nowWallMs)
        }

        sensorAvailable = true
        val incompleteIds = occurrenceMap.values
            .filter { it.progressStatus != MovementTaskProgressStatus.COMPLETED }
            .map { it.occurrenceId }

        if (incompleteIds.isEmpty()) {
            baselineRawSteps = rawSteps
            lastRawSteps = rawSteps
            lastRawStepElapsedMs = nowMs
            return evaluateTick(nowMs, nowWallMs)
        }

        val baseline = baselineRawSteps
        val last = lastRawSteps
        if (baseline == null || last == null) {
            baselineRawSteps = rawSteps
            lastRawSteps = rawSteps
            lastRawStepElapsedMs = nowMs
            return evaluateTick(nowMs, nowWallMs)
        }

        // Handle hardware counter reset cleanly: preserve accumulated steps on all occurrences,
        // revoke open unlock lease immediately, and re-anchor sensor baseline.
        if (rawSteps < baseline || rawSteps < last) {
            baselineRawSteps = rawSteps
            lastRawSteps = rawSteps
            lastRawStepElapsedMs = nowMs
            leaseExpiresAtElapsedMs = 0L
            cadenceDetector.reset()
            return evaluateTick(nowMs, nowWallMs)
        }

        val rawDelta = rawSteps - last
        val deltaSteps = minOf(rawDelta, Int.MAX_VALUE.toLong()).toInt()
        val elapsedSinceLastMs = lastRawStepElapsedMs?.let { nowMs - it }

        if (deltaSteps > 0 && !cadenceDetector.isPlausibleStepDelta(deltaSteps, elapsedSinceLastMs)) {
            // Reject implausible counter jump without crediting unverified steps or unlocking apps.
            lastRawSteps = rawSteps
            lastRawStepElapsedMs = nowMs
            leaseExpiresAtElapsedMs = 0L
            cadenceDetector.reset()
            return evaluateTick(nowMs, nowWallMs)
        }

        lastRawSteps = rawSteps
        if (deltaSteps > 0) {
            lastRawStepElapsedMs = nowMs
            for (occId in incompleteIds) {
                val entry = occurrenceMap[occId] ?: continue
                val incremented = entry.copy(
                    accumulatedSteps = entry.accumulatedSteps + deltaSteps,
                )
                occurrenceMap[occId] = checkAndApplyCompletion(incremented, nowMs, nowWallMs)
            }
        }

        val stillIncomplete = occurrenceMap.values.any {
            it.progressStatus != MovementTaskProgressStatus.COMPLETED
        }

        if (!stillIncomplete) {
            leaseExpiresAtElapsedMs = 0L
            cadenceDetector.reset()
        } else if (useForCadence && deltaSteps > 0) {
            val cadence = cadenceDetector.onStepsObserved(deltaSteps, nowMs)
            if (cadence.isVerifiedMoving) {
                leaseExpiresAtElapsedMs = maxOf(leaseExpiresAtElapsedMs, nowMs + cadenceDetector.leaseDurationMs)
            }
        }

        return evaluateTick(nowMs, nowWallMs)
    }

    /**
     * Processes low-latency individual step pulses from [android.hardware.Sensor.TYPE_STEP_DETECTOR].
     * Advances cadence verification & lease extension only; step count authority remains TYPE_STEP_COUNTER.
     */
    fun onStepDetectorPulse(nowMs: Long, nowWallMs: Long = nowMs): MovementNativeSnapshot {
        ensureBootSessionConsistency(nowMs)
        val hasIncomplete = occurrenceMap.values.any { it.progressStatus != MovementTaskProgressStatus.COMPLETED }
        if (!hasIncomplete || !sensorAvailable) {
            return evaluateTick(nowMs, nowWallMs)
        }
        val cadence = cadenceDetector.onStepsObserved(1, nowMs)
        if (cadence.isVerifiedMoving) {
            leaseExpiresAtElapsedMs = maxOf(leaseExpiresAtElapsedMs, nowMs + cadenceDetector.leaseDurationMs)
        }
        return evaluateTick(nowMs, nowWallMs)
    }

    /**
     * Fails closed whenever sensor permissions or hardware sensors become unavailable.
     */
    fun markSensorUnavailable(nowMs: Long, nowWallMs: Long = nowMs): MovementNativeSnapshot {
        sensorAvailable = false
        leaseExpiresAtElapsedMs = 0L
        cadenceDetector.reset()
        activityStatus = if (occurrenceMap.isEmpty()) {
            MovementActivityStatus.INACTIVE
        } else {
            MovementActivityStatus.SENSOR_UNAVAILABLE
        }
        taskProgressStatus = selectPrimaryOccurrence()?.progressStatus ?: MovementTaskProgressStatus.NOT_STARTED
        return persistAndBuild(nowMs, nowWallMs)
    }

    /**
     * Clears pending completed notification flag after Flutter persists SQLite completion.
     */
    fun acknowledgeCompletedOccurrence(
        occurrenceId: String,
        nowMs: Long,
        nowWallMs: Long = nowMs,
    ) {
        if (pendingCompletedOccurrenceIds.remove(occurrenceId)) {
            persist(nowMs, nowWallMs)
        }
    }

    /**
     * Evaluates lease expiration, deferred time-combined completions, and current cadence state.
     * Called continuously by the 750ms monitor loop even when zero new sensor events arrive.
     */
    fun evaluateTick(nowMs: Long, nowWallMs: Long = nowMs): MovementNativeSnapshot {
        ensureBootSessionConsistency(nowMs)

        if (occurrenceMap.isEmpty()) {
            leaseExpiresAtElapsedMs = 0L
            activityStatus = MovementActivityStatus.INACTIVE
            taskProgressStatus = MovementTaskProgressStatus.NOT_STARTED
            return persistAndBuild(nowMs, nowWallMs)
        }

        // Re-check any occurrence that already hit targetSteps and may now satisfy time constraints.
        for ((occId, entry) in occurrenceMap.toList()) {
            if (entry.progressStatus != MovementTaskProgressStatus.COMPLETED) {
                occurrenceMap[occId] = checkAndApplyCompletion(entry, nowMs, nowWallMs)
            }
        }

        val hasIncomplete = occurrenceMap.values.any { it.progressStatus != MovementTaskProgressStatus.COMPLETED }
        if (!hasIncomplete) {
            leaseExpiresAtElapsedMs = 0L
            cadenceDetector.reset()
            activityStatus = if (!sensorAvailable) {
                MovementActivityStatus.SENSOR_UNAVAILABLE
            } else {
                MovementActivityStatus.STATIONARY
            }
            taskProgressStatus = MovementTaskProgressStatus.COMPLETED
            return persistAndBuild(nowMs, nowWallMs)
        }

        if (!sensorAvailable) {
            leaseExpiresAtElapsedMs = 0L
            activityStatus = MovementActivityStatus.SENSOR_UNAVAILABLE
            taskProgressStatus = MovementTaskProgressStatus.IN_PROGRESS
            return persistAndBuild(nowMs, nowWallMs)
        }

        if (leaseExpiresAtElapsedMs > 0L) {
            val remaining = leaseExpiresAtElapsedMs - nowMs
            if (remaining <= 0L || remaining > MAX_LEASE_LOOKAHEAD_MS) {
                leaseExpiresAtElapsedMs = 0L
            }
        }

        val unlockActive = isMovementUnlockActive(nowMs)
        val recentCount = cadenceDetector.recentStepCount(nowMs)
        activityStatus = when {
            unlockActive -> MovementActivityStatus.MOVING
            recentCount > 0 -> MovementActivityStatus.VERIFYING
            else -> MovementActivityStatus.STATIONARY
        }
        taskProgressStatus = selectPrimaryOccurrence()?.progressStatus ?: MovementTaskProgressStatus.IN_PROGRESS

        return persistAndBuild(nowMs, nowWallMs)
    }

    /**
     * Returns true ONLY when at least one active incomplete occurrence exists, sensors are healthy,
     * the boot session matches, and the monotonic unlock lease has not expired at [nowMs].
     */
    fun isMovementUnlockActive(nowMs: Long): Boolean {
        if (!sensorAvailable) return false
        if (bootSessionProvider.currentBootSessionId() != currentBootSessionId) return false
        val hasIncomplete = occurrenceMap.values.any { it.progressStatus != MovementTaskProgressStatus.COMPLETED }
        if (!hasIncomplete) return false
        val remaining = leaseExpiresAtElapsedMs - nowMs
        return leaseExpiresAtElapsedMs > 0L && remaining > 0L && remaining <= MAX_LEASE_LOOKAHEAD_MS
    }

    /**
     * Returns immutable view of completed occurrence IDs for enforcement exclusion.
     */
    fun getCompletedOccurrenceIds(): Set<String> = completedOccurrenceIds.toSet()

    /**
     * Returns all tracked occurrences currently known by the native manager.
     */
    fun getOccurrenceProgressList(): List<OccurrenceMovementProgress> = occurrenceMap.values.toList()

    fun snapshotAt(nowMs: Long, nowWallMs: Long = nowMs): MovementNativeSnapshot {
        val eval = cadenceDetector.evaluateAt(nowMs)
        val primary = selectPrimaryOccurrence()
        val remaining = if (isMovementUnlockActive(nowMs)) {
            maxOf(0L, leaseExpiresAtElapsedMs - nowMs)
        } else {
            0L
        }
        val effectiveLeaseWall = if (remaining > 0L) nowWallMs + remaining else 0L

        return MovementNativeSnapshot(
            occurrenceId = primary?.occurrenceId,
            taskId = primary?.taskId,
            taskTitle = primary?.taskTitle,
            accumulatedSteps = primary?.accumulatedSteps ?: 0,
            targetSteps = primary?.targetSteps ?: 0,
            activityStatus = activityStatus,
            taskProgressStatus = primary?.progressStatus ?: taskProgressStatus,
            isMoving = isMovementUnlockActive(nowMs),
            leaseRemainingMs = remaining,
            movementLeaseUntilElapsedMs = if (remaining > 0L) leaseExpiresAtElapsedMs else 0L,
            movementLeaseUntilWallMs = effectiveLeaseWall,
            sensorAvailable = sensorAvailable,
            bootSessionId = currentBootSessionId,
            recentStepsInWindow = eval.recentStepsInWindow,
            stepsNeededToVerify = eval.stepsNeededForVerification,
            pendingCompletedOccurrenceId = pendingCompletedOccurrenceIds.firstOrNull(),
            pendingCompletedOccurrenceIds = pendingCompletedOccurrenceIds.toSet(),
            completedOccurrenceIds = completedOccurrenceIds.toSet(),
            occurrences = occurrenceMap.values.toList(),
            updatedAtElapsedMs = nowMs,
            updatedAtWallMs = nowWallMs,
        )
    }

    private fun checkAndApplyCompletion(
        entry: OccurrenceMovementProgress,
        nowElapsedMs: Long,
        nowWallMs: Long,
    ): OccurrenceMovementProgress {
        if (entry.progressStatus == MovementTaskProgressStatus.COMPLETED) {
            return entry
        }
        if (entry.targetSteps <= 0 || entry.accumulatedSteps < entry.targetSteps) {
            return entry
        }

        val requiredDurationMs = entry.minimumQualifyingDurationMinutes.coerceAtLeast(0) * 60_000L
        val elapsedSinceStartMs = (nowElapsedMs - entry.startedElapsedMs).coerceAtLeast(0L)
        if (elapsedSinceStartMs < requiredDurationMs) {
            return entry
        }

        if (entry.enforceWithTime && !entry.allowEarlyCompletion && entry.scheduledEndWallMs > 0L) {
            if (nowWallMs < entry.scheduledEndWallMs) {
                return entry
            }
        }

        completedOccurrenceIds.add(entry.occurrenceId)
        pendingCompletedOccurrenceIds.add(entry.occurrenceId)
        return entry.copy(progressStatus = MovementTaskProgressStatus.COMPLETED)
    }

    private fun selectPrimaryOccurrence(): OccurrenceMovementProgress? {
        return occurrenceMap.values.firstOrNull { it.progressStatus != MovementTaskProgressStatus.COMPLETED }
            ?: occurrenceMap.values.firstOrNull()
    }

    private fun ensureBootSessionConsistency(nowElapsedMs: Long) {
        val observedBootId = bootSessionProvider.currentBootSessionId()
        if (observedBootId != currentBootSessionId) {
            // Boot transition detected at runtime: revoke lease & reset hardware baseline, preserve steps.
            currentBootSessionId = observedBootId
            baselineRawSteps = null
            lastRawSteps = null
            lastRawStepElapsedMs = null
            leaseExpiresAtElapsedMs = 0L
            cadenceDetector.reset()
        }
        if (nowElapsedMs < (lastRawStepElapsedMs ?: 0L)) {
            // Non-monotonic elapsed clock anomaly: fail closed.
            leaseExpiresAtElapsedMs = 0L
            cadenceDetector.reset()
        }
    }

    private fun restoreFromStore(initialNowElapsedMs: Long) {
        val currentStore = store ?: return
        val observedBootId = bootSessionProvider.currentBootSessionId()
        currentBootSessionId = observedBootId

        val storedBootId = currentStore.getString(KEY_BOOT_SESSION_ID)
        decodeStringSet(currentStore.getString(KEY_MOVEMENT_COMPLETED_SET)).let {
            completedOccurrenceIds.addAll(it)
        }
        decodeStringSet(currentStore.getString(KEY_MOVEMENT_PENDING_COMPLETED_SET)).let {
            pendingCompletedOccurrenceIds.addAll(it)
        }
        val legacyPending = currentStore.getString(KEY_MOVEMENT_PENDING_COMPLETED_OCC)
        if (!legacyPending.isNullOrBlank()) {
            pendingCompletedOccurrenceIds.add(legacyPending)
            completedOccurrenceIds.add(legacyPending)
        }

        val serializedStates = currentStore.getString(KEY_MOVEMENT_OCCURRENCE_STATES)
        if (!serializedStates.isNullOrBlank()) {
            decodeOccurrenceStates(serializedStates).forEach { entry ->
                occurrenceMap[entry.occurrenceId] = entry
                if (entry.progressStatus == MovementTaskProgressStatus.COMPLETED) {
                    completedOccurrenceIds.add(entry.occurrenceId)
                }
            }
        } else {
            val legacyOccId = currentStore.getString(KEY_MOVEMENT_OCCURRENCE_ID)
            if (!legacyOccId.isNullOrBlank()) {
                val savedSteps = currentStore.getInt(KEY_MOVEMENT_ACCUMULATED_STEPS, 0).coerceAtLeast(0)
                val savedTarget = currentStore.getInt(KEY_MOVEMENT_TARGET_STEPS, 0).coerceAtLeast(1)
                val isCompleted = completedOccurrenceIds.contains(legacyOccId) || savedSteps >= savedTarget
                occurrenceMap[legacyOccId] = OccurrenceMovementProgress(
                    occurrenceId = legacyOccId,
                    taskId = currentStore.getString(KEY_MOVEMENT_TASK_ID),
                    taskTitle = currentStore.getString(KEY_MOVEMENT_TASK_TITLE),
                    targetSteps = savedTarget,
                    accumulatedSteps = savedSteps,
                    progressStatus = if (isCompleted) {
                        MovementTaskProgressStatus.COMPLETED
                    } else {
                        MovementTaskProgressStatus.IN_PROGRESS
                    },
                    restrictedApps = emptySet(),
                    startedElapsedMs = initialNowElapsedMs,
                )
            }
        }

        sensorAvailable = currentStore.getBoolean(KEY_MOVEMENT_SENSOR_AVAILABLE, true)

        if (!storedBootId.isNullOrBlank() && storedBootId == observedBootId) {
            // Same boot restart: restore monotonic raw baseline & evaluate lease strictly against monotonic clock.
            val storedBaseline = currentStore.getLong(KEY_BASELINE_RAW_STEPS, UNSET_RAW)
            val storedLast = currentStore.getLong(KEY_LAST_RAW_STEPS, UNSET_RAW)
            val storedLastElapsed = currentStore.getLong(KEY_LAST_RAW_ELAPSED_MS, UNSET_RAW)
            baselineRawSteps = if (storedBaseline >= 0L) storedBaseline else null
            lastRawSteps = if (storedLast >= 0L) storedLast else null
            lastRawStepElapsedMs = if (storedLastElapsed > 0L) storedLastElapsed else null

            val savedLeaseUntil = currentStore.getLong(KEY_MOVEMENT_LEASE_UNTIL_MS, 0L)
            val hasIncomplete = occurrenceMap.values.any { it.progressStatus != MovementTaskProgressStatus.COMPLETED }
            val leaseRemaining = savedLeaseUntil - initialNowElapsedMs
            leaseExpiresAtElapsedMs = if (
                initialNowElapsedMs > 0L &&
                sensorAvailable &&
                hasIncomplete &&
                savedLeaseUntil > 0L &&
                leaseRemaining > 0L &&
                leaseRemaining <= MAX_LEASE_LOOKAHEAD_MS
            ) {
                savedLeaseUntil
            } else {
                0L
            }
        } else {
            // Device rebooted (or legacy pre-bootSession state): revoke lease & reset hardware baseline.
            baselineRawSteps = null
            lastRawSteps = null
            lastRawStepElapsedMs = null
            leaseExpiresAtElapsedMs = 0L
        }

        val hasIncomplete = occurrenceMap.values.any { it.progressStatus != MovementTaskProgressStatus.COMPLETED }
        activityStatus = when {
            occurrenceMap.isEmpty() -> MovementActivityStatus.INACTIVE
            !sensorAvailable -> MovementActivityStatus.SENSOR_UNAVAILABLE
            leaseExpiresAtElapsedMs > 0L && hasIncomplete -> MovementActivityStatus.MOVING
            else -> MovementActivityStatus.STATIONARY
        }
        taskProgressStatus = selectPrimaryOccurrence()?.progressStatus ?: MovementTaskProgressStatus.NOT_STARTED

        persist(initialNowElapsedMs, initialNowElapsedMs)
    }

    private fun persistAndBuild(nowElapsedMs: Long, nowWallMs: Long): MovementNativeSnapshot {
        persist(nowElapsedMs, nowWallMs)
        return snapshotAt(nowElapsedMs, nowWallMs)
    }

    private fun persist(nowElapsedMs: Long, nowWallMs: Long) {
        val currentStore = store ?: return
        val primary = selectPrimaryOccurrence()
        val hasActive = occurrenceMap.isNotEmpty()
        val leaseValid = isMovementUnlockActive(nowElapsedMs)
        currentStore.writeBatch(
            strings = mapOf(
                KEY_MOVEMENT_OCCURRENCE_ID to primary?.occurrenceId,
                KEY_MOVEMENT_TASK_ID to primary?.taskId,
                KEY_MOVEMENT_TASK_TITLE to primary?.taskTitle,
                KEY_MOVEMENT_ACTIVITY_STATUS to activityStatus.wireName,
                KEY_MOVEMENT_PROGRESS_STATUS to (primary?.progressStatus ?: taskProgressStatus).wireName,
                KEY_MOVEMENT_STATUS to activityStatus.wireName,
                KEY_MOVEMENT_PENDING_COMPLETED_OCC to pendingCompletedOccurrenceIds.firstOrNull(),
                KEY_MOVEMENT_PENDING_COMPLETED_SET to encodeStringSet(pendingCompletedOccurrenceIds),
                KEY_MOVEMENT_COMPLETED_SET to encodeStringSet(completedOccurrenceIds),
                KEY_MOVEMENT_OCCURRENCE_STATES to encodeOccurrenceStates(occurrenceMap.values),
                KEY_BOOT_SESSION_ID to currentBootSessionId,
            ),
            ints = mapOf(
                KEY_MOVEMENT_ACCUMULATED_STEPS to (primary?.accumulatedSteps ?: 0),
                KEY_MOVEMENT_TARGET_STEPS to (primary?.targetSteps ?: 0),
            ),
            longs = mapOf(
                KEY_MOVEMENT_LEASE_UNTIL_MS to if (leaseValid) leaseExpiresAtElapsedMs else 0L,
                KEY_BASELINE_RAW_STEPS to (baselineRawSteps ?: UNSET_RAW),
                KEY_LAST_RAW_STEPS to (lastRawSteps ?: UNSET_RAW),
                KEY_LAST_RAW_ELAPSED_MS to (lastRawStepElapsedMs ?: UNSET_RAW),
            ),
            booleans = mapOf(
                KEY_MOVEMENT_ACTIVE to hasActive,
                KEY_MOVEMENT_SENSOR_AVAILABLE to sensorAvailable,
            ),
        )
    }

    private fun encodeField(raw: String): String =
        raw.replace("%", "%25")
            .replace("\t", "%09")
            .replace("\n", "%0A")
            .replace(",", "%2C")

    private fun decodeField(encoded: String): String =
        encoded.replace("%2C", ",")
            .replace("%0A", "\n")
            .replace("%09", "\t")
            .replace("%25", "%")

    private fun encodeStringSet(values: Collection<String>): String =
        values.joinToString(",") { encodeField(it) }

    private fun decodeStringSet(raw: String?): Set<String> {
        if (raw.isNullOrBlank()) return emptySet()
        return raw.split(",")
            .map { decodeField(it).trim() }
            .filter { it.isNotEmpty() }
            .toSet()
    }

    private fun encodeOccurrenceStates(entries: Collection<OccurrenceMovementProgress>): String {
        return entries.joinToString("\n") { e ->
            listOf(
                encodeField(e.occurrenceId),
                encodeField(e.taskId ?: ""),
                encodeField(e.taskTitle ?: ""),
                e.targetSteps.toString(),
                e.accumulatedSteps.toString(),
                e.progressStatus.wireName,
                encodeStringSet(e.restrictedApps),
                e.enforceWithTime.toString(),
                e.minimumQualifyingDurationMinutes.toString(),
                e.allowEarlyCompletion.toString(),
                e.startedElapsedMs.toString(),
                e.scheduledEndWallMs.toString(),
            ).joinToString("\t")
        }
    }

    private fun decodeOccurrenceStates(raw: String): List<OccurrenceMovementProgress> {
        if (raw.isBlank()) return emptyList()
        return raw.lineSequence()
            .filter { it.isNotBlank() }
            .mapNotNull { line ->
                val parts = line.split("\t")
                if (parts.size < 6) return@mapNotNull null
                val occId = decodeField(parts[0])
                if (occId.isBlank()) return@mapNotNull null
                OccurrenceMovementProgress(
                    occurrenceId = occId,
                    taskId = decodeField(parts[1]).ifBlank { null },
                    taskTitle = decodeField(parts[2]).ifBlank { null },
                    targetSteps = parts[3].toIntOrNull()?.coerceAtLeast(1) ?: 2000,
                    accumulatedSteps = parts[4].toIntOrNull()?.coerceAtLeast(0) ?: 0,
                    progressStatus = MovementTaskProgressStatus.fromWireName(parts[5]),
                    restrictedApps = if (parts.size > 6) decodeStringSet(parts[6]) else emptySet(),
                    enforceWithTime = parts.getOrNull(7)?.toBooleanStrictOrNull() ?: false,
                    minimumQualifyingDurationMinutes = parts.getOrNull(8)?.toIntOrNull() ?: 0,
                    allowEarlyCompletion = parts.getOrNull(9)?.toBooleanStrictOrNull() ?: true,
                    startedElapsedMs = parts.getOrNull(10)?.toLongOrNull() ?: 0L,
                    scheduledEndWallMs = parts.getOrNull(11)?.toLongOrNull() ?: 0L,
                )
            }
            .toList()
    }
}
