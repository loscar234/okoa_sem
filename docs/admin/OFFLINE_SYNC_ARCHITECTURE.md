# OKOA SEM — Offline Sync Architecture

> **Branch:** `feature/admin-portal-offline-sync`
> **Last Updated:** 2026-11-12
> **Status:** Production-ready (flutter analyze lib: 0 issues, 9/9 migration tests passing)

---

## 1. Overview

OKOA SEM uses an **offline-first** architecture. The mobile app operates fully without network connectivity — task enforcement, schedule evaluation, and the 7:00 AM unplanned-day lockdown are **entirely autonomous** and never depend on backend availability.

When connectivity is restored, a sync engine flushes queued mutations to the backend in durable, idempotent batches.

```
┌─────────────────────────────────────────────────────────┐
│               apps/mobile (Flutter + Drift)             │
│                                                         │
│  User Action → Repository → Local Drift DB              │
│                                │                        │
│                                ▼                        │
│                        LocalSyncQueue                   │
│                        (SQLite outbox)                  │
│                                │                        │
│                                ▼                        │
│                  SyncLifecycleCoordinator               │
│                  (Mutex-guarded sync engine)             │
│                                │                        │
└────────────────────────────────┼────────────────────────┘
                                 │ HTTPS POST /sync/mutations
                                 ▼
┌─────────────────────────────────────────────────────────┐
│               apps/api (NestJS)                         │
│                                                         │
│  SyncController → SyncService                           │
│       │                  │                              │
│       │          SyncProcessedMutation                  │
│       │          (idempotency store)                    │
│       │                  │                              │
│       ▼                  ▼                              │
│  SyncBatchLog ←── Prisma ──→ PostgreSQL                 │
└─────────────────────────────────────────────────────────┘
                                 │
                                 ▼
┌─────────────────────────────────────────────────────────┐
│          Admin Portal Sync Health View                  │
│  /admin/sync/batches  ·  /admin/users/[id]#sync-health  │
└─────────────────────────────────────────────────────────┘
```

---

## 2. Local Database Schema (Drift / SQLite)

**Schema version:** 12 (bumped from 11 in this implementation)

### LocalSyncQueue (outbox table)

```dart
class LocalSyncQueue extends Table {
  TextColumn get id           => text()();          // UUID (mutationId)
  TextColumn get entityType   => text()();          // 'TASK' | 'SCHEDULE' | ...
  TextColumn get action       => text()();          // 'CREATE' | 'UPDATE' | 'DELETE' | 'COMPLETE'
  TextColumn get entityId     => text()();          // Local entity UUID
  TextColumn get payload      => text()();          // JSON-encoded mutation payload
  TextColumn get deviceTimestamp => text()();       // Original event time (ISO-8601 UTC)
  TextColumn get status       => text()            // 'PENDING' | 'SYNCED' | 'FAILED' | 'SKIPPED'
                                   .withDefault(const Constant('PENDING'))();
  IntColumn  get retryCount   => integer()
                                   .withDefault(const Constant(0))();
  TextColumn get lastAttemptAt => text().nullable()();  // ISO-8601 UTC
  TextColumn get lastError    => text().nullable()();
}
```

### LocalRestrictionEvents (anonymized enforcement log)

```dart
class LocalRestrictionEvents extends Table {
  TextColumn get id           => text()();          // UUID
  TextColumn get taskId       => text().nullable()();
  TextColumn get eventType    => text()();          // 'TASK_LOCKED' | 'UNPLANNED_DAY_LOCKDOWN' | ...
  TextColumn get outcome      => text()();          // 'BLOCKED' | 'OVERRIDDEN' | 'RELEASED'
  TextColumn get reason       => text().nullable()();
  TextColumn get occurredAt   => text()();          // Device timestamp (ISO-8601 UTC)
  BoolColumn get synced       => boolean()
                                   .withDefault(const Constant(false))();
}
```

> **Privacy:** `LocalRestrictionEvents` contains only task-scoped enforcement events. No unrestricted browsing history is recorded.

---

## 3. Mutation Types

| `entityType` | `action` | Triggered by |
|---|---|---|
| `TASK` | `CREATE` | New task created |
| `TASK` | `UPDATE` | Task edited |
| `TASK` | `DELETE` | Task deleted |
| `TASK` | `COMPLETE` | Task marked complete |
| `SCHEDULE` | `CREATE` | New schedule created |
| `SCHEDULE` | `UPDATE` | Schedule updated |
| `SCHEDULE` | `DELETE` | Schedule deleted |
| `OVERRIDE` | `CREATE` | Override requested (payment initiated) |
| `MOVEMENT_SESSION` | `CREATE` | Movement session recorded |
| `RESTRICTION_EVENT` | `CREATE` | Enforcement event occurred |

