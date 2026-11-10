package com.okoasem.mobile

import kotlin.math.ceil

/**
 * Result produced when evaluating recent walking cadence against anti-shake
 * and spike-rejection thresholds.
 */
data class CadenceEvaluation(
    val recentStepsInWindow: Int,
    val isVerifiedMoving: Boolean,
    val stepsNeededForVerification: Int,
    val acceptedSteps: Int = 0,
    val rejectedAsSpike: Boolean = false,
)

/**
 * Pure Kotlin sliding-window cadence verifier distinguishing sustained genuine
 * walking from isolated shakes, pocket bumps, delayed counter batches, and
 * implausible step-rate spikes.
 *
 * Expects monotonic elapsed timestamps (e.g., `SystemClock.elapsedRealtime()`)
 * so wall-clock adjustments cannot keep a verification window open artificially.
 */
class MovementCadenceDetector(
    val minimumQualifyingSteps: Int = DEFAULT_MINIMUM_QUALIFYING_STEPS,
    val verificationWindowMs: Long = DEFAULT_VERIFICATION_WINDOW_MS,
    val leaseDurationMs: Long = DEFAULT_LEASE_DURATION_MS,
    val maxStepsPerBurstEvent: Int = DEFAULT_MAX_STEPS_PER_BURST_EVENT,
    val maxPlausibleStepsPerSecond: Double = DEFAULT_MAX_PLAUSIBLE_STEPS_PER_SECOND,
    val burstToleranceSteps: Int = DEFAULT_BURST_TOLERANCE_STEPS,
    val maxAbsoluteJumpPerEvent: Int = DEFAULT_MAX_ABSOLUTE_JUMP_PER_EVENT,
) {
    companion object {
        const val DEFAULT_MINIMUM_QUALIFYING_STEPS = 12
        const val DEFAULT_VERIFICATION_WINDOW_MS = 15_000L
        const val DEFAULT_LEASE_DURATION_MS = 20_000L
        const val DEFAULT_MAX_STEPS_PER_BURST_EVENT = 25
        const val DEFAULT_MAX_PLAUSIBLE_STEPS_PER_SECOND = 6.0
        const val DEFAULT_BURST_TOLERANCE_STEPS = 4
        const val DEFAULT_MAX_ABSOLUTE_JUMP_PER_EVENT = 250
        private const val MIN_RATE_WINDOW_MS = 500L
        private const val NOMINAL_BATCH_STEP_INTERVAL_MS = 500L
    }

    init {
        require(minimumQualifyingSteps > 0) { "minimumQualifyingSteps must be positive" }
        require(verificationWindowMs > 0L) { "verificationWindowMs must be positive" }
        require(leaseDurationMs > 0L) { "leaseDurationMs must be positive" }
        require(maxStepsPerBurstEvent > 0) { "maxStepsPerBurstEvent must be positive" }
        require(maxPlausibleStepsPerSecond > 0.0) { "maxPlausibleStepsPerSecond must be positive" }
        require(burstToleranceSteps >= 0) { "burstToleranceSteps cannot be negative" }
        require(maxAbsoluteJumpPerEvent > 0) { "maxAbsoluteJumpPerEvent must be positive" }
    }

    private val stepTimestampsMs = ArrayDeque<Long>()
    private var lastEventElapsedMs: Long? = null

    /**
     * Checks whether a reported step increment is biomechanically plausible given
     * [elapsedSinceLastEventMs] (supporting legitimate delayed Doze batches while
     * rejecting sudden counter jumps).
     */
    fun isPlausibleStepDelta(stepCount: Int, elapsedSinceLastEventMs: Long?): Boolean {
        if (stepCount <= 0) return false
        if (stepCount > maxAbsoluteJumpPerEvent) return false
        if (elapsedSinceLastEventMs == null) return true
        if (elapsedSinceLastEventMs < 0L) return false

        val effectiveSeconds = maxOf(elapsedSinceLastEventMs, MIN_RATE_WINDOW_MS) / 1000.0
        val maxPlausible = ceil(effectiveSeconds * maxPlausibleStepsPerSecond).toInt() + burstToleranceSteps
        return stepCount <= maxPlausible
    }

    /**
     * Records [stepCount] observed at monotonic [nowMs] and returns whether cadence
     * currently qualifies as genuine sustained walking.
     */
    fun onStepsObserved(stepCount: Int, nowMs: Long): CadenceEvaluation {
        pruneOldTimestamps(nowMs)

        if (stepCount <= 0) {
            return evaluateAt(nowMs)
        }

        val priorEventMs = lastEventElapsedMs
        val elapsedSincePriorMs = priorEventMs?.let { nowMs - it }
        if (!isPlausibleStepDelta(stepCount, elapsedSincePriorMs)) {
            lastEventElapsedMs = nowMs
            val currentCount = stepTimestampsMs.size
            val verified = currentCount >= minimumQualifyingSteps
            return CadenceEvaluation(
                recentStepsInWindow = currentCount,
                isVerifiedMoving = verified,
                stepsNeededForVerification = if (verified) 0 else (minimumQualifyingSteps - currentCount),
                acceptedSteps = 0,
                rejectedAsSpike = true,
            )
        }

        // Clamp single-callback bursts so delayed sensor batches cannot bypass cadence checks.
        val acceptedCount = minOf(stepCount, maxStepsPerBurstEvent)
        val spacingMs = if (elapsedSincePriorMs != null && acceptedCount > 1) {
            minOf(NOMINAL_BATCH_STEP_INTERVAL_MS, maxOf(1L, elapsedSincePriorMs / acceptedCount))
        } else {
            0L
        }
        val windowCutoff = nowMs - verificationWindowMs

        for (i in 0 until acceptedCount) {
            val offsetFromNow = (acceptedCount - 1 - i) * spacingMs
            val stepTs = nowMs - offsetFromNow
            if (stepTs > windowCutoff) {
                stepTimestampsMs.addLast(stepTs)
            }
        }
        lastEventElapsedMs = nowMs

        val count = stepTimestampsMs.size
        val verified = count >= minimumQualifyingSteps
        return CadenceEvaluation(
            recentStepsInWindow = count,
            isVerifiedMoving = verified,
            stepsNeededForVerification = if (verified) 0 else (minimumQualifyingSteps - count),
            acceptedSteps = acceptedCount,
            rejectedAsSpike = false,
        )
    }

    /**
     * Returns the current step count still inside the active verification window at [nowMs].
     */
    fun recentStepCount(nowMs: Long): Int {
        pruneOldTimestamps(nowMs)
        return stepTimestampsMs.size
    }

    /**
     * Evaluates current cadence status without recording new steps.
     */
    fun evaluateAt(nowMs: Long): CadenceEvaluation {
        pruneOldTimestamps(nowMs)
        val count = stepTimestampsMs.size
        val verified = count >= minimumQualifyingSteps
        return CadenceEvaluation(
            recentStepsInWindow = count,
            isVerifiedMoving = verified,
            stepsNeededForVerification = if (verified) 0 else (minimumQualifyingSteps - count),
        )
    }

    /**
     * Clears accumulated cadence history (e.g., on task completion, counter reset, or reboot).
     */
    fun reset() {
        stepTimestampsMs.clear()
        lastEventElapsedMs = null
    }

    private fun pruneOldTimestamps(nowMs: Long) {
        if (stepTimestampsMs.isNotEmpty() && stepTimestampsMs.last() > nowMs) {
            // Non-monotonic timestamp anomaly -> clear sliding window to fail closed.
            stepTimestampsMs.clear()
            lastEventElapsedMs = null
            return
        }
        val cutoff = nowMs - verificationWindowMs
        while (stepTimestampsMs.isNotEmpty() && stepTimestampsMs.first() <= cutoff) {
            stepTimestampsMs.removeFirst()
        }
    }
}
