package com.okoasem.mobile

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class EnforcementPolicyValidatorTest {

    @Test
    fun `strict application restrictions stay enforced even while movement unlock lease is active`() {
        val strictEntry = EvaluatedScheduleEntry(
            occurrenceId = "occ-strict",
            taskId = "task-strict",
            title = "Strict Study",
            taskType = "application",
            restrictedApps = setOf("com.instagram.android"),
            endEpochMs = 2_000_000L,
        )
        val movementEntry = EvaluatedScheduleEntry(
            occurrenceId = "occ-move",
            taskId = "task-move",
            title = "Campus Walk",
            taskType = "movement",
            restrictedApps = setOf("com.youtube.android", "com.tiktok"),
            endEpochMs = 2_000_000L,
            targetSteps = 3000,
        )

        // Stationary -> R_strict UNION R_move
        val stationaryPolicy = EnforcementPolicyValidator.evaluatePolicyEntries(
            entries = listOf(strictEntry, movementEntry),
            completedMovementOccurrenceIds = emptySet(),
            isMovementUnlockActive = false,
        )
        assertEquals(
            setOf("com.instagram.android", "com.youtube.android", "com.tiktok"),
            stationaryPolicy.effectiveRestrictedApps,
        )
        assertEquals(1, stationaryPolicy.activeMovementOccurrences.size)

        // Moving -> R_move unlocked, R_strict ALWAYS enforced!
        val movingPolicy = EnforcementPolicyValidator.evaluatePolicyEntries(
            entries = listOf(strictEntry, movementEntry),
            completedMovementOccurrenceIds = emptySet(),
            isMovementUnlockActive = true,
        )
        assertEquals(setOf("com.instagram.android"), movingPolicy.effectiveRestrictedApps)
        assertTrue(movingPolicy.hasAnyRestrictions)
    }

    @Test
    fun `time task selected app restrictions are strict`() {
        val timeEntry = EvaluatedScheduleEntry(
            occurrenceId = "occ-time",
            taskId = "task-time",
            title = "Timed Focus",
            taskType = "time",
            restrictedApps = setOf("com.android.chrome"),
            endEpochMs = 2_000_000L,
        )

        val policy = EnforcementPolicyValidator.evaluatePolicyEntries(
            entries = listOf(timeEntry),
            completedMovementOccurrenceIds = emptySet(),
            isMovementUnlockActive = false,
        )

        assertEquals(setOf("com.android.chrome"), policy.effectiveRestrictedApps)
        assertTrue(policy.hasAnyRestrictions)
    }

    @Test
    fun `completing one movement occurrence removes only its restrictions while keeping other occurrences active`() {
        val move1 = EvaluatedScheduleEntry(
            occurrenceId = "occ-move-1",
            taskId = "task-move-1",
            title = "Short Walk",
            taskType = "movement",
            restrictedApps = setOf("com.youtube.android"),
            endEpochMs = 2_000_000L,
            targetSteps = 500,
        )
        val move2 = EvaluatedScheduleEntry(
            occurrenceId = "occ-move-2",
            taskId = "task-move-2",
            title = "Long Walk",
            taskType = "movement",
            restrictedApps = setOf("com.tiktok"),
            endEpochMs = 2_000_000L,
            targetSteps = 2000,
        )

        val partialCompleted = EnforcementPolicyValidator.evaluatePolicyEntries(
            entries = listOf(move1, move2),
            completedMovementOccurrenceIds = setOf("occ-move-1"),
            isMovementUnlockActive = false,
        )

        assertEquals(setOf("com.tiktok"), partialCompleted.effectiveRestrictedApps)
        assertEquals(listOf("occ-move-2"), partialCompleted.activeMovementOccurrences.map { it.occurrenceId })

        val allCompleted = EnforcementPolicyValidator.evaluatePolicyEntries(
            entries = listOf(move1, move2),
            completedMovementOccurrenceIds = setOf("occ-move-1", "occ-move-2"),
            isMovementUnlockActive = false,
        )
        assertFalse(allCompleted.hasAnyRestrictions)
        assertTrue(allCompleted.activeMovementOccurrences.isEmpty())
    }

    @Test
    fun `time tasks with restricted apps are enforced as strict restrictions while time tasks without apps remain idle`() {
        val timeWithApps = EvaluatedScheduleEntry(
            occurrenceId = "occ-time-apps",
            taskId = "task-time-apps",
            title = "Timed Study Block",
            taskType = "time",
            restrictedApps = setOf("com.instagram.android"),
            endEpochMs = 2_000_000L,
        )
        val timeWithoutApps = EvaluatedScheduleEntry(
            occurrenceId = "occ-time-plain",
            taskId = "task-time-plain",
            title = "Plain Timed Session",
            taskType = "time",
            restrictedApps = emptySet(),
            endEpochMs = 2_000_000L,
        )

        val plainPolicy = EnforcementPolicyValidator.evaluatePolicyEntries(
            entries = listOf(timeWithoutApps),
            completedMovementOccurrenceIds = emptySet(),
            isMovementUnlockActive = false,
        )
        assertFalse(plainPolicy.hasAnyRestrictions)

        val strictTimedPolicy = EnforcementPolicyValidator.evaluatePolicyEntries(
            entries = listOf(timeWithApps),
            completedMovementOccurrenceIds = emptySet(),
            isMovementUnlockActive = true,
        )
        assertTrue(strictTimedPolicy.hasAnyRestrictions)
        assertEquals(setOf("com.instagram.android"), strictTimedPolicy.strictRestrictedApps)
        assertEquals(setOf("com.instagram.android"), strictTimedPolicy.effectiveRestrictedApps)
    }
}
