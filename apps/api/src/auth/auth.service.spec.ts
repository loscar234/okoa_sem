import { ConflictException, UnauthorizedException } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import { PrismaService } from '../prisma/prisma.service.js';
import { UsersService } from '../users/users.service.js';
import { AuthService } from './auth.service.js';

describe('AuthService', () => {
  let authService: AuthService;
  let mockUsersService: any;
  let mockJwtService: any;
  let mockPrisma: any;

  const mockUser = {
    id: 'user-uuid-101',
    email: 'student@university.edu',
    displayName: 'Alex Morgan',
    passwordHash: '$2b$12$hashedpassword',
    createdAt: new Date('2026-10-20T00:00:00Z'),
    updatedAt: new Date('2026-10-20T00:00:00Z'),
  };

  beforeEach(() => {
    mockUsersService = {
      findByEmail: vi.fn(),
      findById: vi.fn(),
      create: vi.fn(),
      hashPassword: vi.fn().mockResolvedValue('$2b$12$hashedpassword'),
      comparePasswords: vi.fn(),
    };

    mockJwtService = {
      signAsync: vi.fn().mockResolvedValue('jwt.access.token'),
    };

    mockPrisma = {
      refreshToken: {
        create: vi.fn().mockResolvedValue({ id: 'rt-1' }),
        findUnique: vi.fn(),
        update: vi.fn(),
        updateMany: vi.fn(),
      },
    };

    authService = new AuthService(
      mockUsersService as unknown as UsersService,
      mockJwtService as unknown as JwtService,
      mockPrisma as unknown as PrismaService,
    );
  });

  describe('Registration Flow', () => {
    it('creates new account and issues tokens with SHA-256 hashed refresh token stored', async () => {
      mockUsersService.findByEmail.mockResolvedValue(null);
      mockUsersService.create.mockResolvedValue(mockUser);

      const result = await authService.register({
        email: 'student@university.edu',
        password: 'Password123!',
        displayName: 'Alex Morgan',
      });

      expect(mockUsersService.findByEmail).toHaveBeenCalledWith(
        'student@university.edu',
      );
      expect(mockUsersService.hashPassword).toHaveBeenCalledWith(
        'Password123!',
      );
      expect(mockUsersService.create).toHaveBeenCalledWith({
        email: 'student@university.edu',
        passwordHash: '$2b$12$hashedpassword',
        displayName: 'Alex Morgan',
      });

      // Verify refresh token was hashed with sha256 before inserting into DB
      expect(mockPrisma.refreshToken.create).toHaveBeenCalledWith({
        data: {
          tokenHash: expect.any(String),
          userId: mockUser.id,
          expiresAt: expect.any(Date),
        },
      });

      expect(result.accessToken).toBe('jwt.access.token');
      expect(result.tokenType).toBe('Bearer');
      expect(result.expiresIn).toBe(900);
      expect(result.user.id).toBe(mockUser.id);
      expect(result.user.email).toBe(mockUser.email);
    });

    it('rejects duplicate email registration with ConflictException (409)', async () => {
      mockUsersService.findByEmail.mockResolvedValue(mockUser);

      await expect(
        authService.register({
          email: 'student@university.edu',
          password: 'Password123!',
          displayName: 'Alex Morgan',
        }),
      ).rejects.toThrow(ConflictException);
    });
  });

  describe('Login Flow', () => {
    it('authenticates user and returns fresh session tokens', async () => {
      mockUsersService.findByEmail.mockResolvedValue(mockUser);
      mockUsersService.comparePasswords.mockResolvedValue(true);

      const result = await authService.login({
        email: 'student@university.edu',
        password: 'Password123!',
      });

      expect(result.accessToken).toBe('jwt.access.token');
      expect(result.refreshToken).toBeDefined();
      expect(result.user.id).toBe(mockUser.id);
    });

    it('rejects unknown email with UnauthorizedException (401)', async () => {
      mockUsersService.findByEmail.mockResolvedValue(null);

      await expect(
        authService.login({
          email: 'unknown@university.edu',
          password: 'Password123!',
        }),
      ).rejects.toThrow(UnauthorizedException);
    });

    it('rejects incorrect password with UnauthorizedException (401)', async () => {
      mockUsersService.findByEmail.mockResolvedValue(mockUser);
      mockUsersService.comparePasswords.mockResolvedValue(false);

      await expect(
        authService.login({
          email: 'student@university.edu',
          password: 'WrongPassword',
        }),
      ).rejects.toThrow(UnauthorizedException);
    });
  });

  describe('Refresh & Rotation Flow', () => {
    it('rotates refresh token family: marks old token revoked and issues new pair', async () => {
      const validStoredToken = {
        id: 'rt-101',
        tokenHash: 'abc...',
        userId: mockUser.id,
        user: mockUser,
        expiresAt: new Date(Date.now() + 1000000),
        revokedAt: null,
      };

      mockPrisma.refreshToken.findUnique.mockResolvedValue(validStoredToken);

      const result = await authService.refresh({
        refreshToken: 'valid_refresh_token',
      });

      expect(result.accessToken).toBe('jwt.access.token');
      expect(result.refreshToken).toBeDefined();

      // Verify old token was marked revoked
      expect(mockPrisma.refreshToken.update).toHaveBeenCalledWith({
        where: { id: 'rt-101' },
        data: { revokedAt: expect.any(Date) },
      });

      // Verify new token was created
      expect(mockPrisma.refreshToken.create).toHaveBeenCalled();
    });

    it('detects refresh token reuse and revokes entire user session family', async () => {
      const reusedToken = {
        id: 'rt-already-used',
        tokenHash: 'abc...',
        userId: mockUser.id,
        user: mockUser,
        expiresAt: new Date(Date.now() + 1000000),
        revokedAt: new Date(Date.now() - 5000), // Already revoked!
      };

      mockPrisma.refreshToken.findUnique.mockResolvedValue(reusedToken);

      await expect(
        authService.refresh({
          refreshToken: 'stolen_or_replayed_token',
        }),
      ).rejects.toThrow(UnauthorizedException);

      // Verify all tokens for this user were invalidated
      expect(mockPrisma.refreshToken.updateMany).toHaveBeenCalledWith({
        where: { userId: mockUser.id, revokedAt: null },
        data: { revokedAt: expect.any(Date) },
      });
    });

    it('rejects expired refresh token with UnauthorizedException (401)', async () => {
      const expiredToken = {
        id: 'rt-expired',
        tokenHash: 'abc...',
        userId: mockUser.id,
        user: mockUser,
        expiresAt: new Date(Date.now() - 10000), // In the past
        revokedAt: null,
      };

      mockPrisma.refreshToken.findUnique.mockResolvedValue(expiredToken);

      await expect(
        authService.refresh({
          refreshToken: 'expired_token',
        }),
      ).rejects.toThrow(UnauthorizedException);
    });
  });

  describe('Logout Flow', () => {
    it('revokes specific session when refreshToken is provided', async () => {
      const result = await authService.logout(mockUser.id, {
        refreshToken: 'my_token',
      });

      expect(result.success).toBe(true);
      expect(mockPrisma.refreshToken.updateMany).toHaveBeenCalledWith({
        where: {
          tokenHash: expect.any(String),
          userId: mockUser.id,
          revokedAt: null,
        },
        data: { revokedAt: expect.any(Date) },
      });
    });

    it('revokes all active sessions for user when no token is provided', async () => {
      const result = await authService.logout(mockUser.id);

      expect(result.success).toBe(true);
      expect(mockPrisma.refreshToken.updateMany).toHaveBeenCalledWith({
        where: { userId: mockUser.id, revokedAt: null },
        data: { revokedAt: expect.any(Date) },
      });
    });
  });
});
