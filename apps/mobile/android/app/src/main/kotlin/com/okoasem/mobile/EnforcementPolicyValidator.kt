package com.okoasem.mobile

import android.content.Context
import android.content.SharedPreferences
import android.database.sqlite.SQLiteDatabase
import android.util.Log
import org.json.JSONArray
import java.io.File
import java.util.Calendar
import java.util.TimeZone

/**
 * Shared native enforcement validator ensuring Android services evaluate schedules using:
 * Full calendar date + concrete DateTime window [start, end) + non-terminal status.
 *
 * Prevents completed, overridden, cancelled, expired, or historical tasks from
 * reactivating on subsequent days when clock time matches.
 */
object EnforcementPolicyValidator {
    private const val TAG = "OkoaPolicyValidator"

    const val PREFS_NAME = "okoa_enforcement_prefs"
    const val KEY_RESTRICTED_PACKAGES = "restricted_packages"
    const val KEY_ENFORCEMENT_ACTIVE = "is_enforcement_active"
    const val KEY_SCHEDULED_TASKS = "scheduled_tasks_json"
    const val KEY_OVERRIDE_EXPIRES_AT = "override_expires_at"
    const val KEY_ACTIVE_TASK_TITLE = "active_task_title"
    const val KEY_ACTIVE_WINDOW_END_MS = "active_window_end_ms"

    val TERMINAL_STATUSES = setOf(
        "COMPLETED",
        "OVERRIDDEN",
        "CANCELLED",
        "CANCELED",
        "EXPIRED",
        "MISSED",
        "ARCHIVED",
    )

    data class ScheduledTaskInfo(
        val id: String,
        val title: String,
        val restrictedApps: Set<String>,
        val endEpochMs: Long,
    )

    fun isStatusEligible(status: String?): Boolean {
        if (status.isNullOrBlank()) return true
        return !TERMINAL_STATUSES.contains(status.trim().uppercase())
    }

    fun isOverrideActive(prefs: SharedPreferences, now: Long): Boolean {
        return prefs.getLong(KEY_OVERRIDE_EXPIRES_AT, 0L) > now
    }

    /**
     * Drift stores DateTime columns as Unix seconds by default. Values < 10_000_000_000
     * represent epoch seconds and are converted to milliseconds.
     */
    fun driftEpochToMs(raw: Long): Long {
        if (raw <= 0L) return 0L
        return if (raw < 10_000_000_000L) raw * 1000L else raw
    }

    fun getDatabaseFile(context: Context): File {
        return File(context.filesDir.parentFile, "app_flutter/okoa_sem.sqlite")
    }

    fun parseJsonApps(appsRaw: String?): Set<String> {
        if (appsRaw.isNullOrBlank()) return emptySet()
        val result = mutableSetOf<String>()
        try {
            val arr = JSONArray(appsRaw)
            for (i in 0 until arr.length()) {
                val pkg = arr.optString(i, "").trim()
                if (pkg.isNotEmpty() && !EnforcementAccessibilityService.SYSTEM_WHITELIST.contains(pkg)) {
                    result.add(pkg)
                }
            }
        } catch (_: Exception) {}
        return result
    }

    fun parseTaskWindowMs(
        dateKey: String?,
        createdAtRaw: Long,
        startTime: String?,
        durationMinutes: Int,
    ): Pair<Long, Long>? {
        if (startTime.isNullOrBlank() || !startTime.contains(":")) return null
        val parts = startTime.trim().split(":")
        if (parts.size != 2) return null
        val sHour = parts[0].toIntOrNull() ?: return null
        val sMin = parts[1].toIntOrNull() ?: return null
        if (sHour !in 0..23 || sMin !in 0..59) return null

        val cal = Calendar.getInstance()
        var dateResolved = false

        if (!dateKey.isNullOrBlank()) {
            val dateParts = dateKey.trim().split("-")
            if (dateParts.size == 3) {
                val y = dateParts[0].toIntOrNull()
                val m = dateParts[1].toIntOrNull()
                val d = dateParts[2].toIntOrNull()
                if (y != null && m != null && d != null && m in 1..12 && d in 1..31) {
                    cal.set(y, m - 1, d, sHour, sMin, 0)
                    cal.set(Calendar.MILLISECOND, 0)
                    dateResolved = true
                }
            }
        }

        if (!dateResolved) {
            val createdMs = driftEpochToMs(createdAtRaw)
            if (createdMs <= 0L) return null
            cal.timeInMillis = createdMs
            cal.set(Calendar.HOUR_OF_DAY, sHour)
            cal.set(Calendar.MINUTE, sMin)
            cal.set(Calendar.SECOND, 0)
            cal.set(Calendar.MILLISECOND, 0)
        }

        val startMs = cal.timeInMillis
        val safeDuration = if (durationMinutes > 0) durationMinutes else 30
        val endMs = startMs + safeDuration * 60_000L
        return Pair(startMs, endMs)
    }

