package com.okoasem.mobile

import android.content.Context
import android.content.SharedPreferences
import android.database.sqlite.SQLiteDatabase
import android.os.SystemClock
import android.util.Log
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.Calendar
import java.util.Locale
import java.util.TimeZone

/**
 * Lightweight representation of a `local_tasks` row used for pure JVM-testable
 * 7:00 AM unplanned-day evaluation without Android framework dependencies.
 */
data class PlanTaskRecord(
    val id: String,
    val templateId: String? = null,
    val resolvedDateKey: String? = null,
    val title: String,
    val isArchived: Boolean = false,
    val status: String = "PENDING",
    val createdAtEpochMs: Long = 0L,
)

/**
 * Lightweight representation of a `local_schedule_templates` row.
 */
data class PlanTemplateRecord(
    val id: String,
    val dateKey: String? = null,
    val taskId: String = "",
    val recurrenceWeekdays: Set<Int> = emptySet(),
)

/**
 * Lightweight representation of a `local_schedule_occurrences` row.
 */
data class PlanOccurrenceRecord(
    val id: String,
    val templateId: String,
    val scheduledDateUtcEpochMs: Long,
    val status: String = "pending",
)

/**
 * Authoritative decision for offline unplanned-day lockdown enforcement.
 */
data class UnplannedLockdownDecision(
    val isTotalLockdownActive: Boolean,
    val todayDateKey: String,
    val isAuthenticated: Boolean,
    val isAfterDeadline: Boolean,
    val hasValidPlanForToday: Boolean,
    val reason: String,
)

/**
 * Pure Kotlin representation of a currently eligible active task/occurrence
 * entry resolved from either scheduled JSON policy or local SQLite database.
 */
data class EvaluatedScheduleEntry(
    val occurrenceId: String,
    val taskId: String,
    val title: String,
    val taskType: String,
    val restrictedApps: Set<String>,
    val endEpochMs: Long,
    val targetSteps: Int = 0,
    val enforceWithTime: Boolean = false,
    val minimumQualifyingDurationMinutes: Int = 0,
    val allowEarlyCompletion: Boolean = true,
    val scheduledStartWallMs: Long = 0L,
)

/**
 * Result of combining active strict (`application`) tasks and conditional
 * (`movement`) tasks under OKOA SEM precedence rules:
 *
 * `R_effective = R_strict UNION (isMovementUnlockActive ? EMPTY_SET : R_move)`
 */
data class EvaluatedEnforcementPolicy(
    val primaryTaskId: String = "",
    val primaryTaskTitle: String = "",
    val strictRestrictedApps: Set<String> = emptySet(),
    val movementRestrictedApps: Set<String> = emptySet(),
    val effectiveRestrictedApps: Set<String> = emptySet(),
    val maxEndEpochMs: Long = 0L,
    val activeMovementOccurrences: List<MovementOccurrenceSpec> = emptyList(),
) {
    val hasAnyRestrictions: Boolean
        get() = effectiveRestrictedApps.isNotEmpty()
}

