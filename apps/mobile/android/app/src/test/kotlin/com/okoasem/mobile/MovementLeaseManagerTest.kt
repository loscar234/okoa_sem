package com.okoasem.mobile

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

private class InMemoryMovementStore : MovementNativeStateStore {
    val strings = mutableMapOf<String, String?>()
    val ints = mutableMapOf<String, Int>()
    val longs = mutableMapOf<String, Long>()
    val booleans = mutableMapOf<String, Boolean>()

    override fun getString(key: String): String? = strings[key]
    override fun getInt(key: String, defaultValue: Int): Int = ints[key] ?: defaultValue
    override fun getLong(key: String, defaultValue: Long): Long = longs[key] ?: defaultValue
    override fun getBoolean(key: String, defaultValue: Boolean): Boolean = booleans[key] ?: defaultValue

    override fun writeBatch(
        strings: Map<String, String?>,
        ints: Map<String, Int>,
        longs: Map<String, Long>,
        booleans: Map<String, Boolean>,
    ) {
        strings.forEach { (k, v) -> if (v == null) this.strings.remove(k) else this.strings[k] = v }
        this.ints.putAll(ints)
        this.longs.putAll(longs)
        this.booleans.putAll(booleans)
    }
}

class MovementLeaseManagerTest {

    @Test
    fun `lease remains inactive until 12 steps verify and expires naturally after 20s stationary`() {
        val store = InMemoryMovementStore()
        val boot = FixedBootSessionProvider("boot-1")
        val manager = MovementLeaseManager(store = store, bootSessionProvider = boot)
        var now = 10_000_000L

        var snap = manager.activateSession(
            occurrenceId = "occ-1",
            taskId = "task-1",
            taskTitle = "Walk & Study",
            targetSteps = 3000,
            nowMs = now,
        )
        assertEquals(MovementActivityStatus.STATIONARY, snap.activityStatus)
        assertEquals(MovementTaskProgressStatus.IN_PROGRESS, snap.taskProgressStatus)
        assertFalse(manager.isMovementUnlockActive(now))

        // First raw baseline reading -> 0 session steps, still stationary
        snap = manager.onRawStepCounterReading(5000L, now)
        assertEquals(0, snap.accumulatedSteps)
        assertEquals(MovementActivityStatus.STATIONARY, snap.activityStatus)
        assertFalse(manager.isMovementUnlockActive(now))

        // Take 5 steps -> verifying, NOT moving yet
        now += 2_000L
        snap = manager.onRawStepCounterReading(5005L, now)
        assertEquals(5, snap.accumulatedSteps)
        assertEquals(MovementActivityStatus.VERIFYING, snap.activityStatus)
        assertEquals(MovementTaskProgressStatus.IN_PROGRESS, snap.taskProgressStatus)
        assertFalse(manager.isMovementUnlockActive(now))

        // Take 7 more steps (total 12 within 4s) -> moving + 20s monotonic lease granted
        now += 2_000L
        snap = manager.onRawStepCounterReading(5012L, now)
        assertEquals(12, snap.accumulatedSteps)
        assertEquals(MovementActivityStatus.MOVING, snap.activityStatus)
        assertTrue(manager.isMovementUnlockActive(now))
        assertEquals(20_000L, snap.leaseRemainingMs)
        assertEquals(now + 20_000L, snap.movementLeaseUntilElapsedMs)

        // Continue walking 10s later -> extends lease another 20s
        now += 10_000L
        snap = manager.onRawStepCounterReading(5025L, now)
        assertTrue(manager.isMovementUnlockActive(now))
        assertEquals(now + 20_000L, snap.movementLeaseUntilElapsedMs)

        // Stop walking and let 20s elapse -> lease expires automatically -> STATIONARY
        now += 20_000L
        snap = manager.evaluateTick(now)
        assertFalse(manager.isMovementUnlockActive(now))
        assertEquals(MovementActivityStatus.STATIONARY, snap.activityStatus)
        assertEquals(0L, snap.leaseRemainingMs)
    }

