/*
  Warnings:

  - You are about to drop the column `taskId` on the `schedule_templates` table. All the data in the column will be lost.
  - You are about to drop the column `dailyScheduleId` on the `tasks` table. All the data in the column will be lost.
  - You are about to drop the `daily_schedules` table. If the table is not empty, all the data it contains will be lost.

*/
-- DropForeignKey
ALTER TABLE "daily_schedules" DROP CONSTRAINT "daily_schedules_userId_fkey";

-- DropForeignKey
ALTER TABLE "schedule_templates" DROP CONSTRAINT "schedule_templates_taskId_fkey";

-- DropForeignKey
ALTER TABLE "tasks" DROP CONSTRAINT "tasks_dailyScheduleId_fkey";

-- DropIndex
DROP INDEX "schedule_templates_taskId_idx";

-- AlterTable
ALTER TABLE "payment_transactions" ADD COLUMN     "taskId" TEXT;

-- AlterTable
ALTER TABLE "schedule_templates" DROP COLUMN "taskId";

-- AlterTable
ALTER TABLE "tasks" DROP COLUMN "dailyScheduleId",
ADD COLUMN     "templateId" TEXT;

-- DropTable
DROP TABLE "daily_schedules";

-- CreateIndex
CREATE INDEX "tasks_templateId_idx" ON "tasks"("templateId");

-- AddForeignKey
ALTER TABLE "tasks" ADD CONSTRAINT "tasks_templateId_fkey" FOREIGN KEY ("templateId") REFERENCES "schedule_templates"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "payment_transactions" ADD CONSTRAINT "payment_transactions_taskId_fkey" FOREIGN KEY ("taskId") REFERENCES "tasks"("id") ON DELETE SET NULL ON UPDATE CASCADE;
