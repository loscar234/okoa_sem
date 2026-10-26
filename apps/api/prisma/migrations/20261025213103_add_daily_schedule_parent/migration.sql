-- AlterTable
ALTER TABLE "tasks" ADD COLUMN     "dailyScheduleId" TEXT;

-- CreateTable
CREATE TABLE "daily_schedules" (
    "id" TEXT NOT NULL,
    "userId" TEXT NOT NULL,
    "scheduleNum" INTEGER NOT NULL,
    "title" TEXT NOT NULL,
    "dateKey" TEXT NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "daily_schedules_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "daily_schedules_userId_idx" ON "daily_schedules"("userId");

-- CreateIndex
CREATE UNIQUE INDEX "daily_schedules_userId_dateKey_key" ON "daily_schedules"("userId", "dateKey");

-- AddForeignKey
ALTER TABLE "tasks" ADD CONSTRAINT "tasks_dailyScheduleId_fkey" FOREIGN KEY ("dailyScheduleId") REFERENCES "daily_schedules"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "daily_schedules" ADD CONSTRAINT "daily_schedules_userId_fkey" FOREIGN KEY ("userId") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;
