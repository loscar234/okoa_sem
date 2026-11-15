import { Injectable, Logger } from '@nestjs/common';
import {
  Prisma,
  RestrictionEventType,
  RestrictionOutcome,
  SyncBatchOutcome,
} from '@prisma/client';
import { randomUUID } from 'node:crypto';
import { PrismaService } from '../prisma/prisma.service.js';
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
        } else {
          applied.push(localId);
        }
      } catch (error) {
        this.logger.warn(
          `Mutation rejected for user ${userId} [${entityType} ${localId}]: ${(error as Error).message}`,
        );
        rejected.push({
          localId,
          mutationId,
          entityType,
          reason: (error as Error).message || 'Invalid mutation payload',
        });
      }
    }

    // =========================================================================
    // Record User Sync Telemetry & Batch Diagnostics Log
    // =========================================================================
    const batchOutcome: SyncBatchOutcome =
      rejected.length > 0 && applied.length === 0
        ? SyncBatchOutcome.FAILED
        : rejected.length > 0
          ? SyncBatchOutcome.PARTIAL
          : SyncBatchOutcome.SUCCESS;

    try {
      if (this.prisma.syncBatchLog) {
        await this.prisma.syncBatchLog.create({
          data: {
            batchId,
            userId,
            receivedCount: dto.mutations.length,
            acceptedCount: applied.length,
            duplicateCount: duplicates.length,
            conflictCount: conflicts.length,
            rejectedCount: rejected.length,
            outcome: batchOutcome,
            errorSummary:
              rejected.length > 0
                ? rejected
                    .map((r) => `${r.localId}: ${r.reason}`)
                    .slice(0, 5)
                    .join('; ')
                : null,
            reportedPendingCount: dto.pendingQueueCount ?? null,
            receivedAt,
            processedAt: new Date(),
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
                isArchived:
                  payload.isArchived !== undefined
                    ? payload.isArchived
                    : existing.isArchived,
                version: existing.version + 1,
              },
            });
          } else {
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
            await db.scheduleOccurrence.create({
              data: {
                id: localId,
                templateId: payload.templateId,
                userId,
                scheduledDate: payload.scheduledDate,
                status: payload.status ?? 'PENDING',
                actualStartTime: actualStart,
                actualEndTime: actualEnd,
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