    private fun isSameLocalOrUtcDay(startMs: Long, scheduledDateMs: Long): Boolean {
        if (scheduledDateMs <= 0L) return true
        val startLocal = Calendar.getInstance().apply { timeInMillis = startMs }
        val schedLocal = Calendar.getInstance().apply { timeInMillis = scheduledDateMs }
        if (startLocal.get(Calendar.YEAR) == schedLocal.get(Calendar.YEAR) &&
            startLocal.get(Calendar.DAY_OF_YEAR) == schedLocal.get(Calendar.DAY_OF_YEAR)
        ) {
            return true
        }

        val startUtc = Calendar.getInstance(TimeZone.getTimeZone("UTC")).apply { timeInMillis = startMs }
        val schedUtc = Calendar.getInstance(TimeZone.getTimeZone("UTC")).apply { timeInMillis = scheduledDateMs }
        val isUtcMidnight = schedUtc.get(Calendar.HOUR_OF_DAY) == 0 &&
            schedUtc.get(Calendar.MINUTE) == 0 &&
            schedUtc.get(Calendar.SECOND) == 0
        if (isUtcMidnight) {
            return (startLocal.get(Calendar.YEAR) == schedUtc.get(Calendar.YEAR) &&
                startLocal.get(Calendar.DAY_OF_YEAR) == schedUtc.get(Calendar.DAY_OF_YEAR)) ||
                (startUtc.get(Calendar.YEAR) == schedUtc.get(Calendar.YEAR) &&
                    startUtc.get(Calendar.DAY_OF_YEAR) == schedUtc.get(Calendar.DAY_OF_YEAR))
        }
        return startUtc.get(Calendar.YEAR) == schedUtc.get(Calendar.YEAR) &&
            startUtc.get(Calendar.DAY_OF_YEAR) == schedUtc.get(Calendar.DAY_OF_YEAR)
    }

    private fun isTaskOrOccurrenceTerminated(
        db: SQLiteDatabase,
        taskId: String?,
        occurrenceId: String?,
    ): Boolean {
        try {
            if (!occurrenceId.isNullOrBlank()) {
                db.rawQuery(
                    "SELECT status FROM local_schedule_occurrences WHERE id = ? LIMIT 1",
                    arrayOf(occurrenceId),
                ).use { c ->
                    if (c.moveToFirst()) {
                        val st = c.getString(0)
                        if (!isStatusEligible(st)) return true
                    }
                }
                db.rawQuery(
                    "SELECT 1 FROM local_completion_records WHERE occurrence_id = ? LIMIT 1",
                    arrayOf(occurrenceId),
                ).use { c ->
                    if (c.moveToFirst()) return true
                }
            }

            if (!taskId.isNullOrBlank()) {
                db.rawQuery(
                    "SELECT is_archived, status FROM local_tasks WHERE id = ? LIMIT 1",
                    arrayOf(taskId),
                ).use { c ->
                    if (!c.moveToFirst()) {
                        return true
                    }
                    val archived = c.getInt(0) != 0
                    val st = c.getString(1)
                    if (archived || !isStatusEligible(st)) return true
                }
                db.rawQuery(
                    "SELECT 1 FROM local_completion_records WHERE occurrence_id = ? LIMIT 1",
                    arrayOf(taskId),
                ).use { c ->
                    if (c.moveToFirst()) return true
                }
            }
        } catch (e: Exception) {
            Log.w(TAG, "DB termination check warning: ${e.message}")
        }
        return false
    }