    @Test
    fun `device reboot revokes lease and resets sensor baseline while preserving checkpointed steps`() {
        val store = InMemoryMovementStore()
        val boot = FixedBootSessionProvider("boot-1")
        var now = 1_000_000L

        val initialManager = MovementLeaseManager(
            store = store,
            bootSessionProvider = boot,
            initialNowElapsedMs = now,
        )
        initialManager.activateSession(
            occurrenceId = "occ-reboot",
            taskId = "task-reboot",
            taskTitle = "Reboot Safe Walk",
            targetSteps = 1000,
            nowMs = now,
        )
        initialManager.onRawStepCounterReading(5000L, now)
        now += 4_000L
        val verifiedSnap = initialManager.onRawStepCounterReading(5014L, now)
        assertEquals(MovementActivityStatus.MOVING, verifiedSnap.activityStatus)
        assertEquals(14, verifiedSnap.accumulatedSteps)
        assertTrue(initialManager.isMovementUnlockActive(now))

        // Simulate device reboot: new boot session ID and elapsedRealtime resets to ~10_000ms
        boot.bootSessionId = "boot-2"
        val rebootElapsedNow = 10_000L
        val rebootedManager = MovementLeaseManager(
            store = store,
            bootSessionProvider = boot,
            initialNowElapsedMs = rebootElapsedNow,
        )

        // Lease MUST be revoked (fail closed) and raw baseline invalidated while steps remain at 14!
        assertFalse(rebootedManager.isMovementUnlockActive(rebootElapsedNow))
        assertEquals(14, rebootedManager.accumulatedSteps)
        assertNull(rebootedManager.baselineRawSteps)
        assertEquals(MovementActivityStatus.STATIONARY, rebootedManager.activityStatus)

        // New post-reboot hardware counter starts at 0 -> anchors cleanly without dropping prior 14 steps!
        var postRebootSnap = rebootedManager.onRawStepCounterReading(5L, rebootElapsedNow + 1_000L)
        assertEquals(14, postRebootSnap.accumulatedSteps)
        assertFalse(rebootedManager.isMovementUnlockActive(rebootElapsedNow + 1_000L))

        postRebootSnap = rebootedManager.onRawStepCounterReading(19L, rebootElapsedNow + 6_000L)
        assertEquals(28, postRebootSnap.accumulatedSteps)
        assertEquals(MovementActivityStatus.MOVING, postRebootSnap.activityStatus)
    }

    @Test
    fun `same boot restart recovers baseline and only unexpired valid lease while rejecting expired lease`() {
        val store = InMemoryMovementStore()
        val boot = FixedBootSessionProvider("boot-same")
        var now = 2_000_000L

        val first = MovementLeaseManager(store = store, bootSessionProvider = boot, initialNowElapsedMs = now)
        first.activateSession("occ-same", "task-1", "Same Boot Walk", 1000, nowMs = now)
        first.onRawStepCounterReading(8000L, now)
        now += 3_000L
        first.onRawStepCounterReading(8015L, now)
        assertEquals(now + 20_000L, first.leaseExpiresAtElapsedMs)

        // Process dies & restarts 5s later within the SAME boot -> valid baseline & 15s remaining lease preserved
        val restartSameBootNow = now + 5_000L
        val recovered = MovementLeaseManager(
            store = store,
            bootSessionProvider = boot,
            initialNowElapsedMs = restartSameBootNow,
        )
        assertTrue(recovered.isMovementUnlockActive(restartSameBootNow))
        assertEquals(8000L, recovered.baselineRawSteps)
        assertEquals(15, recovered.accumulatedSteps)
        assertEquals(15_000L, recovered.snapshotAt(restartSameBootNow).leaseRemainingMs)

        // If service restarts AFTER lease expired (> 20s later) -> fail closed!
        val expiredRestartNow = now + 25_000L
        val recoveredExpired = MovementLeaseManager(
            store = store,
            bootSessionProvider = boot,
            initialNowElapsedMs = expiredRestartNow,
        )
        assertFalse(recoveredExpired.isMovementUnlockActive(expiredRestartNow))
        assertEquals(MovementActivityStatus.STATIONARY, recoveredExpired.activityStatus)
        assertEquals(0L, recoveredExpired.leaseExpiresAtElapsedMs)
    }

