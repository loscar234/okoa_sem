import { Injectable } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service.js';
import { MutationDto, SyncAction, SyncEntityType } from './dto/mutation.dto.js';
import { SyncRequestDto } from './dto/sync-request.dto.js';
import {
  SyncConflict,
  SyncDeltas,
  SyncResponseDto,
} from './dto/sync-response.dto.js';

@Injectable()
export class SyncService {
  constructor(private readonly prisma: PrismaService) {}

  async synchronize(
    userId: string,
    dto: SyncRequestDto,
  ): Promise<SyncResponseDto> {
    const conflicts: SyncConflict[] = [];
    const applied: string[] = [];
    const executableMutations: MutationDto[] = [];

    // =========================================================================
    // Phase A: Conflict Detection & Idempotency Inspection
    // =========================================================================
    for (const mutation of dto.mutations) {
      const { localId, entityType, baseVersion } = mutation;

      switch (entityType) {
        case SyncEntityType.TASK: {
          const existing = await this.prisma.task.findFirst({
            where: { id: localId, userId },
          });

          if (existing && existing.version > baseVersion) {
            conflicts.push({
              localId,
              entityType,
              baseVersion,
              serverVersion: existing.version,
              serverState: existing,
              reason: `Task was modified on server at version ${existing.version}`,
            });
          } else {
            executableMutations.push(mutation);
          }
          break;
        }

        case SyncEntityType.SCHEDULE_TEMPLATE: {
          const existing = await this.prisma.scheduleTemplate.findFirst({
            where: { id: localId, userId },
          });

          if (existing && existing.version > baseVersion) {
            conflicts.push({
              localId,
              entityType,
              baseVersion,
              serverVersion: existing.version,
              serverState: existing,
              reason: `Schedule template was modified on server at version ${existing.version}`,
            });
          } else {
            executableMutations.push(mutation);
          }
          break;
        }

        case SyncEntityType.SCHEDULE_OCCURRENCE: {
          const existing = await this.prisma.scheduleOccurrence.findFirst({
            where: { id: localId, userId },
          });

          if (existing && existing.version > baseVersion) {
            conflicts.push({
              localId,
              entityType,
              baseVersion,
              serverVersion: existing.version,
              serverState: existing,
              reason: `Schedule occurrence was modified on server at version ${existing.version}`,
            });
          } else {
            executableMutations.push(mutation);
          }
          break;
        }

        case SyncEntityType.COMPLETION: {
          const existing = await this.prisma.completionRecord.findFirst({
            where: { id: localId, userId },
          });

          if (existing) {
            // Idempotent: already exists, accept without duplicate insertion
            applied.push(localId);
          } else {
            executableMutations.push(mutation);
          }
          break;
        }

        case SyncEntityType.OVERRIDE: {
          const existing = await this.prisma.overrideRecord.findFirst({
            where: { id: localId, userId },
          });

          if (existing) {
            // Idempotent: already exists, accept without duplicate insertion
            applied.push(localId);
          } else {
            executableMutations.push(mutation);
          }
          break;
        }

        case SyncEntityType.AUDIT: {
          const existing = await this.prisma.auditLog.findFirst({
            where: { id: localId, userId },
          });

          if (existing) {
            // Idempotent: already recorded
            applied.push(localId);
          } else {
            executableMutations.push(mutation);
          }
          break;
        }
      }
    }

    // =========================================================================
    // Phase B: Atomic Application in a Single Database Transaction
    // =========================================================================
    if (executableMutations.length > 0) {
      await this.prisma.$transaction(async (tx) => {
        for (const mut of executableMutations) {
          const { localId, entityType, action, payload } = mut;

          switch (entityType) {
            case SyncEntityType.TASK: {
              if (action === SyncAction.DELETE) {
                await tx.task.updateMany({
                  where: { id: localId, userId },
                  data: {
                    deletedAt: new Date(),
                    version: { increment: 1 },
                  },
                });
              } else {
                const existing = await tx.task.findFirst({
                  where: { id: localId, userId },
                });

                if (existing) {
                  await tx.task.update({
                    where: { id: localId },
                    data: {
                      title:
                        payload.title !== undefined
                          ? payload.title
                          : existing.title,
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
                  await tx.task.create({
                    data: {
                      id: localId,
                      userId,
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
              applied.push(localId);
              break;
            }

            case SyncEntityType.SCHEDULE_TEMPLATE: {
              if (action === SyncAction.DELETE) {
                await tx.scheduleTemplate.updateMany({
                  where: { id: localId, userId },
                  data: {
                    deletedAt: new Date(),
                    version: { increment: 1 },
                  },
                });
              } else {
                const existing = await tx.scheduleTemplate.findFirst({
                  where: { id: localId, userId },
                });

                if (existing) {
                  await tx.scheduleTemplate.update({
                    where: { id: localId },
                    data: {
                      name: payload.name ?? existing.name,
                      taskId:
                        payload.taskId !== undefined
                          ? payload.taskId
                          : existing.taskId,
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
                  await tx.scheduleTemplate.create({
                    data: {
                      id: localId,
                      userId,
                      taskId: payload.taskId,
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
              applied.push(localId);
              break;
            }

            case SyncEntityType.SCHEDULE_OCCURRENCE: {
              if (action === SyncAction.DELETE) {
                await tx.scheduleOccurrence.updateMany({
                  where: { id: localId, userId },
                  data: {
                    status: 'CANCELLED',
                    version: { increment: 1 },
                  },
                });
              } else {
                const existing = await tx.scheduleOccurrence.findFirst({
                  where: { id: localId, userId },
                });

                if (existing) {
                  await tx.scheduleOccurrence.update({
                    where: { id: localId },
                    data: {
                      status: payload.status ?? existing.status,
                      version: existing.version + 1,
                    },
                  });
                } else {
                  await tx.scheduleOccurrence.create({
                    data: {
                      id: localId,
                      templateId: payload.templateId,
                      userId,
                      scheduledDate: payload.scheduledDate,
                      status: payload.status ?? 'PENDING',
                      version: 1,
                    },
                  });
                }
              }
              applied.push(localId);
              break;
            }

            case SyncEntityType.COMPLETION: {
              await tx.completionRecord.create({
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
              applied.push(localId);
              break;
            }

            case SyncEntityType.OVERRIDE: {
              await tx.overrideRecord.create({
                data: {
                  id: localId,
                  userId,
                  occurrenceId: payload.occurrenceId,
                  taskId: payload.taskId,
                  createdAt: payload.createdAt
                    ? new Date(payload.createdAt)
                    : new Date(),
                  expiresAt: new Date(payload.expiresAt),
                  localDayKey: payload.localDayKey,
                  status: payload.status ?? 'ACTIVE',
                  isEmergency: payload.isEmergency ?? false,
                  reason: payload.reason ?? '',
                  version: 1,
                },
              });
              applied.push(localId);
              break;
            }

            case SyncEntityType.AUDIT: {
              await tx.auditLog.create({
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
              applied.push(localId);
              break;
            }
          }
        }
      });
    }

    // Capture exact commit instant
    const serverTimestamp = new Date().toISOString();

    // =========================================================================
    // Phase C: Delta Downloads (Changes since lastSyncTimestamp)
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
        include: { task: true },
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
      serverTimestamp,
      applied,
      conflicts,
      deltas,
    };
  }
}
