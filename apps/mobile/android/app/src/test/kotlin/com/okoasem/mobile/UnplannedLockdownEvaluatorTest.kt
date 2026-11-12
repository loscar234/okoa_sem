package com.okoasem.mobile

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.util.Calendar
import java.util.TimeZone

class UnplannedLockdownEvaluatorTest {

    private fun localWallMs(
        tz: TimeZone,
        year: Int,
        month: Int,
        day: Int,
        hour: Int,
        minute: Int,
        second: Int = 0,
    ): Long {
        return Calendar.getInstance(tz).apply {
            set(year, month - 1, day, hour, minute, second)
            set(Calendar.MILLISECOND, 0)
        }.timeInMillis
    }

    private fun utcMidnightMs(year: Int, month: Int, day: Int): Long {
        return Calendar.getInstance(TimeZone.getTimeZone("UTC")).apply {
            set(year, month - 1, day, 0, 0, 0)
            set(Calendar.MILLISECOND, 0)
        }.timeInMillis
    }

    @Test
    fun `before 7am with no plan keeps unplanned lockdown disabled`() {
        val eat = TimeZone.getTimeZone("Africa/Nairobi")
        val now = localWallMs(eat, 2026, 11, 12, 6, 59, 59)

        val decision = EnforcementPolicyValidator.evaluateUnplannedLockdownDecision(
            isAuthenticated = true,
            nowWallMs = now,
            hasValidPlanForToday = false,
            timeZone = eat,
        )

        assertFalse(decision.isTotalLockdownActive)
        assertFalse(decision.isAfterDeadline)
        assertEquals("before_0700", decision.reason)
        assertEquals("2026-11-12", decision.todayDateKey)
    }

    @Test
    fun `at and after 7am with no plan activates lockdown when authenticated`() {
        val eat = TimeZone.getTimeZone("Africa/Nairobi")
        val atSeven = localWallMs(eat, 2026, 11, 12, 7, 0, 0)
        val afterSeven = localWallMs(eat, 2026, 11, 12, 14, 15, 0)

        val d1 = EnforcementPolicyValidator.evaluateUnplannedLockdownDecision(
            isAuthenticated = true,
            nowWallMs = atSeven,
            hasValidPlanForToday = false,
            timeZone = eat,
        )
        val d2 = EnforcementPolicyValidator.evaluateUnplannedLockdownDecision(
            isAuthenticated = true,
            nowWallMs = afterSeven,
            hasValidPlanForToday = false,
            timeZone = eat,
        )

        assertTrue(d1.isTotalLockdownActive)
        assertEquals("unplanned_after_0700", d1.reason)
        assertTrue(d2.isTotalLockdownActive)
    }

    @Test
    fun `unauthenticated user is never locked even after 7am with no plan`() {
        val eat = TimeZone.getTimeZone("Africa/Nairobi")
        val now = localWallMs(eat, 2026, 11, 12, 9, 30, 0)

        val decision = EnforcementPolicyValidator.evaluateUnplannedLockdownDecision(
            isAuthenticated = false,
            nowWallMs = now,
            hasValidPlanForToday = false,
            timeZone = eat,
        )

        assertFalse(decision.isTotalLockdownActive)
        assertEquals("unauthenticated", decision.reason)
    }

    @Test
    fun `midnight rollover resets yesterday deadline back to disabled before 7am`() {
        val eat = TimeZone.getTimeZone("Africa/Nairobi")
        val lateNight = localWallMs(eat, 2026, 11, 12, 23, 59, 0)
        val nextEarlyMorning = localWallMs(eat, 2026, 11, 13, 0, 30, 0)

        val lockedYesterday = EnforcementPolicyValidator.evaluateUnplannedLockdownDecision(
            isAuthenticated = true,
            nowWallMs = lateNight,
            hasValidPlanForToday = false,
            timeZone = eat,
        )
        val unlockedNextMorning = EnforcementPolicyValidator.evaluateUnplannedLockdownDecision(
            isAuthenticated = true,
            nowWallMs = nextEarlyMorning,
            hasValidPlanForToday = false,
            timeZone = eat,
        )

        assertTrue(lockedYesterday.isTotalLockdownActive)
        assertEquals("2026-11-12", lockedYesterday.todayDateKey)
        assertFalse(unlockedNextMorning.isTotalLockdownActive)
        assertEquals("2026-11-13", unlockedNextMorning.todayDateKey)
    }