    @Test
    fun `concurrent multiple movement occurrences progress and complete independently`() {
        val store = InMemoryMovementStore()
        val boot = FixedBootSessionProvider("boot-1")
        val manager = MovementLeaseManager(store = store, bootSessionProvider = boot)
        var now = 10_000_000L

        val specShort = MovementOccurrenceSpec(
            occurrenceId = "occ-short",
            taskId = "task-short",
            taskTitle = "Short Walk",
            targetSteps = 50,
            restrictedApps = setOf("com.youtube.android"),
        )
        val specLong = MovementOccurrenceSpec(
            occurrenceId = "occ-long",
            taskId = "task-long",
            taskTitle = "Long Walk",
            targetSteps = 120,
            restrictedApps = setOf("com.tiktok"),
        )

        var snap = manager.syncActiveOccurrences(listOf(specShort, specLong), nowElapsedMs = now)
        assertEquals(2, snap.occurrences.size)

        // Establish baseline
        manager.onRawStepCounterReading(1000L, now)

        // Walk 20 steps over 5s -> both gain 20 steps & unlock lease is active
        now += 5_000L
        snap = manager.onRawStepCounterReading(1020L, now)
        assertEquals(MovementActivityStatus.MOVING, snap.activityStatus)
        assertTrue(snap.completedOccurrenceIds.isEmpty())

        // Walk 35 more steps over 10s (total 55): occ-short (>= 50) completes; occ-long stays IN_PROGRESS at 55/120!
        now += 10_000L
        snap = manager.onRawStepCounterReading(1055L, now)
        assertEquals(setOf("occ-short"), snap.completedOccurrenceIds)
        assertEquals(setOf("occ-short"), snap.pendingCompletedOccurrenceIds)
        assertEquals("occ-short", snap.pendingCompletedOccurrenceId)

        val shortState = snap.occurrences.first { it.occurrenceId == "occ-short" }
        val longState = snap.occurrences.first { it.occurrenceId == "occ-long" }
        assertEquals(MovementTaskProgressStatus.COMPLETED, shortState.progressStatus)
        assertEquals(55, shortState.accumulatedSteps)
        assertEquals(MovementTaskProgressStatus.IN_PROGRESS, longState.progressStatus)
        assertEquals(55, longState.accumulatedSteps)

        // Because occ-long is still incomplete and user is walking, activity stays MOVING
        assertEquals(MovementActivityStatus.MOVING, snap.activityStatus)

        // Acknowledge occ-short completion cleanly without disturbing occ-long
        manager.acknowledgeCompletedOccurrence("occ-short", now)
        assertFalse(manager.snapshotAt(now).pendingCompletedOccurrenceIds.contains("occ-short"))
        assertTrue(manager.getCompletedOccurrenceIds().contains("occ-short"))

        // Complete occ-long (+70 steps over 15s -> 125 >= 120) -> NOW all completed -> activity becomes STATIONARY & lease clears!
        now += 15_000L
        snap = manager.onRawStepCounterReading(1125L, now)
        assertEquals(setOf("occ-short", "occ-long"), snap.completedOccurrenceIds)
        assertEquals(MovementTaskProgressStatus.COMPLETED, snap.taskProgressStatus)
        assertEquals(MovementActivityStatus.STATIONARY, snap.activityStatus)
        assertFalse(manager.isMovementUnlockActive(now))
    }

