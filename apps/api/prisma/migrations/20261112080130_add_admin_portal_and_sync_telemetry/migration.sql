-- CreateEnum
CREATE TYPE "UserRole" AS ENUM ('STUDENT', 'ADMIN');

-- CreateEnum
CREATE TYPE "AccountStatus" AS ENUM ('ACTIVE', 'SUSPENDED');

-- CreateEnum
CREATE TYPE "RestrictionEventType" AS ENUM ('TASK_BLOCK', 'MOVEMENT_GATE', 'UNPLANNED_LOCKDOWN');

-- CreateEnum
CREATE TYPE "RestrictionOutcome" AS ENUM ('ACTIVATED', 'RELEASED', 'OVERRIDDEN', 'EXPIRED');

-- CreateEnum
CREATE TYPE "SyncBatchOutcome" AS ENUM ('SUCCESS', 'PARTIAL', 'FAILED');

-- AlterTable
ALTER TABLE "payment_transactions" ADD COLUMN     "confirmedAt" TIMESTAMP(3);

-- AlterTable
ALTER TABLE "users" ADD COLUMN     "failedLoginAttempts" INTEGER NOT NULL DEFAULT 0,
ADD COLUMN     "lastLoginAt" TIMESTAMP(3),
ADD COLUMN     "lastReportedPendingCount" INTEGER NOT NULL DEFAULT 0,
ADD COLUMN     "lastSyncAttemptAt" TIMESTAMP(3),
ADD COLUMN     "lastSyncStatus" TEXT,
ADD COLUMN     "lastSyncSuccessAt" TIMESTAMP(3),
ADD COLUMN     "lockedUntil" TIMESTAMP(3),
ADD COLUMN     "role" "UserRole" NOT NULL DEFAULT 'STUDENT',
ADD COLUMN     "status" "AccountStatus" NOT NULL DEFAULT 'ACTIVE';

