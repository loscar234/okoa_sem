import {
  ForbiddenException,
  HttpException,
  HttpStatus,
  Injectable,
  NotFoundException,
  UnauthorizedException,
} from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { AccountStatus, UserRole } from '@prisma/client';
import * as bcrypt from 'bcrypt';
import { createHash, randomBytes, randomUUID } from 'node:crypto';
import { PrismaService } from '../../prisma/prisma.service.js';
import { AdminAuditService } from '../audit/admin-audit.service.js';
import {
  ADMIN_ACCESS_TTL_SECONDS,
  ADMIN_LOCKOUT_MINUTES,
  ADMIN_SESSION_TTL_HOURS,
  MAX_ADMIN_FAILED_ATTEMPTS,
  getAdminJwtSecret,
} from './admin-auth.constants.js';
import type { AdminPrincipal } from './decorators/current-admin.decorator.js';
import { AdminLoginDto } from './dto/admin-auth.dto.js';

export interface RequestClientMeta {
  ipAddress: string | null;
  userAgent: string | null;
}

export interface AdminAuthSessionResult {
  admin: {
    id: string;
    email: string;
    displayName: string;
    role: 'ADMIN';
    lastLoginAt: Date | null;
  };
  accessToken: string;
  refreshToken: string;
  csrfToken: string;
  expiresAt: Date;
}

// Valid pre-computed dummy bcrypt hash so unknown emails execute comparable work
const DUMMY_PASSWORD_HASH =
  '$2b$12$C6UzMDM.H6dfI/f/IKcEeO9N2dB6v5fP7w4G8n7K6h5m4J3L2K1a.';

function hashToken(raw: string): string {
  return createHash('sha256').update(raw).digest('hex');
}

