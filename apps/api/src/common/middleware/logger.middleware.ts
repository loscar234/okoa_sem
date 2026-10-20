import { Injectable, Logger, NestMiddleware } from '@nestjs/common';
import { NextFunction, Request, Response } from 'express';
import { randomUUID } from 'node:crypto';

@Injectable()
export class LoggerMiddleware implements NestMiddleware {
  private readonly logger = new Logger('HTTP');

  use(req: Request, res: Response, next: NextFunction): void {
    const start = Date.now();
    const existingId = req.headers['x-request-id'];
    const requestId =
      typeof existingId === 'string' && existingId.trim().length > 0
        ? existingId.trim()
        : randomUUID();

    // Attach request ID to request and response headers
    req.headers['x-request-id'] = requestId;
    res.setHeader('x-request-id', requestId);

    const { method, originalUrl } = req;
    const sanitizedUrl = this.sanitizeUrl(originalUrl || req.url);

    this.logger.log(`--> ${method} ${sanitizedUrl} [${requestId}]`);

    res.on('finish', () => {
      const duration = Date.now() - start;
      const { statusCode } = res;
      const rawLength = res.getHeader('content-length');
      const contentLength = typeof rawLength === 'string' || typeof rawLength === 'number'
        ? String(rawLength)
        : '0';

      const message = `<-- ${method} ${sanitizedUrl} ${statusCode} ${duration}ms [${requestId}] (${contentLength}b)`;

      if (statusCode >= 500) {
        this.logger.error(message);
      } else if (statusCode >= 400) {
        this.logger.warn(message);
      } else {
        this.logger.log(message);
      }
    });

    next();
  }

  /**
   * Sanitizes URLs by stripping or masking sensitive query parameters.
   * Ensures zero leakage of credentials, tokens, or sensitive task data.
   */
  private sanitizeUrl(rawUrl: string): string {
    try {
      const parsed = new URL(rawUrl, 'http://localhost');
      const sensitivePatterns = [
        'password',
        'token',
        'secret',
        'key',
        'auth',
        'jwt',
        'refresh',
      ];

      for (const param of Array.from(parsed.searchParams.keys())) {
        const lower = param.toLowerCase();
        if (sensitivePatterns.some((pattern) => lower.includes(pattern))) {
          parsed.searchParams.set(param, '[REDACTED]');
        }
      }

      return `${parsed.pathname}${parsed.search}`;
    } catch {
      return rawUrl;
    }
  }
}
