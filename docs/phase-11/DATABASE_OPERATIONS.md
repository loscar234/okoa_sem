# PostgreSQL Storage & Containerized Operations Guide

**OKOA SEM — Phase 11 Task 4: Database Storage, Migrations & Operations**  
**Version:** 1.0  
**Target Engine:** PostgreSQL 16+ (Alpine) via Docker Compose  
**ORM & Migration Tool:** Prisma ORM 6.19+  

---

## 1. Architecture Overview

OKOA SEM backend persistence is built on PostgreSQL 16+ containerized with Docker Compose, managed through Prisma ORM. The relational model enforces multi-tenant isolation, referential integrity via foreign key cascades, and high-performance delta queries to support offline-first mobile client synchronization.

```
+-------------------------------------------------------------+
|                      NestJS Backend API                     |
|            (PrismaService / Prisma Client v6.19+)           |
+-------------------------------------------------------------+
                              |
                     Port 5432 (TCP)
                              v
+-------------------------------------------------------------+
|               Docker Container: okoa_sem_postgres           |
|                     (postgres:16-alpine)                    |
|                                                             |
|   +-------------------+              +------------------+   |
|   |       users       |<---+         | schedule_        |   |
|   +-------------------+    |         | templates        |   |
|     |               |      |         +------------------+   |
|     v               v      |           |           |        |
|  +-------+     +---------+ |           v           |        |
|  |refresh|     |  tasks  |-+     +-----------+     |        |
|  |_tokens|     +---------+       | schedule_ |<----+        |
|  +-------+       |   |           | occurrences              |
|                  |   |           +-----------+              |
|                  |   |                 |                    |
|                  |   +--------+        |                    |
|                  |            v        v                    |
|                  |       +--------------------+             |
|                  +------>| completion_records |             |
|                          +--------------------+             |
|                                                             |
|   +------------------+               +------------------+   |
|   | override_records |               |    audit_logs    |   |
|   +------------------+               +------------------+   |
+-------------------------------------------------------------+
                              |
                       Persistent Volume
                              v
                   [okoa_sem_postgres_data]
```

---

## 2. Docker Compose Configuration

The container definition is specified at the root `docker-compose.yml` (and mirrored at `apps/api/docker-compose.yml` for nested workflow convenience):

```yaml
services:
  postgres:
    image: postgres:16-alpine
    container_name: okoa_sem_postgres
    restart: unless-stopped
    environment:
      POSTGRES_USER: postgres
      POSTGRES_PASSWORD: postgres
      POSTGRES_DB: okoa_sem
    ports:
      - "5432:5432"
    volumes:
      - postgres_data:/var/lib/postgresql/data
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U postgres -d okoa_sem"]
      interval: 5s
      timeout: 5s
      retries: 5

volumes:
  postgres_data:
    name: okoa_sem_postgres_data
```

### Essential Docker Commands

| Operation | Command |
| :--- | :--- |
| **Start Service** (detached) | `docker compose up -d` |
| **Check Health & Status** | `docker compose ps` |
| **View Live Database Logs** | `docker compose logs -f postgres` |
| **Stop Service** (preserves data) | `docker compose stop` |
| **Tear Down** (preserves data) | `docker compose down` |
| **Tear Down & Erase Data** | `docker compose down -v` |
| **Interactive psql Shell** | `docker exec -it okoa_sem_postgres psql -U postgres -d okoa_sem` |
| **Ping Service Readiness** | `docker exec okoa_sem_postgres pg_isready -U postgres -d okoa_sem` |

---

## 3. Environment & Connection Configuration

Application connections are governed by `DATABASE_URL` in `apps/api/.env` (modeled by `apps/api/.env.example`):

```env
# Database Connection String format:
# postgresql://<USER>:<PASSWORD>@<HOST>:<PORT>/<DATABASE>?schema=<SCHEMA>
DATABASE_URL="postgresql://postgres:postgres@localhost:5432/okoa_sem?schema=public"
```

> [!IMPORTANT]
> Never commit real production credentials to Git. `apps/api/.env` is tracked solely with local development fallback placeholders. In staging and production environments, inject `DATABASE_URL` via environment variables or secret managers (e.g., AWS Secrets Manager, GCP Secret Manager).

---

## 4. Prisma Domain Models & Indexing

The schema in `apps/api/prisma/schema.prisma` defines the complete relational domain:

### 4.1 Enums

- **`TaskType`**: `TIME`, `APPLICATION`, `MOVEMENT`
- **`OccurrenceStatus`**: `PENDING`, `ACTIVE`, `COMPLETED`, `MISSED`, `CANCELLED`
- **`OverrideRecordStatus`**: `ACTIVE`, `EXPIRED`, `CANCELLED`

### 4.2 Core Tables & Models

1. **`users` (`User`)**:
   - Primary user identity: `id` (UUID PK), `email` (Unique), `displayName`, `passwordHash` (bcrypt $\ge 12$ rounds), `createdAt`, `updatedAt`.
2. **`refresh_tokens` (`RefreshToken`)**:
   - Secure token rotation: `id` (UUID PK), `tokenHash` (SHA-256 Unique), `userId` (FK $\rightarrow$ `users.id` CASCADE), `expiresAt`, `revokedAt`, `createdAt`.
   - Index: `[userId]`.
3. **`tasks` (`Task`)**:
   - Task definition: `id` (UUID PK), `userId` (FK $\rightarrow$ `users.id` CASCADE), `title`, `description`, `taskType` (Enum), `targetDurationMinutes`, `targetStepCount`, `allowedPackages` (Text array), `isArchived` (Bool), `version` (Int), `createdAt`, `updatedAt`, `deletedAt` (Soft delete).
   - Indexes: `[userId]`, `[userId, updatedAt]` (sync delta), `[userId, isArchived]`.