    fun resolveActiveScheduledTask(
        context: Context,
        prefs: SharedPreferences,
        now: Long,
    ): ScheduledTaskInfo? {
        if (isOverrideActive(prefs, now)) return null

        val dbFile = getDatabaseFile(context)
        val db = if (dbFile.exists()) {
            try {
                SQLiteDatabase.openDatabase(dbFile.absolutePath, null, SQLiteDatabase.OPEN_READONLY)
            } catch (_: Exception) {
                null
            }
        } else {
            null
        }

        try {
            val activeApps = mutableSetOf<String>()
            var activeId = ""
            var activeTitle = ""
            var maxEndMs = 0L

            // 1. Check SharedPreferences JSON cache (already pre-filtered to non-terminal future/current tasks)
            val jsonStr = prefs.getString(KEY_SCHEDULED_TASKS, null)
            if (!jsonStr.isNullOrEmpty()) {
                try {
                    val array = JSONArray(jsonStr)
                    for (i in 0 until array.length()) {
                        val obj = array.getJSONObject(i)
                        val status = obj.optString("status", "")
                        if (!isStatusEligible(status)) continue

                        val startEpochMs = obj.optLong("startEpochMs", 0L)
                        val endEpochMs = obj.optLong("endEpochMs", 0L)
                        if (startEpochMs <= 0L || endEpochMs <= startEpochMs) continue
                        if (now < startEpochMs || now >= endEpochMs) continue

                        val taskId = obj.optString("id", "")
                        val occurrenceId = obj.optString("occurrenceId", "")
                        if (db != null && isTaskOrOccurrenceTerminated(db, taskId, occurrenceId)) {
                            continue
                        }

                        val appsArray = obj.optJSONArray("restrictedApps")
                        val apps = mutableSetOf<String>()
                        if (appsArray != null) {
                            for (j in 0 until appsArray.length()) {
                                val pkg = appsArray.optString(j, "").trim()
                                if (pkg.isNotEmpty() &&
                                    !EnforcementAccessibilityService.SYSTEM_WHITELIST.contains(pkg)
                                ) {
                                    apps.add(pkg)
                                }
                            }
                        }
                        if (apps.isNotEmpty()) {
                            if (activeId.isEmpty()) {
                                activeId = taskId
                                activeTitle = obj.optString("title", "Focus Session")
                            }
                            activeApps.addAll(apps)
                            if (endEpochMs > maxEndMs) maxEndMs = endEpochMs
                        }
                    }
                    if (activeApps.isNotEmpty()) {
                        return ScheduledTaskInfo(
                            id = activeId,
                            title = activeTitle.ifEmpty { "Focus Session" },
                            restrictedApps = activeApps,
                            endEpochMs = maxEndMs,
                        )
                    }
                } catch (e: Exception) {
                    Log.w(TAG, "Error parsing scheduled tasks JSON: ${e.message}")
                }
            }

            // 2. Fallback to direct read-only query of local SQLite database using date + time window + status
            if (db != null) {
                resolveFromDatabase(db, now)?.let { return it }
            }
        } finally {
            try {
                db?.close()
            } catch (_: Exception) {}
        }

        return null
    }

