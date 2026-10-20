import { describe, expect, it, vi, beforeEach } from 'vitest';
import { UsersService } from './users.service.js';
import { PrismaService } from '../prisma/prisma.service.js';

describe('UsersService', () => {
  let usersService: UsersService;
  let mockPrisma: any;

  beforeEach(() => {
    mockPrisma = {
      user: {
        create: vi.fn(),
        findUnique: vi.fn(),
      },
    };
    usersService = new UsersService(mockPrisma as unknown as PrismaService);
  });

  describe('Password Hashing & Verification', () => {
    it('b) securely hashes passwords with bcrypt and verifies matching plaintext', async () => {
      const plaintext = 'SuperSecret123!';
      const hash1 = await usersService.hashPassword(plaintext);
      const hash2 = await usersService.hashPassword(plaintext);

      // Verify hash starts with bcrypt prefix ($2a$ or $2b$) and cost factor 12
      expect(hash1).toMatch(/^\$2[ab]\$12\$/);
      // Different salts produce different hashes
      expect(hash1).not.toBe(hash2);

      // Validates correctly
      const isValid = await usersService.comparePasswords(plaintext, hash1);
      expect(isValid).toBe(true);

      // Rejects invalid password
      const isInvalid = await usersService.comparePasswords('WrongPass', hash1);
      expect(isInvalid).toBe(false);
    }, 15000);
  });

  describe('User Creation & Retrieval', () => {
    it('creates user with lowercased, trimmed email', async () => {
      const fakeUser = {
        id: 'usr-123',
        email: 'student@example.com',
        displayName: 'John Doe',
        passwordHash: '$2b$12$...',
        createdAt: new Date(),
        updatedAt: new Date(),
      };
      mockPrisma.user.create.mockResolvedValue(fakeUser);

      const result = await usersService.create({
        email: '  STUDENT@Example.com  ',
        displayName: '  John Doe  ',
        passwordHash: '$2b$12$...',
      });

      expect(mockPrisma.user.create).toHaveBeenCalledWith({
        data: {
          email: 'student@example.com',
          displayName: 'John Doe',
          passwordHash: '$2b$12$...',
        },
      });
      expect(result.id).toBe('usr-123');
    });

    it('finds user by email with lowercasing', async () => {
      mockPrisma.user.findUnique.mockResolvedValue({ id: 'usr-123' });

      await usersService.findByEmail('USER@DOMAIN.COM');

      expect(mockPrisma.user.findUnique).toHaveBeenCalledWith({
        where: { email: 'user@domain.com' },
      });
    });

    it('finds user by ID', async () => {
      mockPrisma.user.findUnique.mockResolvedValue({ id: 'usr-123' });

      await usersService.findById('usr-123');

      expect(mockPrisma.user.findUnique).toHaveBeenCalledWith({
        where: { id: 'usr-123' },
      });
    });
  });
});
