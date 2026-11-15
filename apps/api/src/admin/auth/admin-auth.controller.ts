import {
  Body,
  Controller,
  Delete,
  Get,
  HttpCode,
  HttpStatus,
  Param,
  Post,
  Req,
  Res,
  UseGuards,
} from '@nestjs/common';
import { Throttle } from '@nestjs/throttler';
import type { Request, Response } from 'express';
import {
  ADMIN_ACCESS_COOKIE,
  ADMIN_ACCESS_TTL_SECONDS,
  ADMIN_CSRF_COOKIE,
  ADMIN_CSRF_HEADER,
  ADMIN_REFRESH_COOKIE,
  ADMIN_SESSION_TTL_HOURS,
  buildAdminCookieOptions,
} from './admin-auth.constants.js';
import {
  AdminAuthService,
  type AdminAuthSessionResult,
  type RequestClientMeta,
} from './admin-auth.service.js';
import {
  CurrentAdmin,
  PublicAdmin,
  SkipAdminCsrf,
  type AdminPrincipal,
} from './decorators/current-admin.decorator.js';
import { AdminLoginDto } from './dto/admin-auth.dto.js';
import { AdminCsrfGuard } from './guards/admin-csrf.guard.js';
import { AdminJwtGuard } from './guards/admin-jwt.guard.js';

function extractClientMeta(req: Request): RequestClientMeta {
  const forwarded = req.headers['x-forwarded-for'];
  const rawIp =
    typeof forwarded === 'string'
      ? forwarded.split(',')[0]?.trim()
      : req.ip || req.socket?.remoteAddress;
  const userAgent = req.headers['user-agent'];
  return {
    ipAddress: rawIp || null,
    userAgent: typeof userAgent === 'string' ? userAgent : null,
  };
}

function setSessionCookies(
  res: Response,
  session: AdminAuthSessionResult,
): void {
  const sessionMaxAgeMs = Math.max(1, ADMIN_SESSION_TTL_HOURS) * 60 * 60 * 1000;
  res.cookie(
    ADMIN_ACCESS_COOKIE,
    session.accessToken,
    buildAdminCookieOptions(true, ADMIN_ACCESS_TTL_SECONDS * 1000),
  );
  res.cookie(
    ADMIN_REFRESH_COOKIE,
    session.refreshToken,
    buildAdminCookieOptions(true, sessionMaxAgeMs),
  );
  res.cookie(
    ADMIN_CSRF_COOKIE,
    session.csrfToken,
    buildAdminCookieOptions(false, sessionMaxAgeMs),
  );
}

function clearSessionCookies(res: Response): void {
  res.clearCookie(ADMIN_ACCESS_COOKIE, { path: '/' });
  res.clearCookie(ADMIN_REFRESH_COOKIE, { path: '/' });
  res.clearCookie(ADMIN_CSRF_COOKIE, { path: '/' });
}

@Controller(['admin/auth', 'auth/admin'])
@UseGuards(AdminJwtGuard, AdminCsrfGuard)
export class AdminAuthController {
  constructor(private readonly adminAuthService: AdminAuthService) {}

  @Post('login')
  @PublicAdmin()
  @SkipAdminCsrf()
  @HttpCode(HttpStatus.OK)
  @Throttle({ default: { limit: 10, ttl: 60000 } })
  async login(
    @Body() dto: AdminLoginDto,
    @Req() req: Request,
    @Res({ passthrough: true }) res: Response,
  ) {
    const result = await this.adminAuthService.login(dto, extractClientMeta(req));
    setSessionCookies(res, result);
    return {
      admin: {
        ...result.admin,
        name: result.admin.displayName,
      },
      csrfToken: result.csrfToken,
      expiresAt: result.expiresAt,
    };
  }

  @Post('refresh')
  @PublicAdmin()
  @HttpCode(HttpStatus.OK)
  @Throttle({ default: { limit: 20, ttl: 60000 } })
  async refresh(
    @Req() req: Request,
    @Res({ passthrough: true }) res: Response,
  ) {
    const rawRefresh = req.cookies?.[ADMIN_REFRESH_COOKIE] as string | undefined;
    const headerToken = req.headers[ADMIN_CSRF_HEADER];
    const csrfValue = Array.isArray(headerToken) ? headerToken[0] : headerToken;

    const result = await this.adminAuthService.refresh(
      rawRefresh,
      csrfValue,
      extractClientMeta(req),
    );
    setSessionCookies(res, result);
    return {
      admin: result.admin,
      csrfToken: result.csrfToken,
      expiresAt: result.expiresAt,
    };
  }

  @Post('logout')
  @HttpCode(HttpStatus.OK)
  async logout(
    @CurrentAdmin() admin: AdminPrincipal,
    @Req() req: Request,
    @Res({ passthrough: true }) res: Response,
  ) {
    await this.adminAuthService.logout(admin, extractClientMeta(req));
    clearSessionCookies(res);
    return { success: true };
  }

  @Get('me')
  async me(
    @CurrentAdmin() admin: AdminPrincipal,
    @Res({ passthrough: true }) res: Response,
  ) {
    // Re-sync readable CSRF cookie for authenticated browser sessions
    const sessionMaxAgeMs = Math.max(1, ADMIN_SESSION_TTL_HOURS) * 60 * 60 * 1000;
    res.cookie(
      ADMIN_CSRF_COOKIE,
      admin.csrfToken,
      buildAdminCookieOptions(false, sessionMaxAgeMs),
    );
    return {
      admin: {
        id: admin.adminId,
        email: admin.email,
        name: admin.displayName,
        displayName: admin.displayName,
        role: admin.role,
        sessionId: admin.sessionId,
      },
      csrfToken: admin.csrfToken,
    };
  }

  @Get('sessions')
  async sessions(@CurrentAdmin() admin: AdminPrincipal) {
    const items = await this.adminAuthService.listSessions(admin);
    return { sessions: items };
  }

  @Delete('sessions/:sessionId')
  async revokeSession(
    @CurrentAdmin() admin: AdminPrincipal,
    @Param('sessionId') sessionId: string,
    @Req() req: Request,
    @Res({ passthrough: true }) res: Response,
  ) {
    const result = await this.adminAuthService.revokeSession(
      admin,
      sessionId,
      extractClientMeta(req),
    );
    if (sessionId === admin.sessionId) {
      clearSessionCookies(res);
    }
    return result;
  }
}
