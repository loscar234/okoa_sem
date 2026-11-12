import { Injectable, NotFoundException } from '@nestjs/common';
import bcrypt from 'bcrypt';
import { PrismaService } from '../prisma/prisma.service.js';

@Injectable()
export class UsersService {
  private static readonly SALT_ROUNDS = 12;

  constructor(private readonly prisma: PrismaService) {}

  async hashPassword(password: string): Promise<string> {
    return bcrypt.hash(password, UsersService.SALT_ROUNDS);
  }

  async comparePasswords(password: string, hash: string): Promise<boolean> {
    return bcrypt.compare(password, hash);
  }

  async create(data: {
    email: string;
    passwordHash: string;
    displayName: string;
  }) {
    return this.prisma.user.create({
      data: {
        email: data.email.trim().toLowerCase(),
        passwordHash: data.passwordHash,
        displayName: data.displayName.trim(),
      },
    });
  }

  async findByEmail(email: string) {
    return this.prisma.user.findUnique({
      where: {
        email: email.trim().toLowerCase(),
      },
    });
  }

  async findById(id: string) {
    return this.prisma.user.findUnique({
      where: { id },
    });
  }

  async deleteAccount(userId: string) {
    return this.prisma.$transaction(async (tx) => {
      const user = await tx.user.findUnique({
        where: { id: userId },
      });
      if (!user) {
        throw new NotFoundException('User not found.');
      }

      if (tx.adminSession) await tx.adminSession.deleteMany({ where: { adminUserId: userId } });
      await tx.refreshToken.deleteMany({ where: { userId } });
      if (tx.restrictionEvent) await tx.restrictionEvent.deleteMany({ where: { userId } });
      if (tx.syncBatchLog) await tx.syncBatchLog.deleteMany({ where: { userId } });
      if (tx.syncProcessedMutation) await tx.syncProcessedMutation.deleteMany({ where: { userId } });
      await tx.auditLog.deleteMany({ where: { userId } });
      await tx.overrideRecord.deleteMany({ where: { userId } });
      if (tx.paymentTransaction) await tx.paymentTransaction.deleteMany({ where: { userId } });
      await tx.completionRecord.deleteMany({ where: { userId } });
      await tx.scheduleOccurrence.deleteMany({ where: { userId } });
      await tx.scheduleTemplate.deleteMany({ where: { userId } });
      await tx.task.deleteMany({ where: { userId } });
      await tx.user.delete({ where: { id: userId } });

      return {
        success: true,
        message:
          'Account and all associated personal data permanently deleted.',
      };
    });
  }
}

