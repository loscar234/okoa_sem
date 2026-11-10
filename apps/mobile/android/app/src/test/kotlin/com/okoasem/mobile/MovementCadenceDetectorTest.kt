package com.okoasem.mobile

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class MovementCadenceDetectorTest {

    @Test
    fun `fewer than 12 steps stay unverified so single shake does not unlock`() {
        val detector = MovementCadenceDetector()
        var now = 1_000_000L

        val singleStep = detector.onStepsObserved(1, now)
        assertFalse(singleStep.isVerifiedMoving)
        assertFalse(singleStep.rejectedAsSpike)
        assertEquals(1, singleStep.recentStepsInWindow)
        assertEquals(11, singleStep.stepsNeededForVerification)

        repeat(10) {
            now += 1_000L
            val res = detector.onStepsObserved(1, now)
            assertFalse(res.isVerifiedMoving)
        }
        assertEquals(11, detector.recentStepCount(now))
    }

    @Test
    fun `reaching 12 steps within 15 second window verifies movement`() {
        val detector = MovementCadenceDetector()
        var now = 1_000_000L

        repeat(11) {
            detector.onStepsObserved(1, now)
            now += 800L
        }
        val twelfth = detector.onStepsObserved(1, now)

        assertTrue(twelfth.isVerifiedMoving)
        assertFalse(twelfth.rejectedAsSpike)
        assertEquals(12, twelfth.recentStepsInWindow)
        assertEquals(0, twelfth.stepsNeededForVerification)
    }

    @Test
    fun `steps outside 15 second sliding window prune properly`() {
        val detector = MovementCadenceDetector()
        var now = 1_000_000L

        detector.onStepsObserved(6, now)

        now += 16_000L
        val eval = detector.onStepsObserved(6, now)

        assertFalse(eval.isVerifiedMoving)
        assertEquals(6, eval.recentStepsInWindow)
        assertEquals(6, eval.stepsNeededForVerification)
    }

    @Test
    fun `burst step count is clamped so initial event obeys maxStepsPerBurstEvent`() {
        val detector = MovementCadenceDetector(
            minimumQualifyingSteps = 12,
            maxStepsPerBurstEvent = 8,
        )
        val now = 2_000_000L

        val res = detector.onStepsObserved(100, now)
        assertFalse(res.isVerifiedMoving)
        assertFalse(res.rejectedAsSpike)
        assertEquals(8, res.recentStepsInWindow)
    }

    @Test
    fun `implausible instantaneous step-rate spike is rejected and does not verify movement`() {
        val detector = MovementCadenceDetector()
        var now = 3_000_000L

        // Establish valid initial step
        val first = detector.onStepsObserved(1, now)
        assertFalse(first.isVerifiedMoving)

        // Implausible +60 step jump 500ms later (~120 steps/sec) -> rejected!
        now += 500L
        val spike = detector.onStepsObserved(60, now)
        assertTrue(spike.rejectedAsSpike)
        assertEquals(0, spike.acceptedSteps)
        assertFalse(spike.isVerifiedMoving)
        assertEquals(1, spike.recentStepsInWindow)
    }

    @Test
    fun `legitimate delayed batch over several seconds is accepted and verifies movement`() {
        val detector = MovementCadenceDetector()
        var now = 4_000_000L

        // Baseline initial step at t=0
        detector.onStepsObserved(1, now)

        // 5 seconds later, Doze batch delivers 12 steps (~2.4 steps/sec) -> plausible & verified!
        now += 5_000L
        val batch = detector.onStepsObserved(12, now)
        assertFalse(batch.rejectedAsSpike)
        assertEquals(12, batch.acceptedSteps)
        assertTrue(batch.isVerifiedMoving)
        assertEquals(13, batch.recentStepsInWindow)
    }

    @Test
    fun `non-monotonic timestamp clears cadence window fail-closed`() {
        val detector = MovementCadenceDetector()
        val now = 5_000_000L

        repeat(8) { idx ->
            detector.onStepsObserved(1, now + idx * 500L)
        }
        assertEquals(8, detector.recentStepCount(now + 3_500L))

        // Timestamp moves backwards -> window clears cleanly
        val rolledBack = detector.evaluateAt(now)
        assertEquals(0, rolledBack.recentStepsInWindow)
        assertFalse(rolledBack.isVerifiedMoving)
    }
}
