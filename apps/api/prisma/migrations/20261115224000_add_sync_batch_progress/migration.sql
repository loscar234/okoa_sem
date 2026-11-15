-- Additive synchronization progress telemetry. Existing batch rows remain completed
-- and no user data is removed or rewritten.
CREATE TYPE "SyncBatchStatus" AS ENUM ('IN_PROGRESS', 'COMPLETED', 'PARTIAL_SUCCESS', 'FAILED');

ALTER TABLE "sync_batch_logs"
  ALTER COLUMN "outcome" DROP NOT NULL,
  ADD COLUMN "status" "SyncBatchStatus" NOT NULL DEFAULT 'COMPLETED',
  ADD COLUMN "startedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  ADD COLUMN "updatedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  ADD COLUMN "completedAt" TIMESTAMP(3),
  ADD COLUMN "totalItems" INTEGER NOT NULL DEFAULT 0,
  ADD COLUMN "processedItems" INTEGER NOT NULL DEFAULT 0,
  ADD COLUMN "successfulItems" INTEGER NOT NULL DEFAULT 0,
  ADD COLUMN "failedItems" INTEGER NOT NULL DEFAULT 0,
  ADD COLUMN "currentStage" TEXT;

CREATE INDEX "sync_batch_logs_status_updatedAt_idx"
  ON "sync_batch_logs"("status", "updatedAt");