    @Test
    fun `time combined movement task respects minimumQualifyingDuration and allowEarlyCompletion=false`() {
        val manager = MovementLeaseManager()
        var nowElapsed = 100_000L
        var nowWall = 1_700_000_000_000L
        val endWall = nowWall + 10 * 60_000L

        val spec = MovementOccurrenceSpec(
            occurrenceId = "occ-timed",
            taskId = "task-timed",
            taskTitle = "10 Min Timed Walk",
            targetSteps = 40,
            enforceWithTime = true,
            minimumQualifyingDurationMinutes = 5,
            allowEarlyCompletion = false,
            scheduledStartWallMs = nowWall,
            scheduledEndWallMs = endWall,
        )

        manager.syncActiveOccurrences(listOf(spec), nowElapsedMs = nowElapsed, nowWallMs = nowWall)
        manager.onRawStepCounterReading(1000L, nowElapsed, nowWallMs = nowWall)

        // Walk 50 steps in 20 seconds -> target steps exceeded, but 5 min duration & 10 min schedule NOT yet elapsed!
        nowElapsed += 20_000L
        nowWall += 20_000L
        var snap = manager.onRawStepCounterReading(1050L, nowElapsed, nowWallMs = nowWall)
        assertEquals(50, snap.accumulatedSteps)
        assertEquals(MovementTaskProgressStatus.IN_PROGRESS, snap.taskProgressStatus)
        assertTrue(snap.completedOccurrenceIds.isEmpty())

        // Advance past 5 min duration, still before 10 min endWall with allowEarlyCompletion=false -> STILL IN_PROGRESS!
        nowElapsed += 6 * 60_000L
        nowWall += 6 * 60_000L
        snap = manager.evaluateTick(nowElapsed, nowWall)
        assertEquals(MovementTaskProgressStatus.IN_PROGRESS, snap.taskProgressStatus)

        // Advance to endWall -> completes!
        nowElapsed += 4 * 60_000L
        nowWall = endWall
        snap = manager.evaluateTick(nowElapsed, nowWall)
        assertEquals(MovementTaskProgressStatus.COMPLETED, snap.taskProgressStatus)
        assertEquals(setOf("occ-timed"), snap.completedOccurrenceIds)
    }

    @Test
    fun `sensor failure and implausible counter spike fail closed and drop invalid lease`() {
        val manager = MovementLeaseManager()
        var now = 1_000_000L

        manager.activateSession("occ-fail", "task-fail", "Fail Closed", 500, nowMs = now)
        manager.onRawStepCounterReading(1000L, now)
        now += 4_000L
        manager.onRawStepCounterReading(1015L, now)
        assertTrue(manager.isMovementUnlockActive(now))

        // Sudden +500 implausible spike in 1s -> lease revoked, bogus steps NOT credited!
        now += 1_000L
        var snap = manager.onRawStepCounterReading(1515L, now)
        assertFalse(manager.isMovementUnlockActive(now))
        assertEquals(15, snap.accumulatedSteps)
        assertEquals(MovementActivityStatus.STATIONARY, snap.activityStatus)

        // Sensor becomes unavailable -> SENSOR_UNAVAILABLE & blocked
        snap = manager.markSensorUnavailable(now + 1_000L)
        assertEquals(MovementActivityStatus.SENSOR_UNAVAILABLE, snap.activityStatus)
        assertFalse(manager.isMovementUnlockActive(now + 1_000L))
    }

    @Test
    fun `step detector pulses advance cadence while step counter with useForCadence=false prevents double counting`() {
        val manager = MovementLeaseManager()
        var now = 3_000_000L

        manager.activateSession("occ-dual", "task-dual", "Dual Sensor", 100, nowMs = now)
        manager.onRawStepCounterReading(500L, now, useForCadence = false)

        repeat(12) {
            now += 700L
            manager.onStepDetectorPulse(now)
        }

        // Counter reports those 12 steps with useForCadence = false
        val snap = manager.onRawStepCounterReading(512L, now, useForCadence = false)
        assertEquals(12, snap.accumulatedSteps)
        assertEquals(12, snap.recentStepsInWindow)
        assertEquals(MovementActivityStatus.MOVING, snap.activityStatus)
        assertTrue(manager.isMovementUnlockActive(now))
    }
}