---

## 4. Sync Trigger Points

`SyncLifecycleCoordinator` registers four trigger sources:

| Trigger | Mechanism | Implementation |
|---|---|---|
| Connectivity restored | `connectivity_plus` stream listener | `connectivityService.onConnectivityChanged` |
| App resumed from background | `WidgetsBindingObserver.didChangeAppLifecycleState` | `AppLifecycleState.resumed` |
| App cold start | Startup sequence in `main.dart` | Called after DB init |
| Background periodic | WorkManager (15-min interval) | `workmanager` package |

### Mutex Lock

```dart
// SyncLifecycleCoordinator
final _syncMutex = Mutex();

Future<void> triggerSync() async {
  if (_syncMutex.isLocked) return;  // Skip if sync already in progress
  await _syncMutex.protect(() async {
    await _syncCoordinatorService.syncPendingMutations();
  });
}
```

This prevents concurrent sync attempts regardless of which trigger fires.

---

## 5. Outbox Pattern — Repository Integration

Every repository that creates or modifies local data calls `queueMutation()` **after** a successful local DB write:

```dart
// Example: LocalTaskRepositoryImpl
Future<void> createTask(Task task) async {
  await _db.into(_db.localTasks).insert(task.toCompanion());
  await _syncQueue.queueMutation(
    entityType: 'TASK',
    action: 'CREATE',
    entityId: task.id,
    payload: task.toJson(),
    deviceTimestamp: DateTime.now().toUtc().toIso8601String(),
  );
}
```

**Repositories wired:**

- `LocalTaskRepositoryImpl`
- `LocalScheduleRepositoryImpl`
- `LocalOverrideRepositoryImpl`
- `LocalMovementSessionRepositoryImpl`

---

## 6. Sync Request / Response

### Request: `POST /sync/mutations`

```typescript
interface SyncRequestDto {
  mutations: MutationDto[];
  deviceId:  string;
}

interface MutationDto {
  mutationId:      string;    // UUID (idempotency key)
  entityType:      string;
  action:          string;
  entityId:        string;
  payload:         unknown;
  deviceTimestamp: string;    // Original event time (UTC ISO-8601)
}
```

### Response

```typescript
interface SyncResponseDto {
  accepted:  string[];   // mutationIds successfully processed
  rejected:  SyncRejection[];
  serverReceivedAt:  string;   // Backend receipt timestamp
  serverProcessedAt: string;   // Backend processing completion timestamp
}

interface SyncRejection {
  mutationId: string;
  reason:     string;
}
```

---

## 7. Idempotency

### Server-side deduplication

```typescript
// SyncService.processMutation()
const existing = await this.prisma.syncProcessedMutation.findUnique({
  where: { mutationId: dto.mutationId },
});
if (existing) {
  // Already processed — return accepted without re-applying
  return { accepted: true, skipped: true };
}
// ... apply mutation ...
await this.prisma.syncProcessedMutation.create({
  data: { mutationId: dto.mutationId, processedAt: new Date() },
});
```

The `SyncProcessedMutation` table acts as a **permanent idempotency store**. Re-delivered mutations (network retry after partial failure) are safely skipped.

---

## 8. Partial Batch Success

Mutations within a batch are processed **independently**:

```typescript
for (const mutation of batch) {
  try {
    const result = await this.processMutation(mutation);
    accepted.push(mutation.mutationId);
  } catch (err) {
    rejected.push({ mutationId: mutation.mutationId, reason: err.message });
  }
}
// Return partial results — do not abort entire batch on single failure
return { accepted, rejected, serverReceivedAt, serverProcessedAt };
```

The mobile client marks each mutation individually:
- `accepted` → status = `SYNCED`
- `rejected` → status = `FAILED`, increment `retryCount`, record `lastError`

---

## 9. Timestamp Preservation

Three distinct timestamps are tracked at every layer:

| Timestamp | Meaning | Stored in |
|---|---|---|
| `deviceTimestamp` | When the event occurred on the user's device | `MutationDto.deviceTimestamp`, `LocalSyncQueue.deviceTimestamp` |
| `serverReceivedAt` | When the backend received the sync request | `SyncResponseDto.serverReceivedAt`, `SyncBatchLog.receivedAt` |
| `serverProcessedAt` | When the backend finished processing | `SyncResponseDto.serverProcessedAt`, `SyncBatchLog.processedAt` |

