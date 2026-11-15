import { Injectable, Logger } from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { PrismaService } from '../../prisma/prisma.service.js';
import { buildPaginatedResult } from '../common/admin-pagination.dto.js';

export interface AdminAuditEntry {
  actorAdminId?: string | null;
  actorEmail: string;
  action: string;
  targetType: string;
  targetId?: string | null;
  outcome: 'SUCCESS' | 'DENIED' | 'FAILURE';
  ipAddress?: string | null;
  userAgent?: string | null;
  metadata?: Record<string, unknown>;
}

const REDACTED_KEY_PATTERN =
  /password|secret|token|authorization|cookie|pin|mpesa|credential/i;

function sanitizeMetadata(
  input: Record<string, unknown> | undefined,
): Prisma.InputJsonValue {
  if (!input) {
    return {};
  }
  const clean: Record<string, unknown> = {};
  for (const [key, value] of Object.entries(input)) {
    if (REDACTED_KEY_PATTERN.test(key)) {
      clean[key] = '[REDACTED]';
      continue;
    }
    if (value instanceof Date) {
      clean[key] = value.toISOString();
    } else if (
      typeof value === 'string' ||
      typeof value === 'number' ||
      typeof value === 'boolean' ||
      value === null
    ) {
      clean[key] = value;
    } else if (Array.isArray(value)) {
      clean[key] = value.slice(0, 25).map((item) =>
        typeof item === 'string' || typeof item === 'number' || typeof item === 'boolean'
          ? item
          : String(item),
      );
    }
  }
  return clean as Prisma.InputJsonValue;
}

@Injectable()
export class AdminAuditService {
  private readonly logger = new Logger(AdminAuditService.name);

  constructor(private readonly prisma: PrismaService) {}

  async record(entry: AdminAuditEntry): Promise<void> {
    try {
      await this.prisma.adminAuditLog.create({
        data: {
          actorAdminId: entry.actorAdminId ?? null,
          actorEmail: entry.actorEmail,
          action: entry.action,
          targetType: entry.targetType,
          targetId: entry.targetId ?? null,
          outcome: entry.outcome,
          ipAddress: entry.ipAddress ?? null,
          userAgent: entry.userAgent ? entry.userAgent.slice(0, 255) : null,
          metadata: sanitizeMetadata(entry.metadata),
        },
      });
    } catch (error) {
      this.logger.error(
        `Failed to persist admin audit entry (${entry.action}): ${(error as Error).message}`,
      );
    }
  }

  async listAuditLogs(query: {
    page?: number;
    limit?: number;
    skip?: number;
    actorEmail?: string;
    action?: string;
    outcome?: string;
    dateFrom?: Date;
    dateTo?: Date;
  }) {
    const page = query.page ?? 1;
    const limit = query.limit ?? 20;
    const skip = query.skip ?? (page - 1) * limit;

    const where: Prisma.AdminAuditLogWhereInput = {};
    if (query.actorEmail) {
      where.actorEmail = { contains: query.actorEmail.trim(), mode: 'insensitive' };
    }
    if (query.action) {
      where.action = query.action;
    }
    if (query.outcome) {
      where.outcome = query.outcome;
    }
    if (query.dateFrom || query.dateTo) {
      where.createdAt = {};
      if (query.dateFrom) where.createdAt.gte = query.dateFrom;
      if (query.dateTo) where.createdAt.lte = query.dateTo;
    }

    const [total, logs] = await Promise.all([
      this.prisma.adminAuditLog.count({ where }),
      this.prisma.adminAuditLog.findMany({
        where,
        skip,
        take: limit,
        orderBy: { createdAt: 'desc' },
      }),
    ]);

    return buildPaginatedResult(logs, total, page, limit);
  }
}
