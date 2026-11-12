import type { CookieOptions } from 'express';

export const ADMIN_ACCESS_COOKIE = 'okoa_admin_access';
export const ADMIN_REFRESH_COOKIE = 'okoa_admin_refresh';
export const ADMIN_CSRF_COOKIE = 'okoa_admin_csrf';
export const ADMIN_CSRF_HEADER = 'x-csrf-token';

export const MAX_ADMIN_FAILED_ATTEMPTS = 5;
export const ADMIN_LOCKOUT_MINUTES = 15;
export const ADMIN_ACCESS_TTL_SECONDS = 15 * 60;
export const ADMIN_SESSION_TTL_HOURS = Number(process.env.ADMIN_SESSION_HOURS ?? 12);

const FALLBACK_DEV_SECRET = 'dev_only_admin_portal_jwt_secret_change_me';

export function getAdminJwtSecret(): string {
  const configured = process.env.ADMIN_JWT_SECRET?.trim() || process.env.JWT_SECRET?.trim();
  if (process.env.NODE_ENV === 'production') {
    if (
      !configured ||
      configured.length < 16 ||
      configured === 'fallback_development_secret_only' ||
      configured === FALLBACK_DEV_SECRET
    ) {
      throw new Error(
        'ADMIN_JWT_SECRET or JWT_SECRET (>= 16 chars) must be set in production.',
      );
    }
    return configured;
  }

  return configured || FALLBACK_DEV_SECRET;
}

export function buildAdminCookieOptions(
  httpOnly: boolean,
  maxAgeMs: number,
): CookieOptions {
  const secure =
    process.env.NODE_ENV === 'production' || process.env.ADMIN_COOKIE_SECURE === 'true';

  return {
    httpOnly,
    sameSite: 'lax',
    secure,
    path: '/',
    maxAge: maxAgeMs,
  };
}