> **Rule:** A scheduled timestamp is **never** presented as an actual event timestamp. Admin portal task detail pages show `scheduledStart`, `scheduledEnd`, and `actualCompletedAt` in separate columns.

---

## 10. Payment Safety

**Authoritative rule:** Locally queued override payment mutations are **never** treated as confirmed.

```
Mobile App                    Backend                    Daraja (Safaricom)
    │                            │                              │
    │  OVERRIDE CREATE mutation  │                              │
    │ ─────────────────────────► │                              │
    │                            │  STK Push                    │
    │                            │ ────────────────────────────►│
    │                            │                              │
    │                            │  Payment callback (CONFIRMED)│
    │                            │ ◄────────────────────────────│
    │                            │                              │
    │  SyncResponse (accepted)   │  PaymentTransaction.status   │
    │ ◄───────────────────────── │  = CONFIRMED                 │
    │                            │                              │
```

- The mobile app marks the override mutation as `SYNCED` only after `accepted` is returned.
- The app **never** unlocks enforcement based on a locally queued payment.
- Enforcement release only happens after the backend confirms (via callback) and returns an authoritative override record in the next sync response.

---

## 11. Android Enforcement Independence

The 7:00 AM unplanned-day lockdown and all task-enforcement behaviours are implemented natively in the Android `AccessibilityService`:

- **No network calls** during enforcement decisions.
- **No backend dependency** — enforcement works in airplane mode.
- Enforcement state is read from the local Drift SQLite database only.
- Payment overrides are applied only after the **local database** receives a confirmed override record from the backend.

---

## 12. Sync Health in Admin Portal

Administrators can inspect sync health per-user at:

- `/admin/sync/batches` — recent batch logs (outcome, duration, mutation counts, errors)
- `/admin/sync/queue-health` — per-user pending mutation counts (high values indicate sync failures)
- `/admin/users/[id]#sync-health` — tabbed sync health view on the user profile page

**`SyncBatchLog` fields:**

```typescript
{
  id:              string;
  userId:          string;
  deviceId:        string;
  mutationCount:   number;
  acceptedCount:   number;
  rejectedCount:   number;
  outcome:         SyncBatchOutcome; // SUCCESS | PARTIAL | FAILED
  receivedAt:      DateTime;
  processedAt:     DateTime;
  durationMs:      number;
  firstError:      string | null;
}
```

---

## 13. Schema Migration Guard (v12)

The v12 migration block adds columns to `local_sync_queue`. Because databases upgrading from v1–v6 do not have the `local_sync_queue` table yet, `addColumn` calls are guarded:

```dart
if (from < 12) {
  // Create LocalRestrictionEvents table (always safe — new table)
  await m.createTable(localRestrictionEvents);

  // Only add columns if local_sync_queue already exists (created in v7)
  if (from >= 7) {
    await m.addColumn(localSyncQueue, localSyncQueue.retryCount);
    await m.addColumn(localSyncQueue, localSyncQueue.lastAttemptAt);
    await m.addColumn(localSyncQueue, localSyncQueue.lastError);
    await m.addColumn(localSyncQueue, localSyncQueue.status);
  }
}
```

---

## 14. Files Created / Modified

### Mobile (`apps/mobile/lib/features/sync/`)

| File | Purpose |
|---|---|
| `data/models/sync_mutation.dart` | `SyncMutation` model (mutationId, deviceTimestamp) |
| `data/models/sync_request_dto.dart` | Serializable sync batch request |
| `data/models/sync_response_dto.dart` | Per-mutation accepted/rejected response |
| `data/services/sync_coordinator_service.dart` | Core flush logic, retry logic |
| `presentation/services/sync_lifecycle_coordinator.dart` | Trigger management (connectivity, lifecycle, WorkManager) |

### Backend (`apps/api/src/sync/`)

| File | Purpose |
|---|---|
| `sync.controller.ts` | `POST /sync/mutations` endpoint |
| `sync.service.ts` | Idempotency check, partial batch processing, SyncBatchLog |
| `dto/mutation.dto.ts` | `MutationDto` with `mutationId`, `deviceTimestamp` |
| `dto/sync-request.dto.ts` | Batch wrapper |
| `dto/sync-response.dto.ts` | Partial success response |

### Database Migration

| File | Purpose |
|---|---|
| `prisma/migrations/20261112080130_add_admin_portal_and_sync_telemetry/migration.sql` | Adds `SyncProcessedMutation`, `SyncBatchLog`; extends `User` with sync telemetry fields |
