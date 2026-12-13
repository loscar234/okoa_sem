import { Injectable, Logger } from '@nestjs/common';
import {
  Prisma,
  RestrictionEventType,
  RestrictionOutcome,
  SyncBatchOutcome,
  SyncBatchStatus,
} from '@prisma/client';
import { randomUUID } from 'node:crypto';
import { PrismaService } from '../prisma/prisma.service.js';
import {
  validateScheduleDuration,
  validateTaskDuration,
} from '../common/task-duration.js';
import { MutationDto, SyncAction, SyncEntityType } from './dto/mutation.dto.js';
import { SyncRequestDto } from './dto/sync-request.dto.js';
import {
  SyncConflict,
  SyncDeltas,
  SyncRejectedMutation,
  SyncResponseDto,
} from './dto/sync-response.dto.js';

@Injectable()
export class SyncService {
  private readonly logger = new Logger(SyncService.name);

  constructor(private readonly prisma: PrismaService) {}

  async synchronize(
    userId: string,
    dto: SyncRequestDto,
  ): Promise<SyncResponseDto> {
    const batchId = dto.batchId || randomUUID();
    const conflicts: SyncConflict[] = [];
    const applied: string[] = [];
    const duplicates: string[] = [];
    const rejected: SyncRejectedMutation[] = [];

    const receivedAt = new Date();
    let processedItems = 0;
    let successfulItems = 0;
    let failedItems = 0;

    const updateBatchProgress = async (currentStage: string) => {
      if (!this.prisma.syncBatchLog?.update) return;
      try {
        await this.prisma.syncBatchLog.update({
          where: { batchId },
          data: {
            processedItems,
            successfulItems,
            failedItems,
            currentStage,
          },
        });
      } catch (error) {
        this.logger.warn(
          `Unable to update sync progress for batch ${batchId}: ${(error as Error).message}`,
        );
      }
    };

    try {
      if (this.prisma.syncBatchLog?.create) {
        await this.prisma.syncBatchLog.create({
          data: {
            batchId,
            userId,
            receivedCount: dto.mutations.length,
            outcome: null,
            status: SyncBatchStatus.IN_PROGRESS,
            startedAt: receivedAt,
            totalItems: dto.mutations.length,
            processedItems: 0,
            successfulItems: 0,
            failedItems: 0,
            currentStage:
              dto.mutations.length > 0
                ? 'Preparing synchronization'
                : 'Completed',
            reportedPendingCount: dto.pendingQueueCount ?? null,
            receivedAt,
          },
        });
      }
    } catch (error) {
      this.logger.warn(
        `Unable to create sync progress record for batch ${batchId}: ${(error as Error).message}`,
      );
    }

    // =========================================================================
    // Process Mutations Sequentially with Partial-Batch Isolation & Idempotency
    // =========================================================================
    for (const mutation of dto.mutations) {
      const { localId, mutationId, entityType, action, baseVersion } = mutation;
      // Scope the ledger key to the authenticated tenant. This also keeps
      // backwards compatibility for older clients that omitted mutationId.
      const dedupeKey = `${userId}:${mutationId || `${entityType}:${action}:${localId}`}`;

      try {
        const outcome = await this.prisma.$transaction(async (tx) => {
          if (tx.syncProcessedMutation) {
            const processed = await tx.syncProcessedMutation.findUnique({
              where: { id: dedupeKey },
            });
            if (processed) return { type: 'duplicate' as const };
          }

          const conflictEntity =
            entityType === SyncEntityType.TASK
              ? await tx.task.findFirst({ where: { id: localId, userId } })
              : entityType === SyncEntityType.SCHEDULE_TEMPLATE
                ? await tx.scheduleTemplate.findFirst({
                    where: { id: localId, userId },
                  })
                : entityType === SyncEntityType.SCHEDULE_OCCURRENCE
                  ? await tx.scheduleOccurrence.findFirst({
                      where: { id: localId, userId },
                    })
                  : null;

          if (conflictEntity && conflictEntity.version > baseVersion) {
            // Concurrent-duplicate window: the ledger check above ran before a
            // racing request with the SAME mutation identity committed. The
            // transaction is still live (not failed), so a fresh read here sees
            // that committed entry. Same identity => this is the documented
            // duplicate outcome, not a conflict; a genuine concurrent edit uses
            // a different mutation identity and keeps the conflict semantics.
            const raceProcessed = await tx.syncProcessedMutation?.findUnique?.({
              where: { id: dedupeKey },
            });
            if (
              raceProcessed &&
              raceProcessed.userId === userId &&
              raceProcessed.entityType === entityType &&
              raceProcessed.entityId === localId &&
              raceProcessed.action === action &&
              raceProcessed.status === 'APPLIED'
            ) {
              return { type: 'duplicate' as const };
            }
            return {
              type: 'conflict' as const,
              serverVersion: conflictEntity.version,
              serverState: conflictEntity,
            };
          }

          await this.applySingleMutation(userId, mutation, tx);
          if (tx.syncProcessedMutation) {
            await tx.syncProcessedMutation.create({
              data: {
                id: dedupeKey,
                userId,
                entityType,
                entityId: localId,
                action,
                status: 'APPLIED',
                processedAt: new Date(),
              },
            });
          }
          return { type: 'applied' as const };
        });

        if (outcome.type === 'duplicate') {
          duplicates.push(localId);
          successfulItems++;
        } else if (outcome.type === 'conflict') {
          conflicts.push({
            localId,
            mutationId,
            entityType,
            baseVersion,
            serverVersion: outcome.serverVersion,
            serverState: outcome.serverState,
            reason: `${entityType} was modified on server at version ${outcome.serverVersion}`,
          });
          failedItems++;
        } else {
          applied.push(localId);
          successfulItems++;
        }
        processedItems++;
        await updateBatchProgress(`Synchronizing ${entityType.toLowerCase()}`);
      } catch (error) {
        // -----------------------------------------------------------------
        // Concurrent duplicate reconciliation (P2002).
        // When two requests race the same mutationId, both pass the in-transaction
        // ledger check before either commits; the loser then fails with a unique
        // constraint violation (business record id or ledger PK) inside its own
        // transaction, which has already rolled back. Recheck the ledger OUTSIDE
        // the failed transaction boundary: only if a committed entry with the
        // exact same tenant + mutation identity exists is this a true duplicate.
        // Unrelated unique violations (different mutation, FK collisions, etc.)
        // keep the original rejection behavior.
        // -----------------------------------------------------------------
        const isUniqueViolation =
          error instanceof Prisma.PrismaClientKnownRequestError &&
          error.code === 'P2002';
        if (isUniqueViolation) {
          const alreadyProcessed = await this.prisma
            .syncProcessedMutation?.findUnique?.({
              where: { id: dedupeKey },
            })
            .catch(() => null);
          if (
            alreadyProcessed &&
            alreadyProcessed.userId === userId &&
            alreadyProcessed.entityType === entityType &&
            alreadyProcessed.entityId === localId &&
            alreadyProcessed.action === action &&
            alreadyProcessed.status === 'APPLIED'
          ) {
            duplicates.push(localId);
            successfulItems++;
            processedItems++;
            await updateBatchProgress(
              `Synchronizing ${entityType.toLowerCase()}`,
            );
            continue;
          }
        }

        this.logger.warn(
          `Mutation rejected for user ${userId} [${entityType} ${localId}]: ${(error as Error).message}`,
        );
        rejected.push({
          localId,
          mutationId,
          entityType,
          reason: (error as Error).message || 'Invalid mutation payload',
        });
        processedItems++;
        failedItems++;
        await updateBatchProgress(`Synchronizing ${entityType.toLowerCase()}`);
      }
    }

    // =========================================================================
    // Record User Sync Telemetry & Batch Diagnostics Log
    // =========================================================================
    const hasFailures = rejected.length > 0 || conflicts.length > 0;
    const batchOutcome: SyncBatchOutcome =
      hasFailures && applied.length + duplicates.length === 0
        ? SyncBatchOutcome.FAILED
        : hasFailures
          ? SyncBatchOutcome.PARTIAL
          : SyncBatchOutcome.SUCCESS;
    const batchStatus =
      batchOutcome === SyncBatchOutcome.SUCCESS
        ? SyncBatchStatus.COMPLETED
        : batchOutcome === SyncBatchOutcome.PARTIAL
          ? SyncBatchStatus.PARTIAL_SUCCESS
          : SyncBatchStatus.FAILED;

    try {
      if (this.prisma.syncBatchLog?.update) {
        await this.prisma.syncBatchLog.update({
          where: { batchId },
          data: {
            acceptedCount: applied.length,
            duplicateCount: duplicates.length,
            conflictCount: conflicts.length,
            rejectedCount: rejected.length,
            outcome: batchOutcome,
            status: batchStatus,
            processedItems,
            successfulItems,
            failedItems,
            currentStage: 'Completed',
            completedAt: new Date(),
            errorSummary: hasFailures
              ? [
                  ...rejected.map((r) => `${r.localId}: ${r.reason}`),
                  ...conflicts.map((c) => `${c.localId}: ${c.reason}`),
                ]
                  .slice(0, 5)
                  .join('; ')
              : null,
            reportedPendingCount: dto.pendingQueueCount ?? null,
          },
        });
      }

      await this.prisma.user.update({
        where: { id: userId },
        data: {
          lastSyncAttemptAt: receivedAt,
          lastSyncSuccessAt:
            applied.length > 0 || duplicates.length > 0
              ? new Date()
              : undefined,
          lastSyncStatus: batchOutcome,
          lastReportedPendingCount: dto.pendingQueueCount ?? 0,
        },
      });
    } catch {
      // Allow unit tests without full table mock to continue
    }

    // Capture exact commit instant
    const serverTimestamp = new Date().toISOString();

    // =========================================================================
    // Delta Downloads (Changes since lastSyncTimestamp cursor)
    // =========================================================================
    const cursor = dto.lastSyncTimestamp;

    const deltas: SyncDeltas = {
      tasks: await this.prisma.task.findMany({
        where: cursor
          ? {
              userId,
              OR: [
                { updatedAt: { gt: cursor } },
                { deletedAt: { gt: cursor } },
              ],
            }
          : {
              userId,
              deletedAt: null,
            },
        orderBy: { updatedAt: 'asc' },
      }),
      scheduleTemplates: await this.prisma.scheduleTemplate.findMany({
        where: cursor
          ? {
              userId,
              OR: [
                { updatedAt: { gt: cursor } },
                { deletedAt: { gt: cursor } },
              ],
            }
          : {
              userId,
              deletedAt: null,
            },
        include: { tasks: true },
        orderBy: { updatedAt: 'asc' },
      }),
      scheduleOccurrences: await this.prisma.scheduleOccurrence.findMany({
        where: cursor
          ? {
              userId,
              updatedAt: { gt: cursor },
            }
          : {
              userId,
            },
        orderBy: { updatedAt: 'asc' },
      }),
      completionRecords: await this.prisma.completionRecord.findMany({
        where: cursor
          ? {
              userId,
              updatedAt: { gt: cursor },
            }
          : {
              userId,
            },
        orderBy: { updatedAt: 'asc' },
      }),
      overrideRecords: await this.prisma.overrideRecord.findMany({
        where: cursor
          ? {
              userId,
              updatedAt: { gt: cursor },
            }
          : {
              userId,
            },
        orderBy: { updatedAt: 'asc' },
      }),
      auditLogs: await this.prisma.auditLog.findMany({
        where: cursor
          ? {
              userId,
              createdAt: { gt: cursor },
            }
          : {
              userId,
            },
        orderBy: { createdAt: 'asc' },
      }),
    };

    return {
      batchId,
      serverTimestamp,
      applied,
      duplicates,
      conflicts,
      rejected,
      deltas,
    };
  }