    @Test
    fun `rejects empty folders archived cancelled orphaned templates and tomorrow-only tasks`() {
        val eat = TimeZone.getTimeZone("Africa/Nairobi")
        val today = localWallMs(eat, 2026, 11, 12, 8, 30, 0) // Thursday (ISO 4)

        val emptyFolder = PlanTemplateRecord(
            id = "daily-empty",
            dateKey = "2026-11-12",
            taskId = "",
        )
        val archivedTodayTask = PlanTaskRecord(
            id = "task-archived",
            templateId = "daily-1",
            resolvedDateKey = "2026-11-12",
            title = "Archived Task",
            isArchived = true,
            status = "PENDING",
            createdAtEpochMs = today,
        )
        val cancelledTodayTask = PlanTaskRecord(
            id = "task-cancelled",
            templateId = "daily-1",
            resolvedDateKey = "2026-11-12",
            title = "Cancelled Task",
            isArchived = false,
            status = "CANCELLED",
            createdAtEpochMs = today,
        )
        val createdTodayScheduledTomorrow = PlanTaskRecord(
            id = "task-tomorrow",
            templateId = "daily-tomorrow",
            resolvedDateKey = "2026-11-13",
            title = "Tomorrow Exam Prep",
            isArchived = false,
            status = "PENDING",
            createdAtEpochMs = today,
        )
        val tomorrowTemplate = PlanTemplateRecord(
            id = "daily-tomorrow",
            dateKey = "2026-11-13",
        )
        val orphanRecurringTemplate = PlanTemplateRecord(
            id = "tmpl-orphan",
            taskId = "deleted-task-id",
            recurrenceWeekdays = setOf(4),
        )
        val cancelledTodayOcc = PlanOccurrenceRecord(
            id = "occ-cancelled",
            templateId = "tmpl-orphan",
            scheduledDateUtcEpochMs = utcMidnightMs(2026, 11, 12),
            status = "cancelled",
        )

        val hasPlan = EnforcementPolicyValidator.hasValidPlanInRecords(
            tasks = listOf(archivedTodayTask, cancelledTodayTask, createdTodayScheduledTomorrow),
            templates = listOf(emptyFolder, tomorrowTemplate, orphanRecurringTemplate),
            occurrences = listOf(cancelledTodayOcc),
            nowWallMs = today,
            timeZone = eat,
        )

        assertFalse(hasPlan)
    }

    @Test
    fun `accepts active today task completed today task and active recurring template for weekday`() {
        val nyc = TimeZone.getTimeZone("America/New_York")
        // Late evening UTC-5 where UTC date is already next day (2026-11-13 03:00Z),
        // while local date is still 2026-11-12 (Thursday, ISO weekday 4).
        val localEvening = localWallMs(nyc, 2026, 11, 12, 22, 0, 0)

        val completedTodayTask = PlanTaskRecord(
            id = "task-done",
            resolvedDateKey = "2026-11-12",
            title = "Morning Lab",
            status = "COMPLETED",
            createdAtEpochMs = localEvening,
        )
        assertTrue(
            EnforcementPolicyValidator.hasValidPlanInRecords(
                tasks = listOf(completedTodayTask),
                templates = emptyList(),
                occurrences = emptyList(),
                nowWallMs = localEvening,
                timeZone = nyc,
            ),
        )

        // Recurring task for Thursday (ISO 4) even with no concrete occurrence inserted yet
        val parentTask = PlanTaskRecord(
            id = "task-rec",
            resolvedDateKey = "2026-11-01",
            title = "Weekly Seminar",
            status = "PENDING",
            createdAtEpochMs = localWallMs(nyc, 2026, 11, 1, 9, 0),
        )
        val thursdayTemplate = PlanTemplateRecord(
            id = "tmpl-rec",
            taskId = "task-rec",
            recurrenceWeekdays = setOf(4),
        )
        assertTrue(
            EnforcementPolicyValidator.hasValidPlanInRecords(
                tasks = listOf(parentTask),
                templates = listOf(thursdayTemplate),
                occurrences = emptyList(),
                nowWallMs = localEvening,
                timeZone = nyc,
            ),
        )

        // Same recurring template must NOT unlock on Friday (ISO 5)
        val friday = localWallMs(nyc, 2026, 11, 13, 8, 0, 0)
        assertFalse(
            EnforcementPolicyValidator.hasValidPlanInRecords(
                tasks = listOf(parentTask),
                templates = listOf(thursdayTemplate),
                occurrences = emptyList(),
                nowWallMs = friday,
                timeZone = nyc,
            ),
        )
    }

    @Test
    fun `sunday maps to ISO weekday 7 and monday maps to 1`() {
        val eat = TimeZone.getTimeZone("Africa/Nairobi")
        val sunday = Calendar.getInstance(eat).apply {
            set(2026, Calendar.NOVEMBER, 15, 8, 0, 0)
        }
        val monday = Calendar.getInstance(eat).apply {
            set(2026, Calendar.NOVEMBER, 16, 8, 0, 0)
        }

        assertEquals(7, EnforcementPolicyValidator.isoWeekday(sunday))
        assertEquals(1, EnforcementPolicyValidator.isoWeekday(monday))
        assertEquals(setOf(1, 3, 7), EnforcementPolicyValidator.parseRecurrenceWeekdays("[1, 3, 7]"))
    }

    @Test
    fun `alarm helper schedules today 7am when before 7am and next day 7am when at or after 7am`() {
        val eat = TimeZone.getTimeZone("Africa/Nairobi")
        val at630 = localWallMs(eat, 2026, 11, 12, 6, 30, 0)
        val at700 = localWallMs(eat, 2026, 11, 12, 7, 0, 0)

        assertEquals(
            localWallMs(eat, 2026, 11, 12, 7, 0, 0),
            DailyLockdownReceiver.nextSevenAmTriggerMs(at630, eat),
        )
        assertEquals(
            localWallMs(eat, 2026, 11, 13, 7, 0, 0),
            DailyLockdownReceiver.nextSevenAmTriggerMs(at700, eat),
        )
        assertEquals(
            localWallMs(eat, 2026, 11, 13, 0, 0, 5),
            DailyLockdownReceiver.nextMidnightResetTriggerMs(at630, eat),
        )
    }
}