    private fun resolveFromDatabase(db: SQLiteDatabase, now: Long): ScheduledTaskInfo? {
        val activeApps = mutableSetOf<String>()
        var firstTaskId = ""
        var firstTitle = ""
        var maxEndMs = 0L

        // 2a. Evaluate concrete ScheduleOccurrences within [actualStart, actualEnd)
        try {
            val occQuery = """
                SELECT o.id, o.template_id, o.scheduled_date, o.actual_start_time, o.actual_end_time,
                       o.status, tmpl.task_id, tmpl.date_key
                FROM local_schedule_occurrences o
                LEFT JOIN local_schedule_templates tmpl ON o.template_id = tmpl.id
                WHERE o.actual_start_time IS NOT NULL AND o.actual_end_time IS NOT NULL
            """.trimIndent()

            db.rawQuery(occQuery, null).use { c ->
                while (c.moveToNext()) {
                    val occId = c.getString(0) ?: continue
                    val tmplId = c.getString(1) ?: ""
                    val schedDateMs = driftEpochToMs(if (c.isNull(2)) 0L else c.getLong(2))
                    val startMs = driftEpochToMs(c.getLong(3))
                    val endMs = driftEpochToMs(c.getLong(4))
                    val occStatus = c.getString(5)
                    val linkedTaskId = c.getString(6)
                    val tmplDateKey = c.getString(7)

                    if (!isStatusEligible(occStatus)) continue
                    if (startMs <= 0L || endMs <= startMs) continue
                    if (now < startMs || now >= endMs) continue
                    if (!isSameLocalOrUtcDay(startMs, schedDateMs)) continue
                    if (isTaskOrOccurrenceTerminated(db, null, occId)) continue

                    if (!linkedTaskId.isNullOrBlank()) {
                        db.rawQuery(
                            "SELECT id, title, task_type, restricted_apps, is_archived, status FROM local_tasks WHERE id = ? LIMIT 1",
                            arrayOf(linkedTaskId),
                        ).use { tc ->
                            if (tc.moveToFirst()) {
                                val tId = tc.getString(0) ?: ""
                                val tTitle = tc.getString(1) ?: "Focus Session"
                                val tType = tc.getString(2) ?: ""
                                val apps = parseJsonApps(tc.getString(3))
                                val archived = tc.getInt(4) != 0
                                val tStatus = tc.getString(5)
                                if (!archived &&
                                    isStatusEligible(tStatus) &&
                                    tType == "application" &&
                                    apps.isNotEmpty()
                                ) {
                                    if (firstTaskId.isEmpty()) {
                                        firstTaskId = tId
                                        firstTitle = tTitle
                                    }
                                    activeApps.addAll(apps)
                                    if (endMs > maxEndMs) maxEndMs = endMs
                                }
                            }
                        }
                    } else if (tmplId.isNotBlank()) {
                        // Daily folder template with multiple tasks
                        val childQuery = """
                            SELECT t.id, t.title, t.start_time, t.duration_minutes, t.restricted_apps,
                                   t.is_archived, t.status, t.created_at, COALESCE(tmpl.date_key, ds.date_key)
                            FROM local_tasks t
                            LEFT JOIN local_schedule_templates tmpl ON t.template_id = tmpl.id
                            LEFT JOIN local_daily_schedules ds ON t.daily_schedule_id = ds.id
                            WHERE t.template_id = ? AND t.task_type = 'application' AND t.is_archived = 0
                        """.trimIndent()
                        db.rawQuery(childQuery, arrayOf(tmplId)).use { cc ->
                            while (cc.moveToNext()) {
                                val tId = cc.getString(0) ?: ""
                                val tTitle = cc.getString(1) ?: "Focus Session"
                                val tStart = cc.getString(2)
                                val tDur = if (cc.isNull(3)) 30 else cc.getInt(3)
                                val apps = parseJsonApps(cc.getString(4))
                                val tArchived = cc.getInt(5) != 0
                                val tStatus = cc.getString(6)
                                val createdRaw = if (cc.isNull(7)) 0L else cc.getLong(7)
                                val dKey = cc.getString(8) ?: tmplDateKey

                                if (tArchived || !isStatusEligible(tStatus) || apps.isEmpty()) continue
                                if (isTaskOrOccurrenceTerminated(db, tId, null)) continue
                                val win = parseTaskWindowMs(dKey, createdRaw, tStart, tDur) ?: continue
                                if (now >= win.first && now < win.second && win.first < endMs && win.second > startMs) {
                                    if (firstTaskId.isEmpty()) {
                                        firstTaskId = tId
                                        firstTitle = tTitle
                                    }
                                    activeApps.addAll(apps)
                                    val effectiveEnd = minOf(endMs, win.second)
                                    if (effectiveEnd > maxEndMs) maxEndMs = effectiveEnd
                                }
                            }
                        }
                    }
                }
            }
        } catch (e: Exception) {
            Log.w(TAG, "Error querying occurrences fallback: ${e.message}")
        }

        if (activeApps.isNotEmpty()) {
            return ScheduledTaskInfo(
                id = firstTaskId,
                title = firstTitle.ifEmpty { "Focus Session" },
                restrictedApps = activeApps,
                endEpochMs = maxEndMs,
            )
        }

        // 2b. Fallback directly on local_tasks with explicit date_key/created_at DateTime validation
        try {
            val taskQuery = """
                SELECT t.id, t.title, t.start_time, t.duration_minutes, t.restricted_apps,
                       t.status, t.created_at, COALESCE(tmpl.date_key, ds.date_key)
                FROM local_tasks t
                LEFT JOIN local_schedule_templates tmpl ON t.template_id = tmpl.id
                LEFT JOIN local_daily_schedules ds ON t.daily_schedule_id = ds.id
                WHERE t.is_archived = 0 AND t.task_type = 'application' AND t.start_time IS NOT NULL
            """.trimIndent()

            db.rawQuery(taskQuery, null).use { c ->
                while (c.moveToNext()) {
                    val tId = c.getString(0) ?: continue
                    val tTitle = c.getString(1) ?: "Focus Session"
                    val tStart = c.getString(2)
                    val tDur = if (c.isNull(3)) 30 else c.getInt(3)
                    val apps = parseJsonApps(c.getString(4))
                    val tStatus = c.getString(5)
                    val createdRaw = if (c.isNull(6)) 0L else c.getLong(6)
                    val dateKey = c.getString(7)

                    if (!isStatusEligible(tStatus) || apps.isEmpty()) continue
                    if (isTaskOrOccurrenceTerminated(db, tId, null)) continue

                    val win = parseTaskWindowMs(dateKey, createdRaw, tStart, tDur) ?: continue
                    if (now >= win.first && now < win.second) {
                        if (firstTaskId.isEmpty()) {
                            firstTaskId = tId
                            firstTitle = tTitle
                        }
                        activeApps.addAll(apps)
                        if (win.second > maxEndMs) maxEndMs = win.second
                    }
                }
            }
        } catch (e: Exception) {
            Log.w(TAG, "Error querying dated local_tasks fallback: ${e.message}")
        }

        if (activeApps.isNotEmpty()) {
            return ScheduledTaskInfo(
                id = firstTaskId,
                title = firstTitle.ifEmpty { "Focus Session" },
                restrictedApps = activeApps,
                endEpochMs = maxEndMs,
            )
        }

        return null
    }