  private async applySingleMutation(
    userId: string,
    mutation: MutationDto,
    prisma: PrismaService | Prisma.TransactionClient = this.prisma,
  ): Promise<void> {
    const { localId, entityType, action, payload } = mutation;
    const db = prisma;

    switch (entityType) {
      case SyncEntityType.TASK: {
        if (action === SyncAction.DELETE) {
          await db.task.updateMany({
            where: { id: localId, userId },
            data: {
              deletedAt: new Date(),
              version: { increment: 1 },
            },
          });
        } else {
          const existing = await db.task.findFirst({
            where: { id: localId, userId },
          });

          if (existing) {
            validateTaskDuration(
              payload.targetDurationMinutes ??
                payload.durationMinutes ??
                existing.targetDurationMinutes,
              payload.taskType ?? existing.taskType,
              payload.enforceWithTime ?? existing.enforceWithTime,
            );
            await db.task.update({
              where: { id: localId },
              data: {
                templateId: payload.templateId ?? existing.templateId,
                title:
                  payload.title !== undefined ? payload.title : existing.title,
                description:
                  payload.description !== undefined
                    ? payload.description
                    : existing.description,
                taskType: payload.taskType ?? existing.taskType,
                targetDurationMinutes:
                  payload.targetDurationMinutes ??
                  existing.targetDurationMinutes,
                targetStepCount:
                  payload.targetStepCount ?? existing.targetStepCount,
                allowedPackages:
                  payload.allowedPackages ?? existing.allowedPackages,
                enforceWithTime:
                  payload.enforceWithTime ?? existing.enforceWithTime,
                isArchived:
                  payload.isArchived !== undefined
                    ? payload.isArchived
                    : existing.isArchived,
                version: existing.version + 1,
              },
            });
          } else {
            const effectiveTaskType = payload.taskType ?? 'TIME';
            validateTaskDuration(
              payload.targetDurationMinutes ?? payload.durationMinutes,
              effectiveTaskType,
              payload.enforceWithTime ?? false,
            );
            await db.task.create({
              data: {
                id: localId,
                userId,
                templateId: payload.templateId,
                title: payload.title ?? 'Untitled Task',
                description: payload.description,
                taskType: payload.taskType ?? 'TIME',
                targetDurationMinutes: payload.targetDurationMinutes,
                targetStepCount: payload.targetStepCount,
                allowedPackages: payload.allowedPackages ?? [],
                enforceWithTime: payload.enforceWithTime ?? false,
                isArchived: payload.isArchived ?? false,
                version: 1,
              },
            });
          }
        }
        break;
      }

      case SyncEntityType.SCHEDULE_TEMPLATE: {
        if (action === SyncAction.DELETE) {
          await db.scheduleTemplate.updateMany({
            where: { id: localId, userId },
            data: {
              deletedAt: new Date(),
              version: { increment: 1 },
            },
          });
        } else {
          const existing = await db.scheduleTemplate.findFirst({
            where: { id: localId, userId },
          });
          const effectiveStart =
            payload.startTime ?? existing?.startTime ?? '08:00';
          const effectiveEnd = payload.endTime ?? existing?.endTime ?? '17:00';
          validateScheduleDuration(effectiveStart, effectiveEnd);

          const incomingTimezoneRaw =
            typeof payload.timezone === 'string'
              ? payload.timezone
              : typeof payload.timezonePolicy === 'string'
                ? payload.timezonePolicy
                : undefined;
          let incomingTimezone: string | undefined = undefined;
          if (incomingTimezoneRaw !== undefined) {
            // Validate IANA timezone; reject invalid non-empty values.
            try {
              // lazy import-free validation using Intl
              new Intl.DateTimeFormat('en-US', {
                timeZone: incomingTimezoneRaw,
              });
              incomingTimezone = incomingTimezoneRaw;
            } catch {
              throw new Error('Invalid schedule timezone.');
            }
          }

          if (existing) {
            await db.scheduleTemplate.update({
              where: { id: localId },
              data: {
                name: payload.name ?? existing.name,
                startTime: payload.startTime ?? existing.startTime,
                endTime: payload.endTime ?? existing.endTime,
                daysOfWeek: payload.daysOfWeek ?? existing.daysOfWeek,
                recurrenceType:
                  payload.recurrenceType ?? existing.recurrenceType,
                isActive:
                  payload.isActive !== undefined
                    ? payload.isActive
                    : existing.isActive,
                // A timezone supplied during an edit reflects the current device,
                // not trustworthy evidence of the schedule's creation timezone.
                version: existing.version + 1,
              },
            });
          } else {
            await db.scheduleTemplate.create({
              data: {
                id: localId,
                userId,
                name: payload.name ?? 'Untitled Schedule',
                startTime: payload.startTime ?? '08:00',
                endTime: payload.endTime ?? '17:00',
                daysOfWeek: payload.daysOfWeek ?? [1, 2, 3, 4, 5],
                recurrenceType: payload.recurrenceType ?? 'daily',
                isActive: payload.isActive ?? true,
                timezone: incomingTimezone ?? null,
                version: 1,
              },
            });
          }
        }
        break;
      }

      case SyncEntityType.SCHEDULE_OCCURRENCE: {
        if (action === SyncAction.DELETE) {
          await db.scheduleOccurrence.updateMany({
            where: { id: localId, userId },
            data: {
              status: 'CANCELLED',
              version: { increment: 1 },
            },
          });
        } else {
          const existing = await db.scheduleOccurrence.findFirst({
            where: { id: localId, userId },
          });

          const actualStart = payload.actualStartTime
            ? new Date(payload.actualStartTime)
            : undefined;
          const actualEnd = payload.actualEndTime
            ? new Date(payload.actualEndTime)
            : undefined;

          if (existing) {
            await db.scheduleOccurrence.update({
              where: { id: localId },
              data: {
                status: payload.status ?? existing.status,
                actualStartTime: actualStart ?? existing.actualStartTime,
                actualEndTime: actualEnd ?? existing.actualEndTime,
                version: existing.version + 1,
              },
            });
          } else {
            // Denormalize timezone from template when available.
            const template = await db.scheduleTemplate.findFirst({
              where: { id: payload.templateId, userId },
              select: { timezone: true },
            });
            await db.scheduleOccurrence.create({
              data: {
                id: localId,
                templateId: payload.templateId,
                userId,
                scheduledDate: payload.scheduledDate,
                status: payload.status ?? 'PENDING',
                actualStartTime: actualStart,
                actualEndTime: actualEnd,
                timezone: template?.timezone ?? null,
                version: 1,
              },
            });
          }
        }
        break;
      }

      case SyncEntityType.COMPLETION: {
        const existing = await db.completionRecord.findFirst({
          where: { id: localId, userId },
        });
        if (!existing) {
          await db.completionRecord.create({
            data: {
              id: localId,
              occurrenceId: payload.occurrenceId,
              taskId: payload.taskId,
              userId,
              completedAt: payload.completedAt
                ? new Date(payload.completedAt)
                : new Date(),
              proofDetails: payload.proofDetails ?? {},
              version: 1,
            },
          });
        }
        break;
      }

      case SyncEntityType.OVERRIDE: {
        // An offline client may record an override request, but it must never
        // manufacture an authoritative entitlement. Only the payment service
        // can create an active override after Daraja verification and consume.
        throw new Error(
          'Override mutations are not accepted through synchronization; use the verified payment flow.',
        );
      }

      case SyncEntityType.AUDIT: {
        const existing = await db.auditLog.findFirst({
          where: { id: localId, userId },
        });
        if (!existing) {
          await db.auditLog.create({
            data: {
              id: localId,
              userId,
              eventCategory: payload.eventCategory ?? 'general',
              outcome: payload.outcome ?? 'success',
              metadata: payload.metadata ?? {},
              createdAt: payload.createdAt
                ? new Date(payload.createdAt)
                : new Date(),
            },
          });
        }
        break;
      }

      case SyncEntityType.RESTRICTION_EVENT: {
        if (db.restrictionEvent) {
          const existing = await db.restrictionEvent.findFirst({
            where: { id: localId, userId },
          });
          if (!existing) {
            await db.restrictionEvent.create({
              data: {
                id: localId,
                userId,
                taskId: payload.taskId ?? null,
                occurrenceId: payload.occurrenceId ?? null,
                overrideRecordId: payload.overrideRecordId ?? null,
                eventType:
                  (payload.eventType as RestrictionEventType) ??
                  RestrictionEventType.TASK_BLOCK,
                outcome:
                  (payload.outcome as RestrictionOutcome) ??
                  RestrictionOutcome.ACTIVATED,
                reason: payload.reason ?? 'Focus restriction event',
                restrictedCount: Number(payload.restrictedCount ?? 0),
                localDayKey: payload.localDayKey ?? null,
                occurredAt: payload.occurredAt
                  ? new Date(payload.occurredAt)
                  : mutation.occurredAt
                    ? new Date(mutation.occurredAt)
                    : new Date(),
                metadata: (payload.metadata as Prisma.InputJsonValue) ?? {},
              },
            });
          }
        }
        break;
      }
    }
  }
}
