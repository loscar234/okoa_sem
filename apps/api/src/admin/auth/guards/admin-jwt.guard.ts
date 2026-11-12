import {
  CanActivate,
  ExecutionContext,
  ForbiddenException,
  Injectable,
  UnauthorizedException,
} from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { JwtService } from '@nestjs/jwt';
import { AccountStatus, UserRole } from '@prisma/client';
import type { Request } from 'express';
import { PrismaService } from '../../../prisma/prisma.service.js';
import { ADMIN_ACCESS_COOKIE, getAdminJwtSecret } from '../admin-auth.constants.js';
import {
  AdminPrincipal,
  IS_PUBLIC_ADMIN_KEY,
} from '../decorators/current-admin.decorator.js';

interface AdminAccessPayload {
  sub: string;
  email: string;
  role: string;
  sid: string;
  type: string;
}

export interface AdminAuthenticatedRequest extends Request {
  adminUser?: AdminPrincipal;
}

@Injectable()
export class AdminJwtGuard implements CanActivate {
  constructor(
    private readonly reflector: Reflector,
    private readonly jwtService: JwtService,
    private readonly prisma: PrismaService,
  ) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const isPublic = this.reflector.getAllAndOverride<boolean>(IS_PUBLIC_ADMIN_KEY, [
      context.getHandler(),
      context.getClass(),
    ]);
    if (isPublic) {
      return true;
    }

    const request = context.switchToHttp().getRequest<AdminAuthenticatedRequest>();
    const token = request.cookies?.[ADMIN_ACCESS_COOKIE] as string | undefined;
    if (!token) {
      throw new UnauthorizedException('Administrator session missing or expired.');
    }

    let payload: AdminAccessPayload;
    try {
      payload = await this.jwtService.verifyAsync<AdminAccessPayload>(token, {
        secret: getAdminJwtSecret(),
      });
    } catch {
      throw new UnauthorizedException('Administrator session token is invalid or expired.');
    }

    if (payload.type !== 'admin_access' || payload.role !== 'ADMIN' || !payload.sid || !payload.sub) {
      throw new ForbiddenException('Administrator role required.');
    }

    const session = await this.prisma.adminSession.findUnique({
      where: { id: payload.sid },
      include: {
        adminUser: {
          select: {
            id: true,
            email: true,
            displayName: true,
            role: true,
            status: true,
          },
        },
      },
    });

    if (!session || session.revokedAt !== null || session.expiresAt <= new Date()) {
      throw new UnauthorizedException('Administrator session is no longer active.');
    }

    if (session.adminUser.id !== payload.sub || session.adminUser.role !== UserRole.ADMIN) {
      throw new ForbiddenException('Administrator privileges required.');
    }

    if (session.adminUser.status !== AccountStatus.ACTIVE) {
      throw new ForbiddenException('Administrator account is suspended.');
    }

    // Throttle lastActiveAt writes to avoid DB write amplification on burst reads
    if (Date.now() - session.lastActiveAt.getTime() > 60_000) {
      void this.prisma.adminSession
        .update({
          where: { id: session.id },
          data: { lastActiveAt: new Date() },
        })
        .catch(() => undefined);
    }

    request.adminUser = {
      adminId: session.adminUser.id,
      email: session.adminUser.email,
      displayName: session.adminUser.displayName,
      role: 'ADMIN',
      sessionId: session.id,
      csrfToken: session.csrfToken,
    };

    return true;
  }
}