    /**
     * Validates a TaskStartReceiver alarm trigger before activating enforcement or showing UI.
     */
    fun canActivateForTaskStartAlarm(
        context: Context,
        prefs: SharedPreferences,
        taskId: String,
        now: Long,
        extraEndEpochMs: Long = 0L,
    ): Boolean {
        if (isOverrideActive(prefs, now)) return false
        if (extraEndEpochMs > 0L && now >= extraEndEpochMs) return false
        if (taskId.isBlank()) return false

        val dbFile = getDatabaseFile(context)
        if (!dbFile.exists()) return true

        try {
            SQLiteDatabase.openDatabase(dbFile.absolutePath, null, SQLiteDatabase.OPEN_READONLY).use { db ->
                val query = """
                    SELECT t.is_archived, t.status, t.start_time, t.duration_minutes, t.created_at,
                           t.template_id, COALESCE(tmpl.date_key, ds.date_key)
                    FROM local_tasks t
                    LEFT JOIN local_schedule_templates tmpl ON t.template_id = tmpl.id
                    LEFT JOIN local_daily_schedules ds ON t.daily_schedule_id = ds.id
                    WHERE t.id = ?
                    LIMIT 1
                """.trimIndent()

                db.rawQuery(query, arrayOf(taskId)).use { c ->
                    if (!c.moveToFirst()) return false
                    val isArchived = c.getInt(0) != 0
                    val status = c.getString(1)
                    val startTime = c.getString(2)
                    val duration = if (c.isNull(3)) 30 else c.getInt(3)
                    val createdRaw = if (c.isNull(4)) 0L else c.getLong(4)
                    val templateId = c.getString(5)
                    val dateKey = c.getString(6)

                    if (isArchived || !isStatusEligible(status)) return false
                    if (isTaskOrOccurrenceTerminated(db, taskId, null)) return false

                    val win = parseTaskWindowMs(dateKey, createdRaw, startTime, duration)
                    if (win != null) {
                        // Allow minor AlarmManager early/jitter window (2 minutes) before start, never after end
                        if (now < (win.first - 120_000L) || now >= win.second) {
                            return false
                        }
                    }

                    if (!templateId.isNullOrBlank()) {
                        var hasAnyMatchingOccurrence = false
                        var hasEligibleOccurrence = false
                        db.rawQuery(
                            "SELECT id, status, actual_start_time, actual_end_time FROM local_schedule_occurrences WHERE template_id = ?",
                            arrayOf(templateId),
                        ).use { oc ->
                            while (oc.moveToNext()) {
                                val occId = oc.getString(0) ?: continue
                                val occStatus = oc.getString(1)
                                val oStart = driftEpochToMs(if (oc.isNull(2)) 0L else oc.getLong(2))
                                val oEnd = driftEpochToMs(if (oc.isNull(3)) 0L else oc.getLong(3))
                                val overlapsNow = oStart > 0L && oEnd > oStart &&
                                    now >= (oStart - 120_000L) && now < oEnd
                                if (overlapsNow) {
                                    hasAnyMatchingOccurrence = true
                                    if (isStatusEligible(occStatus) &&
                                        !isTaskOrOccurrenceTerminated(db, null, occId)
                                    ) {
                                        hasEligibleOccurrence = true
                                    }
                                }
                            }
                        }
                        if (hasAnyMatchingOccurrence && !hasEligibleOccurrence) {
                            return false
                        }
                    }
                }
            }
        } catch (e: Exception) {
            Log.w(TAG, "TaskStartReceiver DB validation failed safely: ${e.message}")
        }

        return true
    }

    fun clearStaleEnforcement(context: Context, prefs: SharedPreferences) {
        EnforcementAccessibilityService.isEnforcementActive = false
        EnforcementAccessibilityService.restrictedPackages = emptySet()
        try {
            prefs.edit()
                .putBoolean(KEY_ENFORCEMENT_ACTIVE, false)
                .putStringSet(KEY_RESTRICTED_PACKAGES, emptySet())
                .remove(KEY_ACTIVE_WINDOW_END_MS)
                .remove(KEY_ACTIVE_TASK_TITLE)
                .apply()
        } catch (_: Exception) {}
    }
}
