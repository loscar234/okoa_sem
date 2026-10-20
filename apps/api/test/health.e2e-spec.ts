import { INestApplication } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import { json, urlencoded } from 'express';
import request from 'supertest';
import type { App } from 'supertest/types.js';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { AppModule } from '../src/app.module.js';
import { PrismaService } from '../src/prisma/prisma.service.js';

describe('Health & Reliability (e2e)', () => {
  let app: INestApplication<App>;
  let mockPrisma: {
    $connect: ReturnType<typeof vi.fn>;
    $disconnect: ReturnType<typeof vi.fn>;
    $runCommandRaw: ReturnType<typeof vi.fn>;
    $queryRawUnsafe: ReturnType<typeof vi.fn>;
  };

  beforeEach(async () => {
    mockPrisma = {
      $connect: vi.fn().mockResolvedValue(undefined),
      $disconnect: vi.fn().mockResolvedValue(undefined),
      $runCommandRaw: vi
        .fn()
        .mockRejectedValue(new Error('Use the mongodb provider to use this method.')),
      $queryRawUnsafe: vi.fn().mockResolvedValue([{ 1: 1 }]),
    };

    const moduleFixture: TestingModule = await Test.createTestingModule({
      imports: [AppModule],
    })
      .overrideProvider(PrismaService)
      .useValue(mockPrisma)
      .compile();

    app = moduleFixture.createNestApplication();
    app.use(json({ limit: '1mb' }));
    app.use(urlencoded({ limit: '1mb', extended: true }));
    await app.init();
  });

  afterEach(async () => {
    await app.close();
  });

  describe('GET /health/live', () => {
    it('returns 200 OK with liveness probe info and request ID header', async () => {
      const response = await request(app.getHttpServer())
        .get('/health/live')
        .expect(200);

      expect(response.body).toHaveProperty('status', 'ok');
      expect(response.body.info).toHaveProperty('process');
      expect(response.body.info.process.status).toBe('up');
      expect(response.headers).toHaveProperty('x-request-id');
      expect(typeof response.headers['x-request-id']).toBe('string');
      expect(response.headers['x-request-id'].length).toBeGreaterThan(0);
    });
  });

  describe('GET /health/ready', () => {
    it('returns 200 OK when database connection is healthy', async () => {
      const response = await request(app.getHttpServer())
        .get('/health/ready')
        .expect(200);

      expect(response.body).toHaveProperty('status', 'ok');
      expect(response.body.info).toHaveProperty('database');
      expect(response.body.info.database.status).toBe('up');
      expect(response.headers).toHaveProperty('x-request-id');
    });

    it('returns 503 Service Unavailable when database connection fails', async () => {
      mockPrisma.$queryRawUnsafe.mockRejectedValueOnce(
        new Error('Database connection timeout'),
      );

      const response = await request(app.getHttpServer())
        .get('/health/ready')
        .expect(503);

      expect(response.body).toHaveProperty('status', 'error');
      expect(response.body.error).toHaveProperty('database');
      expect(response.body.error.database.status).toBe('down');
      expect(response.headers).toHaveProperty('x-request-id');
    });
  });

  describe('Request Tracing (x-request-id)', () => {
    it('propagates client-provided x-request-id in response headers', async () => {
      const customTraceId = 'trace-okoa-e2e-custom-999';

      const response = await request(app.getHttpServer())
        .get('/health/live')
        .set('x-request-id', customTraceId)
        .expect(200);

      expect(response.headers['x-request-id']).toBe(customTraceId);
    });
  });

  describe('Payload Size Constraints', () => {
    it('rejects payloads exceeding 1MB with 413 Payload Too Large', async () => {
      // Create a payload string that exceeds 1MB (1,048,576 bytes)
      const oversizedData = 'x'.repeat(1024 * 1024 + 100);

      await request(app.getHttpServer())
        .post('/auth/login')
        .set('Content-Type', 'application/json')
        .send(JSON.stringify({ email: 'test@example.com', password: oversizedData }))
        .expect(413);
    });
  });
});