-- CreateTable
CREATE TABLE "admin_sessions" (
    "id" TEXT NOT NULL,
    "adminUserId" TEXT NOT NULL,
    "tokenHash" TEXT NOT NULL,
    "csrfToken" TEXT NOT NULL,
    "ipAddress" TEXT,
    "userAgent" TEXT,
    "expiresAt" TIMESTAMP(3) NOT NULL,
    "revokedAt" TIMESTAMP(3),
    "lastActiveAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "admin_sessions_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "admin_audit_logs" (
    "id" TEXT NOT NULL,
    "actorAdminId" TEXT,
    "actorEmail" TEXT NOT NULL,
    "action" TEXT NOT NULL,
    "targetType" TEXT NOT NULL,
    "targetId" TEXT,
    "outcome" TEXT NOT NULL,
    "ipAddress" TEXT,
    "userAgent" TEXT,
    "metadata" JSONB NOT NULL DEFAULT '{}',
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "admin_audit_logs_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "restriction_events" (
    "id" TEXT NOT NULL,
    "userId" TEXT NOT NULL,
    "taskId" TEXT,
    "occurrenceId" TEXT,
    "overrideRecordId" TEXT,
    "eventType" "RestrictionEventType" NOT NULL,
    "outcome" "RestrictionOutcome" NOT NULL,
    "reason" TEXT NOT NULL,
    "restrictedCount" INTEGER NOT NULL DEFAULT 0,
    "localDayKey" TEXT,
    "occurredAt" TIMESTAMP(3) NOT NULL,
    "receivedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "metadata" JSONB NOT NULL DEFAULT '{}',

    CONSTRAINT "restriction_events_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "sync_processed_mutations" (
    "id" TEXT NOT NULL,
    "userId" TEXT NOT NULL,
    "entityType" TEXT NOT NULL,
    "entityId" TEXT NOT NULL,
    "action" TEXT NOT NULL,
    "status" TEXT NOT NULL,
    "processedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "sync_processed_mutations_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "sync_batch_logs" (
    "id" TEXT NOT NULL,
    "batchId" TEXT NOT NULL,
    "userId" TEXT NOT NULL,
    "receivedCount" INTEGER NOT NULL,
    "acceptedCount" INTEGER NOT NULL DEFAULT 0,
    "duplicateCount" INTEGER NOT NULL DEFAULT 0,
    "conflictCount" INTEGER NOT NULL DEFAULT 0,
    "rejectedCount" INTEGER NOT NULL DEFAULT 0,
    "outcome" "SyncBatchOutcome" NOT NULL,
    "errorSummary" TEXT,
    "reportedPendingCount" INTEGER,
    "receivedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "processedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "sync_batch_logs_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE UNIQUE INDEX "admin_sessions_tokenHash_key" ON "admin_sessions"("tokenHash");

-- CreateIndex
CREATE INDEX "admin_sessions_adminUserId_idx" ON "admin_sessions"("adminUserId");

-- CreateIndex
CREATE INDEX "admin_sessions_expiresAt_idx" ON "admin_sessions"("expiresAt");

-- CreateIndex
CREATE INDEX "admin_audit_logs_actorAdminId_idx" ON "admin_audit_logs"("actorAdminId");

-- CreateIndex
CREATE INDEX "admin_audit_logs_action_idx" ON "admin_audit_logs"("action");

-- CreateIndex
CREATE INDEX "admin_audit_logs_targetType_targetId_idx" ON "admin_audit_logs"("targetType", "targetId");

-- CreateIndex
CREATE INDEX "admin_audit_logs_createdAt_idx" ON "admin_audit_logs"("createdAt");

-- CreateIndex
CREATE INDEX "restriction_events_userId_idx" ON "restriction_events"("userId");

-- CreateIndex
CREATE INDEX "restriction_events_userId_occurredAt_idx" ON "restriction_events"("userId", "occurredAt");

-- CreateIndex
CREATE INDEX "restriction_events_eventType_outcome_idx" ON "restriction_events"("eventType", "outcome");

-- CreateIndex
CREATE INDEX "restriction_events_occurredAt_idx" ON "restriction_events"("occurredAt");

-- CreateIndex
CREATE INDEX "restriction_events_taskId_idx" ON "restriction_events"("taskId");

-- CreateIndex
CREATE INDEX "sync_processed_mutations_userId_processedAt_idx" ON "sync_processed_mutations"("userId", "processedAt");

-- CreateIndex
CREATE INDEX "sync_processed_mutations_entityType_entityId_idx" ON "sync_processed_mutations"("entityType", "entityId");

-- CreateIndex
CREATE UNIQUE INDEX "sync_batch_logs_batchId_key" ON "sync_batch_logs"("batchId");

-- CreateIndex
CREATE INDEX "sync_batch_logs_userId_receivedAt_idx" ON "sync_batch_logs"("userId", "receivedAt");

-- CreateIndex
CREATE INDEX "sync_batch_logs_outcome_receivedAt_idx" ON "sync_batch_logs"("outcome", "receivedAt");

-- CreateIndex
CREATE INDEX "payment_transactions_status_createdAt_idx" ON "payment_transactions"("status", "createdAt");

-- CreateIndex
CREATE INDEX "payment_transactions_confirmedAt_idx" ON "payment_transactions"("confirmedAt");

-- CreateIndex
CREATE INDEX "schedule_occurrences_status_createdAt_idx" ON "schedule_occurrences"("status", "createdAt");

-- CreateIndex
CREATE INDEX "users_role_status_idx" ON "users"("role", "status");

-- CreateIndex
CREATE INDEX "users_createdAt_idx" ON "users"("createdAt");

-- AddForeignKey
ALTER TABLE "admin_sessions" ADD CONSTRAINT "admin_sessions_adminUserId_fkey" FOREIGN KEY ("adminUserId") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "restriction_events" ADD CONSTRAINT "restriction_events_userId_fkey" FOREIGN KEY ("userId") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "sync_processed_mutations" ADD CONSTRAINT "sync_processed_mutations_userId_fkey" FOREIGN KEY ("userId") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "sync_batch_logs" ADD CONSTRAINT "sync_batch_logs_userId_fkey" FOREIGN KEY ("userId") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;