@Injectable()
export class AdminAuthService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly jwtService: JwtService,
    private readonly auditService: AdminAuditService,
  ) {}

  async login(
    dto: AdminLoginDto,
    meta: RequestClientMeta,
  ): Promise<AdminAuthSessionResult> {
    const email = dto.email.trim().toLowerCase();
    const user = await this.prisma.user.findUnique({
      where: { email },
    });

    if (!user || user.role !== UserRole.ADMIN) {
      await bcrypt.compare(dto.password, DUMMY_PASSWORD_HASH);
      await this.auditService.record({
        actorEmail: email,
        action: 'ADMIN_LOGIN_FAILED',
        targetType: 'SESSION',
        outcome: 'DENIED',
        ipAddress: meta.ipAddress,
        userAgent: meta.userAgent,
        metadata: { reason: user ? 'NON_ADMIN_ROLE' : 'UNKNOWN_ACCOUNT' },
      });
      throw new UnauthorizedException('Invalid administrator credentials.');
    }

    const now = new Date();
    if (user.lockedUntil && user.lockedUntil > now) {
      await this.auditService.record({
        actorAdminId: user.id,
        actorEmail: user.email,
        action: 'ADMIN_LOGIN_LOCKED',
        targetType: 'SESSION',
        targetId: user.id,
        outcome: 'DENIED',
        ipAddress: meta.ipAddress,
        userAgent: meta.userAgent,
        metadata: { lockedUntil: user.lockedUntil },
      });
      throw new HttpException(
        'Administrator account temporarily locked due to repeated failed attempts. Try again later.',
        HttpStatus.TOO_MANY_REQUESTS,
      );
    }

    if (user.status !== AccountStatus.ACTIVE) {
      await this.auditService.record({
        actorAdminId: user.id,
        actorEmail: user.email,
        action: 'ADMIN_LOGIN_FAILED',
        targetType: 'SESSION',
        targetId: user.id,
        outcome: 'DENIED',
        ipAddress: meta.ipAddress,
        userAgent: meta.userAgent,
        metadata: { reason: 'ACCOUNT_SUSPENDED' },
      });
      throw new ForbiddenException('Administrator account is suspended.');
    }

    const passwordValid = await bcrypt.compare(dto.password, user.passwordHash);
    if (!passwordValid) {
      const nextAttempts = user.failedLoginAttempts + 1;
      const lockedUntil =
        nextAttempts >= MAX_ADMIN_FAILED_ATTEMPTS
          ? new Date(now.getTime() + ADMIN_LOCKOUT_MINUTES * 60_000)
          : null;

      await this.prisma.user.update({
        where: { id: user.id },
        data: {
          failedLoginAttempts: nextAttempts,
          lockedUntil,
        },
      });

      await this.auditService.record({
        actorAdminId: user.id,
        actorEmail: user.email,
        action: lockedUntil ? 'ADMIN_LOGIN_LOCKOUT_TRIGGERED' : 'ADMIN_LOGIN_FAILED',
        targetType: 'SESSION',
        targetId: user.id,
        outcome: 'DENIED',
        ipAddress: meta.ipAddress,
        userAgent: meta.userAgent,
        metadata: {
          failedAttempts: nextAttempts,
          lockedUntil,
        },
      });

      if (lockedUntil) {
        throw new HttpException(
          'Too many failed login attempts. Administrator account is temporarily locked.',
          HttpStatus.TOO_MANY_REQUESTS,
        );
      }
      throw new UnauthorizedException('Invalid administrator credentials.');
    }

    const sessionId = randomUUID();
    const rawRefreshToken = randomBytes(48).toString('hex');
    const csrfToken = randomBytes(32).toString('hex');
    const expiresAt = new Date(
      now.getTime() + Math.max(1, ADMIN_SESSION_TTL_HOURS) * 60 * 60 * 1000,
    );

    const updatedUser = await this.prisma.$transaction(async (tx) => {
      const updated = await tx.user.update({
        where: { id: user.id },
        data: {
          failedLoginAttempts: 0,
          lockedUntil: null,
          lastLoginAt: now,
        },
        select: {
          id: true,
          email: true,
          displayName: true,
          lastLoginAt: true,
        },
      });

      await tx.adminSession.create({
        data: {
          id: sessionId,
          adminUserId: user.id,
          tokenHash: hashToken(rawRefreshToken),
          csrfToken,
          ipAddress: meta.ipAddress,
          userAgent: meta.userAgent ? meta.userAgent.slice(0, 255) : null,
          expiresAt,
          lastActiveAt: now,
        },
      });

      return updated;
    });

    const accessToken = await this.signAccessToken(
      updatedUser.id,
      updatedUser.email,
      sessionId,
    );

    await this.auditService.record({
      actorAdminId: updatedUser.id,
      actorEmail: updatedUser.email,
      action: 'ADMIN_LOGIN_SUCCESS',
      targetType: 'SESSION',
      targetId: sessionId,
      outcome: 'SUCCESS',
      ipAddress: meta.ipAddress,
      userAgent: meta.userAgent,
    });

    return {
      admin: {
        id: updatedUser.id,
        email: updatedUser.email,
        displayName: updatedUser.displayName,
        role: 'ADMIN',
        lastLoginAt: updatedUser.lastLoginAt,
      },
      accessToken,
      refreshToken: rawRefreshToken,
      csrfToken,
      expiresAt,
    };
  }

  async refresh(
    rawRefreshToken: string | undefined,
    headerCsrfToken: string | undefined,
    meta: RequestClientMeta,
  ): Promise<AdminAuthSessionResult> {
    if (!rawRefreshToken) {
      throw new UnauthorizedException('Administrator refresh session missing.');
    }

    const tokenHash = hashToken(rawRefreshToken);
    const session = await this.prisma.adminSession.findUnique({
      where: { tokenHash },
      include: {
        adminUser: {
          select: {
            id: true,
            email: true,
            displayName: true,
            role: true,
            status: true,
            lastLoginAt: true,
          },
        },
      },
    });

    const now = new Date();
    if (
      !session ||
      session.revokedAt !== null ||
      session.expiresAt <= now ||
      session.adminUser.role !== UserRole.ADMIN ||
      session.adminUser.status !== AccountStatus.ACTIVE
    ) {
      throw new UnauthorizedException('Administrator refresh session is invalid or expired.');
    }

    if (!headerCsrfToken || headerCsrfToken !== session.csrfToken) {
      await this.auditService.record({
        actorAdminId: session.adminUser.id,
        actorEmail: session.adminUser.email,
        action: 'ADMIN_REFRESH_CSRF_REJECTED',
        targetType: 'SESSION',
        targetId: session.id,
        outcome: 'DENIED',
        ipAddress: meta.ipAddress,
        userAgent: meta.userAgent,
      });
      throw new ForbiddenException('Invalid CSRF token during session refresh.');
    }

    const nextRefreshToken = randomBytes(48).toString('hex');
    const nextCsrfToken = randomBytes(32).toString('hex');

    await this.prisma.adminSession.update({
      where: { id: session.id },
      data: {
        tokenHash: hashToken(nextRefreshToken),
        csrfToken: nextCsrfToken,
        lastActiveAt: now,
      },
    });

    const accessToken = await this.signAccessToken(
      session.adminUser.id,
      session.adminUser.email,
      session.id,
    );

    return {
      admin: {
        id: session.adminUser.id,
        email: session.adminUser.email,
        displayName: session.adminUser.displayName,
        role: 'ADMIN',
        lastLoginAt: session.adminUser.lastLoginAt,
      },
      accessToken,
      refreshToken: nextRefreshToken,
      csrfToken: nextCsrfToken,
      expiresAt: session.expiresAt,
    };
  }

  async logout(admin: AdminPrincipal, meta: RequestClientMeta): Promise<void> {
    await this.prisma.adminSession.updateMany({
      where: { id: admin.sessionId, adminUserId: admin.adminId, revokedAt: null },
      data: { revokedAt: new Date() },
    });

    await this.auditService.record({
      actorAdminId: admin.adminId,
      actorEmail: admin.email,
      action: 'ADMIN_LOGOUT',
      targetType: 'SESSION',
      targetId: admin.sessionId,
      outcome: 'SUCCESS',
      ipAddress: meta.ipAddress,
      userAgent: meta.userAgent,
    });
  }

  async listSessions(admin: AdminPrincipal) {
    const sessions = await this.prisma.adminSession.findMany({
      where: { adminUserId: admin.adminId },
      orderBy: { createdAt: 'desc' },
      take: 25,
      select: {
        id: true,
        ipAddress: true,
        userAgent: true,
        createdAt: true,
        lastActiveAt: true,
        expiresAt: true,
        revokedAt: true,
      },
    });

    return sessions.map((session) => ({
      ...session,
      isCurrent: session.id === admin.sessionId,
      isActive: session.revokedAt === null && session.expiresAt > new Date(),
    }));
  }

  async revokeSession(
    admin: AdminPrincipal,
    sessionId: string,
    meta: RequestClientMeta,
  ) {
    const existing = await this.prisma.adminSession.findFirst({
      where: { id: sessionId, adminUserId: admin.adminId },
    });
    if (!existing) {
      throw new NotFoundException('Administrator session not found.');
    }

    if (existing.revokedAt === null) {
      await this.prisma.adminSession.update({
        where: { id: existing.id },
        data: { revokedAt: new Date() },
      });
    }

    await this.auditService.record({
      actorAdminId: admin.adminId,
      actorEmail: admin.email,
      action: 'ADMIN_SESSION_REVOKED',
      targetType: 'SESSION',
      targetId: existing.id,
      outcome: 'SUCCESS',
      ipAddress: meta.ipAddress,
      userAgent: meta.userAgent,
    });

    return { revoked: true, sessionId: existing.id };
  }

  private async signAccessToken(
    adminId: string,
    email: string,
    sessionId: string,
  ): Promise<string> {
    return this.jwtService.signAsync(
      {
        sub: adminId,
        email,
        role: 'ADMIN',
        sid: sessionId,
        type: 'admin_access',
      },
      {
        secret: getAdminJwtSecret(),
        expiresIn: ADMIN_ACCESS_TTL_SECONDS,
      },
    );
  }
}