/**
 * Shared native enforcement validator ensuring Android services evaluate schedules using:
 * Full calendar date + concrete DateTime window [start, end) + non-terminal status +
 * strict vs movement-gated app restriction precedence.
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
    const val KEY_TOTAL_LOCKDOWN = "is_total_lockdown"
    const val KEY_TOTAL_LOCKDOWN_DAY_KEY = "total_lockdown_day_key"
    const val KEY_USER_AUTHENTICATED = "is_user_authenticated"
    const val LOCKDOWN_START_HOUR = 7

    private val lockdownCacheLock = Any()
    @Volatile private var cachedDecision: UnplannedLockdownDecision? = null
    @Volatile private var cachedDbMtime: Long = -2L
    @Volatile private var cachedWalMtime: Long = -2L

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
        val isMovementGated: Boolean = false,
    )

    fun isStatusEligible(status: String?): Boolean {
        if (status.isNullOrBlank()) return true
        return !TERMINAL_STATUSES.contains(status.trim().uppercase())
    }

    fun isOverrideActive(prefs: SharedPreferences, now: Long): Boolean {
        return prefs.getLong(KEY_OVERRIDE_EXPIRES_AT, 0L) > now
    }

    /**
     * Pure JVM-testable combiner applying movement unlock lease & completion isolation rules.
     */
    fun evaluatePolicyEntries(
        entries: List<EvaluatedScheduleEntry>,
        completedMovementOccurrenceIds: Set<String>,
        isMovementUnlockActive: Boolean,
    ): EvaluatedEnforcementPolicy {
        if (entries.isEmpty()) {
            return EvaluatedEnforcementPolicy()
        }

        val strictRestricted = linkedSetOf<String>()
        val movementRestricted = linkedSetOf<String>()
        val movementSpecs = mutableListOf<MovementOccurrenceSpec>()
        var strictEndMs = 0L
        var movementEndMs = 0L
        var strictFirstId = ""
        var strictFirstTitle = ""
        var moveFirstId = ""
        var moveFirstTitle = ""

        for (entry in entries) {
            when (entry.taskType.trim().lowercase()) {
                "application" -> {
                    if (entry.restrictedApps.isNotEmpty()) {
                        if (strictFirstId.isEmpty()) {
                            strictFirstId = entry.taskId
                            strictFirstTitle = entry.title
                        }
                        strictRestricted.addAll(entry.restrictedApps)
                        if (entry.endEpochMs > strictEndMs) strictEndMs = entry.endEpochMs
                    }
                }
                "movement" -> {
                    if (completedMovementOccurrenceIds.contains(entry.occurrenceId)) {
                        continue
                    }
                    movementSpecs.add(
                        MovementOccurrenceSpec(
                            occurrenceId = entry.occurrenceId,
                            taskId = entry.taskId,
                            taskTitle = entry.title,
                            targetSteps = if (entry.targetSteps > 0) entry.targetSteps else 2000,
                            restrictedApps = entry.restrictedApps,
                            enforceWithTime = entry.enforceWithTime,
                            minimumQualifyingDurationMinutes = entry.minimumQualifyingDurationMinutes,
                            allowEarlyCompletion = entry.allowEarlyCompletion,
                            scheduledStartWallMs = entry.scheduledStartWallMs,
                            scheduledEndWallMs = entry.endEpochMs,
                        ),
                    )
                    if (entry.restrictedApps.isNotEmpty()) {
                        if (moveFirstId.isEmpty()) {
                            moveFirstId = entry.taskId
                            moveFirstTitle = entry.title
                        }
                        movementRestricted.addAll(entry.restrictedApps)
                        if (entry.endEpochMs > movementEndMs) movementEndMs = entry.endEpochMs
                    }
                }
            }
        }

        val effectiveRestricted = linkedSetOf<String>().apply {
            addAll(strictRestricted)
            if (!isMovementUnlockActive) {
                addAll(movementRestricted)
            }
        }

        val primaryId = when {
            strictRestricted.isNotEmpty() -> strictFirstId
            movementRestricted.isNotEmpty() -> moveFirstId
            else -> movementSpecs.firstOrNull()?.taskId ?: ""
        }
        val primaryTitle = when {
            strictRestricted.isNotEmpty() -> strictFirstTitle
            movementRestricted.isNotEmpty() -> moveFirstTitle
            else -> movementSpecs.firstOrNull()?.taskTitle ?: ""
        }

        return EvaluatedEnforcementPolicy(
            primaryTaskId = primaryId,
            primaryTaskTitle = primaryTitle.ifBlank { "Focus Session" },
            strictRestrictedApps = strictRestricted,
            movementRestrictedApps = movementRestricted,
            effectiveRestrictedApps = effectiveRestricted,
            maxEndEpochMs = maxOf(strictEndMs, movementEndMs),
            activeMovementOccurrences = movementSpecs,
        )
    }

    /**
     * Checks persisted movement state safely using boot identity and monotonic
     * elapsed realtime (failing closed on reboot, missing sensor, or expired lease).
     */
    fun isPersistedMovementUnlockActive(
        context: Context,
        prefs: SharedPreferences,
        nowElapsedMs: Long = SystemClock.elapsedRealtime(),
    ): Boolean {
        val sensorAvailable = prefs.getBoolean(MovementLeaseManager.KEY_MOVEMENT_SENSOR_AVAILABLE, true)
        if (!sensorAvailable) return false

        val storedBootId = prefs.getString(MovementLeaseManager.KEY_BOOT_SESSION_ID, null)
        if (storedBootId.isNullOrBlank()) return false
        val currentBootId = AndroidBootSessionProvider(context).currentBootSessionId()
        if (storedBootId != currentBootId) return false

        val leaseUntilElapsed = prefs.getLong(MovementLeaseManager.KEY_MOVEMENT_LEASE_UNTIL_MS, 0L)
        val remaining = leaseUntilElapsed - nowElapsedMs
        return leaseUntilElapsed > 0L && remaining > 0L && remaining <= MovementLeaseManager.MAX_LEASE_LOOKAHEAD_MS
    }

    /**
     * Reads persisted completed movement occurrence IDs so completed occurrences are
     * immediately excluded from restriction checks before async SQLite refresh completes.
     */
    fun readPersistedCompletedOccurrenceIds(prefs: SharedPreferences): Set<String> {
        val result = linkedSetOf<String>()
        val rawSet = prefs.getString(MovementLeaseManager.KEY_MOVEMENT_COMPLETED_SET, null)
        if (!rawSet.isNullOrBlank()) {
            rawSet.split(",")
                .map {
                    it.replace("%2C", ",")
                        .replace("%0A", "\n")
                        .replace("%09", "\t")
                        .replace("%25", "%")
                        .trim()
                }
                .filter { it.isNotEmpty() }
                .forEach { result.add(it) }
        }
        val legacySingle = prefs.getString(MovementLeaseManager.KEY_MOVEMENT_PENDING_COMPLETED_OCC, null)
        if (!legacySingle.isNullOrBlank()) {
            result.add(legacySingle.trim())
        }
        return result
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

    /**
     * Opens the Flutter/Drift database for bounded, read-only native inspection.
     * The short busy timeout prevents an accessibility callback from immediately
     * failing while Drift is committing or checkpointing WAL pages.
     */
    private fun openReadOnlyDatabase(dbFile: File): SQLiteDatabase? {
        var db: SQLiteDatabase? = null
        return try {
            db = SQLiteDatabase.openDatabase(
                dbFile.absolutePath,
                null,
                SQLiteDatabase.OPEN_READONLY,
            )
            try { db.execSQL("PRAGMA busy_timeout=1500") } catch (t: Throwable) {
                Log.w(TAG, "SQLite busy timeout unavailable", t)
            }
            try { db.execSQL("PRAGMA query_only=ON") } catch (t: Throwable) {
                Log.w(TAG, "SQLite query-only pragma unavailable", t)
            }
            db
        } catch (t: Throwable) {
            Log.w(TAG, "Unable to open native SQLite database read-only", t)
            try { db?.close() } catch (_: Throwable) {}
            null
        }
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

    /**
     * Full native policy evaluation returning both strict restrictions and conditional
     * movement-gated restrictions alongside active movement occurrence specs.
     */
    fun resolveActivePolicy(
        context: Context,
        prefs: SharedPreferences,
        nowWallMs: Long,
        leaseManager: MovementLeaseManager? = null,
        nowElapsedMs: Long = SystemClock.elapsedRealtime(),
    ): EvaluatedEnforcementPolicy {
        if (isOverrideActive(prefs, nowWallMs)) {
            return EvaluatedEnforcementPolicy()
        }

        val completedIds = linkedSetOf<String>().apply {
            addAll(readPersistedCompletedOccurrenceIds(prefs))
            leaseManager?.getCompletedOccurrenceIds()?.let { addAll(it) }
        }
        val unlockActive = leaseManager?.isMovementUnlockActive(nowElapsedMs)
            ?: isPersistedMovementUnlockActive(context, prefs, nowElapsedMs)

        val dbFile = getDatabaseFile(context)
        val db = if (dbFile.exists()) openReadOnlyDatabase(dbFile) else null

        try {
            val entries = mutableListOf<EvaluatedScheduleEntry>()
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
                        if (nowWallMs < startEpochMs || nowWallMs >= endEpochMs) continue

                        val taskId = obj.optString("id", "")
                        val occId = obj.optString("occurrenceId", "").ifBlank { "task_$taskId" }
                        if (db != null && isTaskOrOccurrenceTerminated(db, taskId, obj.optString("occurrenceId", ""))) {
                            continue
                        }

                        val taskType = obj.optString("taskType", "application").trim().lowercase()
                            .ifEmpty { "application" }
                        val apps = parseJsonApps(obj.optJSONArray("restrictedApps")?.toString())
                        val targetSteps = obj.optInt("targetSteps", 0)
                        val enforceWithTime = obj.optBoolean("enforceWithTime", false)
                        val minDuration = obj.optInt("minimumQualifyingDurationMinutes", 0)
                        val allowEarly = obj.optBoolean("allowEarlyCompletion", true)

                        if ((taskType == "application" && apps.isNotEmpty()) || taskType == "movement") {
                            entries.add(
                                EvaluatedScheduleEntry(
                                    occurrenceId = occId,
                                    taskId = taskId,
                                    title = obj.optString("title", "Focus Session"),
                                    taskType = taskType,
                                    restrictedApps = apps,
                                    endEpochMs = endEpochMs,
                                    targetSteps = targetSteps,
                                    enforceWithTime = enforceWithTime,
                                    minimumQualifyingDurationMinutes = minDuration,
                                    allowEarlyCompletion = allowEarly,
                                    scheduledStartWallMs = startEpochMs,
                                ),
                            )
                        }
                    }
                    if (entries.isNotEmpty()) {
                        return evaluatePolicyEntries(entries, completedIds, unlockActive)
                    }
                } catch (e: Exception) {
                    Log.w(TAG, "Error parsing scheduled tasks JSON: ${e.message}")
                }
            }

            if (db != null) {
                val dbEntries = resolveEntriesFromDatabase(db, nowWallMs)
                if (dbEntries.isNotEmpty()) {
                    return evaluatePolicyEntries(dbEntries, completedIds, unlockActive)
                }
            }
        } finally {
            try {
                db?.close()
            } catch (_: Exception) {}
        }

        return EvaluatedEnforcementPolicy()
    }

    /**
     * Legacy compatibility entry point returning currently active blocked apps.
     */
    fun resolveActiveScheduledTask(
        context: Context,
        prefs: SharedPreferences,
        now: Long,
    ): ScheduledTaskInfo? {
        val policy = resolveActivePolicy(context, prefs, now)
        if (!policy.hasAnyRestrictions) return null
        return ScheduledTaskInfo(
            id = policy.primaryTaskId,
            title = policy.primaryTaskTitle,
            restrictedApps = policy.effectiveRestrictedApps,
            endEpochMs = policy.maxEndEpochMs,
            isMovementGated = policy.movementRestrictedApps.isNotEmpty() && policy.strictRestrictedApps.isEmpty(),
        )
    }

    private fun parseMovementConfig(
        targetStepsCol: Int?,
        movementConfigRaw: String?,
    ): Triple<Int, Int, Boolean> {
        var target = targetStepsCol ?: 0
        var minDur = 0
        var allowEarly = true
        if (!movementConfigRaw.isNullOrBlank()) {
            try {
                val obj = JSONObject(movementConfigRaw)
                if (target <= 0) target = obj.optInt("targetSteps", 2000)
                minDur = obj.optInt("minimumQualifyingDurationMinutes", 0)
                allowEarly = obj.optBoolean("allowEarlyCompletion", true)
            } catch (_: Exception) {}
        }
        return Triple(if (target > 0) target else 2000, minDur, allowEarly)
    }

    private fun resolveEntriesFromDatabase(
        db: SQLiteDatabase,
        now: Long,
    ): List<EvaluatedScheduleEntry> {
        val entries = mutableListOf<EvaluatedScheduleEntry>()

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
                            """
                            SELECT id, title, task_type, restricted_apps, is_archived, status,
                                   target_steps, movement_config, enforce_with_time
                            FROM local_tasks WHERE id = ? LIMIT 1
                            """.trimIndent(),
                            arrayOf(linkedTaskId),
                        ).use { tc ->
                            if (tc.moveToFirst()) {
                                val tId = tc.getString(0) ?: ""
                                val tTitle = tc.getString(1) ?: "Focus Session"
                                val tType = (tc.getString(2) ?: "").trim().lowercase()
                                val apps = parseJsonApps(tc.getString(3))
                                val archived = tc.getInt(4) != 0
                                val tStatus = tc.getString(5)
                                val colTarget = if (tc.isNull(6)) null else tc.getInt(6)
                                val moveCfgRaw = tc.getString(7)
                                val enforceTime = !tc.isNull(8) && tc.getInt(8) != 0

                                if (!archived && isStatusEligible(tStatus)) {
                                    if (tType == "application" && apps.isNotEmpty()) {
                                        entries.add(
                                            EvaluatedScheduleEntry(
                                                occurrenceId = occId,
                                                taskId = tId,
                                                title = tTitle,
                                                taskType = "application",
                                                restrictedApps = apps,
                                                endEpochMs = endMs,
                                                scheduledStartWallMs = startMs,
                                            ),
                                        )
                                    } else if (tType == "movement") {
                                        val (target, minDur, allowEarly) = parseMovementConfig(colTarget, moveCfgRaw)
                                        entries.add(
                                            EvaluatedScheduleEntry(
                                                occurrenceId = occId,
                                                taskId = tId,
                                                title = tTitle,
                                                taskType = "movement",
                                                restrictedApps = apps,
                                                endEpochMs = endMs,
                                                targetSteps = target,
                                                enforceWithTime = enforceTime,
                                                minimumQualifyingDurationMinutes = minDur,
                                                allowEarlyCompletion = allowEarly,
                                                scheduledStartWallMs = startMs,
                                            ),
                                        )
                                    }
                                }
                            }
                        }
                    } else if (tmplId.isNotBlank()) {
                        val childQuery = """
                            SELECT t.id, t.title, t.task_type, t.start_time, t.duration_minutes, t.restricted_apps,
                                   t.is_archived, t.status, t.created_at, COALESCE(tmpl.date_key, ds.date_key),
                                   t.target_steps, t.movement_config, t.enforce_with_time
                            FROM local_tasks t
                            LEFT JOIN local_schedule_templates tmpl ON t.template_id = tmpl.id
                            LEFT JOIN local_daily_schedules ds ON t.daily_schedule_id = ds.id
                            WHERE t.template_id = ? AND t.task_type IN ('application', 'movement') AND t.is_archived = 0
                        """.trimIndent()
                        db.rawQuery(childQuery, arrayOf(tmplId)).use { cc ->
                            while (cc.moveToNext()) {
                                val tId = cc.getString(0) ?: ""
                                val tTitle = cc.getString(1) ?: "Focus Session"
                                val tType = (cc.getString(2) ?: "").trim().lowercase()
                                val tStart = cc.getString(3)
                                val tDur = if (cc.isNull(4)) 30 else cc.getInt(4)
                                val apps = parseJsonApps(cc.getString(5))
                                val tArchived = cc.getInt(6) != 0
                                val tStatus = cc.getString(7)
                                val createdRaw = if (cc.isNull(8)) 0L else cc.getLong(8)
                                val dKey = cc.getString(9) ?: tmplDateKey
                                val colTarget = if (cc.isNull(10)) null else cc.getInt(10)
                                val moveCfgRaw = cc.getString(11)
                                val enforceTime = !cc.isNull(12) && cc.getInt(12) != 0

                                if (tArchived || !isStatusEligible(tStatus)) continue
                                if (tType == "application" && apps.isEmpty()) continue
                                if (isTaskOrOccurrenceTerminated(db, tId, null)) continue
                                val win = parseTaskWindowMs(dKey, createdRaw, tStart, tDur) ?: continue
                                if (now >= win.first && now < win.second && win.first < endMs && win.second > startMs) {
                                    val effectiveEnd = minOf(endMs, win.second)
                                    val effectiveStart = maxOf(startMs, win.first)
                                    val (target, minDur, allowEarly) = parseMovementConfig(colTarget, moveCfgRaw)
                                    entries.add(
                                        EvaluatedScheduleEntry(
                                            occurrenceId = occId,
                                            taskId = tId,
                                            title = tTitle,
                                            taskType = tType,
                                            restrictedApps = apps,
                                            endEpochMs = effectiveEnd,
                                            targetSteps = target,
                                            enforceWithTime = enforceTime,
                                            minimumQualifyingDurationMinutes = minDur,
                                            allowEarlyCompletion = allowEarly,
                                            scheduledStartWallMs = effectiveStart,
                                        ),
                                    )
                                }
                            }
                        }
                    }
                }
            }
        } catch (e: Exception) {
            Log.w(TAG, "Error querying occurrences fallback: ${e.message}")
        }

        if (entries.isNotEmpty()) {
            return entries
        }

        // 2b. Fallback directly on local_tasks with explicit date_key/created_at DateTime validation
        try {
            val taskQuery = """
                SELECT t.id, t.title, t.task_type, t.start_time, t.duration_minutes, t.restricted_apps,
                       t.status, t.created_at, COALESCE(tmpl.date_key, ds.date_key),
                       t.target_steps, t.movement_config, t.enforce_with_time
                FROM local_tasks t
                LEFT JOIN local_schedule_templates tmpl ON t.template_id = tmpl.id
                LEFT JOIN local_daily_schedules ds ON t.daily_schedule_id = ds.id
                WHERE t.is_archived = 0 AND t.task_type IN ('application', 'movement') AND t.start_time IS NOT NULL
            """.trimIndent()

            db.rawQuery(taskQuery, null).use { c ->
                while (c.moveToNext()) {
                    val tId = c.getString(0) ?: continue
                    val tTitle = c.getString(1) ?: "Focus Session"
                    val tType = (c.getString(2) ?: "").trim().lowercase()
                    val tStart = c.getString(3)
                    val tDur = if (c.isNull(4)) 30 else c.getInt(4)
                    val apps = parseJsonApps(c.getString(5))
                    val tStatus = c.getString(6)
                    val createdRaw = if (c.isNull(7)) 0L else c.getLong(7)
                    val dateKey = c.getString(8)
                    val colTarget = if (c.isNull(9)) null else c.getInt(9)
                    val moveCfgRaw = c.getString(10)
                    val enforceTime = !c.isNull(11) && c.getInt(11) != 0

                    if (!isStatusEligible(tStatus)) continue
                    if (tType == "application" && apps.isEmpty()) continue
                    if (isTaskOrOccurrenceTerminated(db, tId, null)) continue

                    val win = parseTaskWindowMs(dateKey, createdRaw, tStart, tDur) ?: continue
                    if (now >= win.first && now < win.second) {
                        val (target, minDur, allowEarly) = parseMovementConfig(colTarget, moveCfgRaw)
                        entries.add(
                            EvaluatedScheduleEntry(
                                occurrenceId = "task_$tId",
                                taskId = tId,
                                title = tTitle,
                                taskType = tType,
                                restrictedApps = apps,
                                endEpochMs = win.second,
                                targetSteps = target,
                                enforceWithTime = enforceTime,
                                minimumQualifyingDurationMinutes = minDur,
                                allowEarlyCompletion = allowEarly,
                                scheduledStartWallMs = win.first,
                            ),
                        )
                    }
                }
            }
        } catch (e: Exception) {
            Log.w(TAG, "Error querying dated local_tasks fallback: ${e.message}")
        }

        return entries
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
            openReadOnlyDatabase(dbFile)?.use { db ->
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

    /** Formats [cal] into local `'YYYY-MM-DD'`. Pure JVM-safe. */
    fun formatLocalDateKey(cal: Calendar): String {
        return String.format(
            Locale.US,
            "%04d-%02d-%02d",
            cal.get(Calendar.YEAR),
            cal.get(Calendar.MONTH) + 1,
            cal.get(Calendar.DAY_OF_MONTH),
        )
    }

    /** Returns ISO weekday (`1 = Monday .. 7 = Sunday`) matching Dart's `DateTime.weekday`. */
    fun isoWeekday(cal: Calendar): Int {
        return ((cal.get(Calendar.DAY_OF_WEEK) + 5) % 7) + 1
    }

    /** Parses JSON integer array string like `"[1,3,5]"` without requiring `org.json.JSONArray` on JVM. */
    fun parseRecurrenceWeekdays(raw: String?): Set<Int> {
        if (raw.isNullOrBlank()) return emptySet()
        val trimmed = raw.trim().removePrefix("[").removeSuffix("]")
        if (trimmed.isBlank()) return emptySet()
        val result = HashSet<Int>()
        for (token in trimmed.split(",")) {
            val day = token.trim().toIntOrNull()
            if (day != null && day in 1..7) {
                result.add(day)
            }
        }
        return result
    }

    /** Returns `true` when [status] represents cancellation or archival rather than a valid planned day. */
    fun isCancellationOrArchiveStatus(status: String?): Boolean {
        if (status == null) return false
        val norm = status.trim().uppercase(Locale.US)
        return norm == "CANCELLED" || norm == "CANCELED" || norm == "ARCHIVED"
    }

    private fun isUtcDateMatchingLocalCalendar(
        utcEpochMs: Long,
        localYear: Int,
        localMonth: Int,
        localDay: Int,
    ): Boolean {
        if (utcEpochMs <= 0L) return false
        val utcCal = Calendar.getInstance(TimeZone.getTimeZone("UTC")).apply {
            timeInMillis = utcEpochMs
        }
        return utcCal.get(Calendar.YEAR) == localYear &&
            utcCal.get(Calendar.MONTH) == localMonth &&
            utcCal.get(Calendar.DAY_OF_MONTH) == localDay
    }

    /**
     * Pure JVM-testable validator matching `DailyPlanEligibility.hasValidPlanForDate` in Dart.
     */
    fun hasValidPlanInRecords(
        tasks: List<PlanTaskRecord>,
        templates: List<PlanTemplateRecord>,
        occurrences: List<PlanOccurrenceRecord>,
        nowWallMs: Long,
        timeZone: TimeZone = TimeZone.getDefault(),
    ): Boolean {
        val localCal = Calendar.getInstance(timeZone).apply { timeInMillis = nowWallMs }
        val todayKey = formatLocalDateKey(localCal)
        val todayYear = localCal.get(Calendar.YEAR)
        val todayMonth = localCal.get(Calendar.MONTH)
        val todayDay = localCal.get(Calendar.DAY_OF_MONTH)
        val todayIsoWeekday = isoWeekday(localCal)

        val activeTasksById = LinkedHashMap<String, PlanTaskRecord>()
        for (task in tasks) {
            if (task.isArchived) continue
            if (task.title.isBlank()) continue
            if (isCancellationOrArchiveStatus(task.status)) continue
            activeTasksById[task.id] = task
        }
        if (activeTasksById.isEmpty()) return false

        val templatesById = LinkedHashMap<String, PlanTemplateRecord>()
        val taskIdsOwningTemplates = HashSet<String>()
        for (template in templates) {
            templatesById[template.id] = template
            val ownerId = template.taskId.trim()
            if (ownerId.isNotEmpty()) {
                taskIdsOwningTemplates.add(ownerId)
            }
        }

        // 1. Check active tasks scheduled for today's local date (or standalone dateless tasks created today).
        for (task in activeTasksById.values) {
            val tmplDateKey = task.templateId
                ?.let { templatesById[it]?.dateKey }
                ?.trim()
                ?.takeIf { it.isNotEmpty() }
            val explicitDateKey = task.resolvedDateKey?.trim()?.takeIf { it.isNotEmpty() } ?: tmplDateKey
            if (explicitDateKey != null) {
                if (explicitDateKey == todayKey) return true
                continue
            }

            val hasTemplateLink = !task.templateId.isNullOrBlank() || taskIdsOwningTemplates.contains(task.id)
            if (!hasTemplateLink && task.createdAtEpochMs > 0L) {
                val createdCal = Calendar.getInstance(timeZone).apply { timeInMillis = task.createdAtEpochMs }
                if (createdCal.get(Calendar.YEAR) == todayYear &&
                    createdCal.get(Calendar.MONTH) == todayMonth &&
                    createdCal.get(Calendar.DAY_OF_MONTH) == todayDay
                ) {
                    return true
                }
            }
        }

        // 2. Check concrete non-cancelled occurrences scheduled for today and backed by an active task.
        for (occ in occurrences) {
            if (!isUtcDateMatchingLocalCalendar(occ.scheduledDateUtcEpochMs, todayYear, todayMonth, todayDay)) {
                continue
            }
            if (isCancellationOrArchiveStatus(occ.status)) continue

            val template = templatesById[occ.templateId] ?: continue
            val ownerId = template.taskId.trim()
            if (ownerId.isNotEmpty()) {
                if (activeTasksById.containsKey(ownerId)) return true
            } else {
                val tmplDateKey = template.dateKey?.trim()
                if (!tmplDateKey.isNullOrEmpty() && tmplDateKey != todayKey) continue
                if (activeTasksById.values.any { it.templateId == template.id }) return true
            }
        }

        // 3. Check recurring schedule templates matching today's ISO weekday backed by an active task.
        for (template in templates) {
            if (!template.recurrenceWeekdays.contains(todayIsoWeekday)) continue
            val ownerId = template.taskId.trim()
            if (ownerId.isEmpty() || !activeTasksById.containsKey(ownerId)) continue

            val matchingToday = occurrences.filter {
                it.templateId == template.id &&
                    isUtcDateMatchingLocalCalendar(it.scheduledDateUtcEpochMs, todayYear, todayMonth, todayDay)
            }
            if (matchingToday.isNotEmpty() && matchingToday.all { isCancellationOrArchiveStatus(it.status) }) {
                continue
            }
            return true
        }

        return false
    }

    /**
     * Pure JVM-testable offline evaluation for the 7:00 AM unplanned-day lockdown.
     */
    fun evaluateUnplannedLockdownDecision(
        isAuthenticated: Boolean,
        nowWallMs: Long,
        hasValidPlanForToday: Boolean,
        timeZone: TimeZone = TimeZone.getDefault(),
    ): UnplannedLockdownDecision {
        val localCal = Calendar.getInstance(timeZone).apply { timeInMillis = nowWallMs }
        val todayKey = formatLocalDateKey(localCal)
        val isAfterDeadline = localCal.get(Calendar.HOUR_OF_DAY) >= LOCKDOWN_START_HOUR

        return when {
            !isAuthenticated -> UnplannedLockdownDecision(
                isTotalLockdownActive = false,
                todayDateKey = todayKey,
                isAuthenticated = false,
                isAfterDeadline = isAfterDeadline,
                hasValidPlanForToday = hasValidPlanForToday,
                reason = "unauthenticated",
            )
            !isAfterDeadline -> UnplannedLockdownDecision(
                isTotalLockdownActive = false,
                todayDateKey = todayKey,
                isAuthenticated = true,
                isAfterDeadline = false,
                hasValidPlanForToday = hasValidPlanForToday,
                reason = "before_0700",
            )
            hasValidPlanForToday -> UnplannedLockdownDecision(
                isTotalLockdownActive = false,
                todayDateKey = todayKey,
                isAuthenticated = true,
                isAfterDeadline = true,
                hasValidPlanForToday = true,
                reason = "planned",
            )
            else -> UnplannedLockdownDecision(
                isTotalLockdownActive = true,
                todayDateKey = todayKey,
                isAuthenticated = true,
                isAfterDeadline = true,
                hasValidPlanForToday = false,
                reason = "unplanned_after_0700",
            )
        }
    }

    /**
     * Queries the local Drift SQLite database offline to verify whether today has a valid plan.
     * Returns `null` if an unexpected SQLite read error occurs so callers can fail safely.
     */
    fun hasValidPlanInDatabase(
        context: Context,
        nowWallMs: Long,
        timeZone: TimeZone = TimeZone.getDefault(),
    ): Boolean? {
        val dbFile = getDatabaseFile(context)
        if (!dbFile.exists()) {
            return false
        }

        var db: SQLiteDatabase? = null
        try {
            db = openReadOnlyDatabase(dbFile)
            if (db == null) return null

            val tasks = mutableListOf<PlanTaskRecord>()
            val taskQuery = """
                SELECT t.id, t.template_id, COALESCE(NULLIF(TRIM(tmpl.date_key), ''), NULLIF(TRIM(ds.date_key), '')),
                       t.title, t.is_archived, t.status, t.created_at
                FROM local_tasks t
                LEFT JOIN local_schedule_templates tmpl ON t.template_id = tmpl.id
                LEFT JOIN local_daily_schedules ds ON t.daily_schedule_id = ds.id
            """.trimIndent()
            db.rawQuery(taskQuery, null).use { c ->
                while (c.moveToNext()) {
                    val id = c.getString(0) ?: continue
                    val templateId = c.getString(1)
                    val resolvedDateKey = c.getString(2)
                    val title = c.getString(3) ?: ""
                    val isArchived = c.getInt(4) != 0
                    val status = c.getString(5) ?: "PENDING"
                    val createdRaw = if (c.isNull(6)) 0L else c.getLong(6)
                    tasks.add(
                        PlanTaskRecord(
                            id = id,
                            templateId = templateId,
                            resolvedDateKey = resolvedDateKey,
                            title = title,
                            isArchived = isArchived,
                            status = status,
                            createdAtEpochMs = driftEpochToMs(createdRaw),
                        ),
                    )
                }
            }

            if (tasks.none { !it.isArchived && it.title.isNotBlank() && !isCancellationOrArchiveStatus(it.status) }) {
                return false
            }

            val templates = mutableListOf<PlanTemplateRecord>()
            val tmplQuery = "SELECT id, date_key, task_id, recurrence_rules FROM local_schedule_templates"
            db.rawQuery(tmplQuery, null).use { c ->
                while (c.moveToNext()) {
                    val id = c.getString(0) ?: continue
                    val dateKey = c.getString(1)
                    val taskId = c.getString(2) ?: ""
                    val rulesRaw = c.getString(3)
                    templates.add(
                        PlanTemplateRecord(
                            id = id,
                            dateKey = dateKey,
                            taskId = taskId,
                            recurrenceWeekdays = parseRecurrenceWeekdays(rulesRaw),
                        ),
                    )
                }
            }

            val occurrences = mutableListOf<PlanOccurrenceRecord>()
            val occQuery = "SELECT id, template_id, scheduled_date, status FROM local_schedule_occurrences"
            db.rawQuery(occQuery, null).use { c ->
                while (c.moveToNext()) {
                    val id = c.getString(0) ?: continue
                    val templateId = c.getString(1) ?: continue
                    val schedRaw = if (c.isNull(2)) 0L else c.getLong(2)
                    val status = c.getString(3) ?: "pending"
                    occurrences.add(
                        PlanOccurrenceRecord(
                            id = id,
                            templateId = templateId,
                            scheduledDateUtcEpochMs = driftEpochToMs(schedRaw),
                            status = status,
                        ),
                    )
                }
            }

            return hasValidPlanInRecords(tasks, templates, occurrences, nowWallMs, timeZone)
        } catch (e: Exception) {
            Log.w(TAG, "Offline SQLite unplanned-day query failed: ${e.message}")
            return null
        } finally {
            try {
                db?.close()
            } catch (_: Exception) {}
        }
    }

    /**
     * Evaluates and persists the authoritative offline unplanned-day lockdown state,
     * clearing stale day keys automatically at midnight/before 07:00 AM and caching
     * SQLite results until DB/WAL mtimes or calendar boundaries change.
     */
    fun evaluateAndSyncUnplannedLockdown(
        context: Context,
        prefs: SharedPreferences,
        nowWallMs: Long,
        forceRefresh: Boolean = false,
        timeZone: TimeZone = TimeZone.getDefault(),
    ): UnplannedLockdownDecision {
        val isAuthenticated = prefs.getBoolean(KEY_USER_AUTHENTICATED, false)
        val localCal = Calendar.getInstance(timeZone).apply { timeInMillis = nowWallMs }
        val todayKey = formatLocalDateKey(localCal)
        val isAfterDeadline = localCal.get(Calendar.HOUR_OF_DAY) >= LOCKDOWN_START_HOUR

        if (!isAuthenticated || !isAfterDeadline) {
            val decision = evaluateUnplannedLockdownDecision(
                isAuthenticated = isAuthenticated,
                nowWallMs = nowWallMs,
                hasValidPlanForToday = false,
                timeZone = timeZone,
            )
            synchronized(lockdownCacheLock) {
                cachedDecision = decision
                cachedDbMtime = -2L
                cachedWalMtime = -2L
            }
            persistLockdownStateIfChanged(prefs, active = false, dayKey = null)
            EnforcementAccessibilityService.isTotalLockdownActive = false
            return decision
        }

        val dbFile = getDatabaseFile(context)
        val walFile = File("${dbFile.absolutePath}-wal")
        val dbMtime = if (dbFile.exists()) dbFile.lastModified() else -1L
        val walMtime = if (walFile.exists()) walFile.lastModified() else -1L

        synchronized(lockdownCacheLock) {
            val existing = cachedDecision
            if (!forceRefresh &&
                existing != null &&
                existing.todayDateKey == todayKey &&
                existing.isAuthenticated &&
                existing.isAfterDeadline &&
                cachedDbMtime == dbMtime &&
                cachedWalMtime == walMtime
            ) {
                persistLockdownStateIfChanged(
                    prefs,
                    active = existing.isTotalLockdownActive,
                    dayKey = if (existing.isTotalLockdownActive) todayKey else null,
                )
                EnforcementAccessibilityService.isTotalLockdownActive = existing.isTotalLockdownActive
                return existing
            }
        }

        val hasPlanResult = hasValidPlanInDatabase(context, nowWallMs, timeZone)
        val effectiveHasPlan = if (hasPlanResult != null) {
            hasPlanResult
        } else {
            val persistedForToday = prefs.getString(KEY_TOTAL_LOCKDOWN_DAY_KEY, null) == todayKey &&
                prefs.getBoolean(KEY_TOTAL_LOCKDOWN, false)
            !persistedForToday
        }

        val decision = evaluateUnplannedLockdownDecision(
            isAuthenticated = true,
            nowWallMs = nowWallMs,
            hasValidPlanForToday = effectiveHasPlan,
            timeZone = timeZone,
        )

        synchronized(lockdownCacheLock) {
            if (hasPlanResult != null) {
                cachedDecision = decision
                cachedDbMtime = dbMtime
                cachedWalMtime = walMtime
            }
        }

        persistLockdownStateIfChanged(
            prefs,
            active = decision.isTotalLockdownActive,
            dayKey = if (decision.isTotalLockdownActive) todayKey else null,
        )
        EnforcementAccessibilityService.isTotalLockdownActive = decision.isTotalLockdownActive
        return decision
    }

    private fun persistLockdownStateIfChanged(
        prefs: SharedPreferences,
        active: Boolean,
        dayKey: String?,
    ) {
        val currentActive = prefs.getBoolean(KEY_TOTAL_LOCKDOWN, false)
        val currentDayKey = prefs.getString(KEY_TOTAL_LOCKDOWN_DAY_KEY, null)
        if (currentActive == active && currentDayKey == dayKey) return
        try {
            val editor = prefs.edit().putBoolean(KEY_TOTAL_LOCKDOWN, active)
            if (dayKey != null) {
                editor.putString(KEY_TOTAL_LOCKDOWN_DAY_KEY, dayKey)
            } else {
                editor.remove(KEY_TOTAL_LOCKDOWN_DAY_KEY)
            }
            editor.apply()
        } catch (_: Exception) {}
    }

    fun setUserAuthenticated(context: Context, authenticated: Boolean) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        try {
            val editor = prefs.edit().putBoolean(KEY_USER_AUTHENTICATED, authenticated)
            if (!authenticated) {
                editor.putBoolean(KEY_TOTAL_LOCKDOWN, false)
                    .remove(KEY_TOTAL_LOCKDOWN_DAY_KEY)
            }
            editor.apply()
        } catch (_: Exception) {}

        synchronized(lockdownCacheLock) {
            cachedDecision = null
            cachedDbMtime = -2L
            cachedWalMtime = -2L
        }

        if (!authenticated) {
            EnforcementAccessibilityService.isTotalLockdownActive = false
        } else {
            evaluateAndSyncUnplannedLockdown(
                context = context,
                prefs = prefs,
                nowWallMs = System.currentTimeMillis(),
                forceRefresh = true,
            )
        }
        EnforcementForegroundService.notifyPolicyUpdated(context)
    }

    fun setLockdownStateFromFlutter(context: Context, active: Boolean, dayKey: String?) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val resolvedDayKey = if (active) {
            dayKey?.trim()?.takeIf { it.isNotEmpty() }
                ?: formatLocalDateKey(Calendar.getInstance())
        } else {
            null
        }
        persistLockdownStateIfChanged(prefs, active, resolvedDayKey)
        EnforcementAccessibilityService.isTotalLockdownActive = active
        synchronized(lockdownCacheLock) {
            cachedDecision = null
            cachedDbMtime = -2L
            cachedWalMtime = -2L
        }
        EnforcementForegroundService.notifyPolicyUpdated(context)
    }

    internal fun clearUnplannedLockdownCacheForTests() {
        synchronized(lockdownCacheLock) {
            cachedDecision = null
            cachedDbMtime = -2L
            cachedWalMtime = -2L
        }
    }
}
