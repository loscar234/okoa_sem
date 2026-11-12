import {
  CanActivate,
  ExecutionContext,
  ForbiddenException,
  Injectable,
} from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { timingSafeEqual } from 'node:crypto';
import {
  ADMIN_CSRF_COOKIE,
  ADMIN_CSRF_HEADER,
} from '../admin-auth.constants.js';
import { SKIP_ADMIN_CSRF_KEY } from '../decorators/current-admin.decorator.js';
import type { AdminAuthenticatedRequest } from './admin-jwt.guard.js';

const SAFE_HTTP_METHODS = new Set(['GET', 'HEAD', 'OPTIONS']);

function constantTimeMatch(a: string | undefined, b: string | undefined): boolean {
  if (!a || !b) return false;
  const bufA = Buffer.from(a, 'utf8');
  const bufB = Buffer.from(b, 'utf8');
  if (bufA.length !== bufB.length) return false;
  return timingSafeEqual(bufA, bufB);
}

@Injectable()
export class AdminCsrfGuard implements CanActivate {
  constructor(private readonly reflector: Reflector) {}

  canActivate(context: ExecutionContext): boolean {
    const skip = this.reflector.getAllAndOverride<boolean>(SKIP_ADMIN_CSRF_KEY, [
      context.getHandler(),
      context.getClass(),
    ]);
    if (skip) {
      return true;
    }

    const request = context.switchToHttp().getRequest<AdminAuthenticatedRequest>();
    if (SAFE_HTTP_METHODS.has(request.method.toUpperCase())) {
      return true;
    }

    const headerToken = request.headers[ADMIN_CSRF_HEADER];
    const headerValue = Array.isArray(headerToken) ? headerToken[0] : headerToken;
    const cookieValue = request.cookies?.[ADMIN_CSRF_COOKIE] as string | undefined;

    if (!constantTimeMatch(headerValue, cookieValue)) {
      throw new ForbiddenException('Missing or invalid CSRF token.');
    }

    if (request.adminUser && !constantTimeMatch(headerValue, request.adminUser.csrfToken)) {
      throw new ForbiddenException('CSRF token mismatch for administrator session.');
    }

    return true;
  }
}
