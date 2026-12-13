import { ValidationPipe } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import { json, urlencoded } from 'express';
import { AppModule } from './app.module.js';

const CORS_MAX_ORIGINS = 50;

function parseOriginList(envValue: string | undefined, defaultOrigins: string[]): string[] {
  if (!envValue || envValue.trim() === '') {
    return defaultOrigins;
  }

  const origins = envValue
    .split(',')
    .map((o) => o.trim())
    .filter(Boolean);

  if (origins.length > CORS_MAX_ORIGINS) {
    throw new Error(
      `CORS_ORIGINS exceeds maximum of ${CORS_MAX_ORIGINS} origins.`,
    );
  }

  // Check for wildcard usage (insecure)
  if (origins.includes('*')) {
    throw new Error(
      'CORS wildcard origin (*) is not allowed when credentials are enabled. Specify explicit origins.',
    );
  }

  return origins;
}

function validateCorsConfiguration(): string[] {
  const isProduction = process.env.NODE_ENV === 'production';
  const defaultOrigins = ['http://localhost:3000'];

  const allowedOrigins = parseOriginList(process.env.CORS_ORIGINS, defaultOrigins);

  if (isProduction) {
    const hasSecureOrigin = allowedOrigins.some((o) => o.startsWith('https://'));
    if (!hasSecureOrigin) {
      throw new Error(
        'Production CORS_ORIGINS must include at least one HTTPS origin.',
      );
    }
    const hasLocalhost = allowedOrigins.some((o) => o.includes('localhost') || o.includes('127.0.0.1'));
    if (hasLocalhost) {
      console.warn(
        '[CORS_CONFIG] Production configuration includes localhost origins. Confirm this is intentional for internal testing.',
      );
    }
  }

  if (process.env.NODE_ENV === 'development') {
    console.log('[CORS_CONFIG] CORS origins loaded:', allowedOrigins.join(', '));
  }

  return allowedOrigins;
}

async function bootstrap() {
  const app = await NestFactory.create(AppModule);

  // Enforce bounded request body sizes to mitigate Denial-of-Service (DoS) via payload exhaustion
  app.use(json({ limit: '1mb' }));
  app.use(urlencoded({ limit: '1mb', extended: true }));

  const allowedOrigins = validateCorsConfiguration();

  app.enableCors({
    origin: allowedOrigins,
    methods: 'GET,HEAD,PUT,PATCH,POST,DELETE,OPTIONS',
    credentials: true,
    // Prevent caching of preflight responses
    originSuccessStatus: 204,
  });

  app.useGlobalPipes(
    new ValidationPipe({
      whitelist: true,
      forbidNonWhitelisted: true,
      transform: true,
      transformOptions: {
        enableImplicitConversion: true,
      },
    }),
  );

  const port = process.env.PORT ? parseInt(process.env.PORT, 10) : 3000;
  await app.listen(port, '0.0.0.0');
  console.log(`[SERVER] Application listening on port ${port}`);
}
await bootstrap();
