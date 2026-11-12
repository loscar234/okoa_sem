import { createParamDecorator, ExecutionContext, SetMetadata } from '@nestjs/common';

export const IS_PUBLIC_ADMIN_KEY = 'isPublicAdminRoute';
export const SKIP_ADMIN_CSRF_KEY = 'skipAdminCsrf';

export const PublicAdmin = () => SetMetadata(IS_PUBLIC_ADMIN_KEY, true);
export const SkipAdminCsrf = () => SetMetadata(SKIP_ADMIN_CSRF_KEY, true);

export interface AdminPrincipal {
  adminId: string;
  email: string;
  displayName: string;
  role: 'ADMIN';
  sessionId: string;
  csrfToken: string;
}

export const CurrentAdmin = createParamDecorator(
  (_data: unknown, ctx: ExecutionContext): AdminPrincipal => {
    const request = ctx.switchToHttp().getRequest<{ adminUser: AdminPrincipal }>();
    return request.adminUser;
  },
);