4. **`schedule_templates` (`ScheduleTemplate`)**:
   - Recurring template rules: `id` (UUID PK), `userId` (FK), `taskId` (FK nullable $\rightarrow$ `tasks.id` SET NULL), `name`, `startTime` (HH:mm), `endTime` (HH:mm), `daysOfWeek` (Int array), `recurrenceType`, `isActive` (Bool), `version` (Int), `createdAt`, `updatedAt`, `deletedAt`.
   - Indexes: `[userId]`, `[userId, updatedAt]` (sync delta), `[taskId]`, `[userId, isActive]`.
5. **`schedule_occurrences` (`ScheduleOccurrence`)**:
   - Concrete daily scheduled instances: `id` (UUID PK), `templateId` (FK $\rightarrow$ `schedule_templates.id` CASCADE), `userId` (FK), `scheduledDate` (YYYY-MM-DD), `status` (Enum), `version` (Int), `createdAt`, `updatedAt`.
   - Indexes: `[userId]`, `[userId, updatedAt]`, `[templateId]`, `[userId, scheduledDate]`, `[userId, status]`.
6. **`completion_records` (`CompletionRecord`)**:
   - Proof of completion: `id` (UUID PK), `occurrenceId` (FK $\rightarrow$ `schedule_occurrences.id` CASCADE), `taskId` (FK $\rightarrow$ `tasks.id` CASCADE), `userId` (FK), `completedAt`, `proofDetails` (JSONB), `version` (Int), `createdAt`, `updatedAt`.
   - Indexes: `[userId]`, `[userId, updatedAt]`, `[occurrenceId]`, `[taskId]`.
7. **`override_records` (`OverrideRecord`)**:
   - Break-glass & allowance tracking: `id` (UUID PK), `userId` (FK), `occurrenceId` (FK nullable), `taskId` (FK nullable), `createdAt`, `expiresAt`, `localDayKey` (YYYY-MM-DD), `status` (Enum), `isEmergency` (Bool), `reason` (Text), `version` (Int), `updatedAt`.
   - Indexes: `[userId]`, `[userId, updatedAt]`, `[userId, localDayKey]` (allowance quota lookup), `[userId, status]`.
8. **`audit_logs` (`AuditLog`)**:
   - Privacy-safe enforcement telemetry: `id` (UUID PK), `userId` (FK), `eventCategory`, `outcome`, `metadata` (JSONB), `createdAt`.
   - Indexes: `[userId]`, `[userId, createdAt]`, `[eventCategory]`.

---

## 5. Migration Lifecycle & Workflows

Prisma handles versioned migrations under `apps/api/prisma/migrations/`.

### 5.1 Local Development Workflow

When modifying `schema.prisma`:
```bash
cd apps/api

# 1. Ensure PostgreSQL container is running
docker compose up -d

# 2. Create and automatically apply a new migration
npx prisma migrate dev --name <descriptive_change_name>

# 3. Regenerate Prisma Client types
npx prisma generate
```

### 5.2 CI/CD and Production Deployment

In CI test runs or production container startups:
```bash
cd apps/api

# Apply all unapplied versioned migrations without prompting
npx prisma migrate deploy
```

### 5.3 Diagnostic & Health Commands

```bash
# Check if database schema is up-to-date with migration files
npx prisma migrate status

# Reset local development database (DROPS all tables and re-runs migrations from scratch)
npx prisma migrate reset
```

---

## 6. Backup & Disaster Recovery Procedures

To preserve data integrity, execute automated or manual backups regularly.

### 6.1 Creating a Database Backup

#### Plain SQL Format:
```bash
docker exec -t okoa_sem_postgres pg_dump -U postgres okoa_sem > backup_$(date +%Y%m%d_%H%M%S).sql
```
*On Windows PowerShell:*
```powershell
docker exec -t okoa_sem_postgres pg_dump -U postgres okoa_sem | Out-File -Encoding utf8 "backup_$(Get-Date -Format 'yyyyMMdd_HHmmss').sql"
```

#### Compressed Custom Binary Format (Recommended for Production):
```bash
docker exec -t okoa_sem_postgres pg_dump -U postgres -Fc okoa_sem > backup.dump
```

### 6.2 Restoring a Database Backup

#### Restoring from Plain SQL:
```bash
# Ensure target database exists and run SQL import
docker exec -i okoa_sem_postgres psql -U postgres -d okoa_sem < backup.sql
```

#### Restoring from Compressed Binary Format:
```bash
docker exec -i okoa_sem_postgres pg_restore -U postgres -d okoa_sem --clean --if-exists < backup.dump
```

---

## 7. Performance & Maintenance Best Practices

1. **Composite Indexes for Delta Sync**:
   Every syncable table (`tasks`, `schedule_templates`, `schedule_occurrences`, `completion_records`, `override_records`) includes a compound index on `(userId, updatedAt)`. This guarantees $O(\log N)$ performance when mobile clients sync deltas using `updatedAt > :lastSyncedAt`.
2. **JSONB Data Types**:
   `proofDetails` in `completion_records` and `metadata` in `audit_logs` utilize native PostgreSQL `JSONB` for schema flexibility and efficient binary storage.
3. **Database Maintenance**:
   Execute monthly or quarterly vacuuming on high-churn tables:
   ```sql
   VACUUM ANALYZE tasks;
   VACUUM ANALYZE schedule_occurrences;
   VACUUM ANALYZE override_records;
   VACUUM ANALYZE audit_logs;
   ```
