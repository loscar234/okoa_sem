import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
  UnauthorizedException,
} from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import crypto from 'node:crypto';
import * as bcrypt from 'bcrypt';
import { PrismaService } from '../prisma/prisma.service.js';
import { UsersService } from '../users/users.service.js';
import { LoginDto } from './dto/login.dto.js';
import { LogoutDto } from './dto/logout.dto.js';
import { RefreshDto } from './dto/refresh.dto.js';
import { RegisterDto } from './dto/register.dto.js';
import { ForgotPasswordDto, ResetPasswordDto } from './dto/password-recovery.dto.js';

@Injectable()
export class AuthService {
  private static readonly ACCESS_TOKEN_EXPIRY = '15m';
  private static readonly ACCESS_TOKEN_TTL_SECONDS = 900;
  private static readonly REFRESH_TOKEN_DAYS = 7;


  constructor(
    private readonly usersService: UsersService,
    private readonly jwtService: JwtService,
    private readonly prisma: PrismaService,
  ) {}

  private hashToken(token: string): string {
    return crypto.createHash('sha256').update(token).digest('hex');
  }

  private generateRefreshToken(): string {
    return crypto.randomBytes(32).toString('hex');
  }

  private async generateTokens(user: { id: string; email: string }) {
    const accessToken = await this.jwtService.signAsync(
      { sub: user.id, email: user.email },
      { expiresIn: AuthService.ACCESS_TOKEN_EXPIRY },
    );

    const rawRefreshToken = this.generateRefreshToken();
    const tokenHash = this.hashToken(rawRefreshToken);
    const expiresAt = new Date(
      Date.now() + AuthService.REFRESH_TOKEN_DAYS * 24 * 60 * 60 * 1000,
    );

    await this.prisma.refreshToken.create({
      data: {
        tokenHash,
        userId: user.id,
        expiresAt,
      },
    });

    return {
      accessToken,
      refreshToken: rawRefreshToken,
      tokenType: 'Bearer',
      expiresIn: AuthService.ACCESS_TOKEN_TTL_SECONDS,
    };
  }

  async register(dto: RegisterDto) {
    const existing = await this.usersService.findByEmail(dto.email);
    if (existing) {
      throw new ConflictException(
        'An account with this email address already exists.',
      );
    }

    const passwordHash = await this.usersService.hashPassword(dto.password);
    const user = await this.usersService.create({
      email: dto.email,
      passwordHash,
      displayName: dto.displayName,
    });

    const tokens = await this.generateTokens(user);

    return {
      ...tokens,
      user: {
        id: user.id,
        email: user.email,
        displayName: user.displayName,
        createdAt: user.createdAt.toISOString(),
      },
    };
  }

  async login(dto: LoginDto) {
    const user = await this.usersService.findByEmail(dto.email);
    if (!user) {
      throw new UnauthorizedException('Invalid email or password.');
    }

    const isPasswordValid = await this.usersService.comparePasswords(
      dto.password,
      user.passwordHash,
    );
    if (!isPasswordValid) {
      throw new UnauthorizedException('Invalid email or password.');
    }

    const tokens = await this.generateTokens(user);

    return {
      ...tokens,
      user: {
        id: user.id,
        email: user.email,
        displayName: user.displayName,
        createdAt: user.createdAt.toISOString(),
      },
    };
  }

  async refresh(dto: RefreshDto) {
    const tokenHash = this.hashToken(dto.refreshToken);

    const storedToken = await this.prisma.refreshToken.findUnique({
      where: { tokenHash },
      include: { user: true },
    });

    if (!storedToken) {
      throw new UnauthorizedException('Invalid or expired refresh token.');
    }

    // Reuse detection: if already revoked, revoke all tokens for this user family
    if (storedToken.revokedAt) {
      await this.prisma.refreshToken.updateMany({
        where: { userId: storedToken.userId, revokedAt: null },
        data: { revokedAt: new Date() },
      });
      throw new UnauthorizedException(
        'Refresh token reuse detected. Session invalidated.',
      );
    }

    // Check expiration
    if (new Date() >= storedToken.expiresAt) {
      throw new UnauthorizedException('Refresh token has expired.');
    }

    // Rotate: revoke consumed token and issue a fresh pair
    await this.prisma.refreshToken.update({
      where: { id: storedToken.id },
      data: { revokedAt: new Date() },
    });

    const tokens = await this.generateTokens(storedToken.user);

    return {
      accessToken: tokens.accessToken,
      refreshToken: tokens.refreshToken,
      tokenType: tokens.tokenType,
      expiresIn: tokens.expiresIn,
    };
  }

  // --- NEW: Password Recovery Methods ---

  async forgotPassword(dto: ForgotPasswordDto) {
    const user = await this.prisma.user.findUnique({ where: { email: dto.email } });
    
    if (!user) {
      // Return success anyway to prevent hackers from guessing valid emails
      return { message: 'If an account exists, a recovery code has been sent.' };
    }

    // Generate a cryptographically secure 6-digit code and store only its hash.
    const resetCode = crypto.randomInt(100000, 1000000).toString();
    const resetCodeHash = this.hashToken(resetCode);
    const resetCodeExpires = new Date(Date.now() + 15 * 60 * 1000); // Expires in 15 mins

    // Save code to database
    await this.prisma.user.update({
      where: { id: user.id },
      data: { resetCode: resetCodeHash, resetCodeExpires },
    });

    // Send email using production-ready HTTP API (Port 443 - Bypasses ISP SMTP Blocks)
    try {
      const response = await fetch('https://api.brevo.com/v3/smtp/email', {
        method: 'POST',
        headers: {
          'api-key': process.env.EMAIL_API_KEY || '',
          'Content-Type': 'application/json',
          'Accept': 'application/json'
        },
        body: JSON.stringify({
          sender: {
            name: process.env.EMAIL_SENDER_NAME || 'OKOA SEM Support',
            email: process.env.EMAIL_SENDER_EMAIL || 'no-reply@example.invalid',
          },
          to: [{ email: user.email, name: user.displayName }],
          subject: 'Your OKOA SEM Password Reset Code',
          textContent: `Hello ${user.displayName},\n\nYour password reset code is: ${resetCode}\n\nThis code will expire in 15 minutes. If you did not request this, please ignore this email.`
        })
      });

      if (!response.ok) {
        console.error('Email API request failed with status:', response.status);
      }
    } catch (error) {
      console.error('Failed to execute HTTP Email Request:', error);
    }

    return { message: 'If an account exists, a recovery code has been sent.' };
  }

  async resetPassword(dto: ResetPasswordDto) {
    const user = await this.prisma.user.findUnique({ where: { email: dto.email } });
    
    // Check if user exists, code matches, and code is not expired
    const suppliedCodeHash = this.hashToken(dto.code.trim());
    const codeMatches = user?.resetCode && user.resetCode.length === suppliedCodeHash.length
      ? crypto.timingSafeEqual(Buffer.from(user.resetCode), Buffer.from(suppliedCodeHash))
      : false;
    if (!user || !codeMatches || !user.resetCodeExpires || user.resetCodeExpires < new Date()) {
      throw new BadRequestException('Invalid or expired recovery code');
    }

    // Hash the new password
    const passwordHash = await bcrypt.hash(dto.newPassword, 10);

    // Update database and clear the recovery code
    await this.prisma.user.update({
      where: { id: user.id },
      data: { 
        passwordHash,
        resetCode: null,
        resetCodeExpires: null 
      },
    });

    return { message: 'Password has been successfully reset' };
  }

  // ----------------------------------------

  async logout(userId: string, dto?: LogoutDto) {
    if (dto?.refreshToken) {
      const tokenHash = this.hashToken(dto.refreshToken);
      await this.prisma.refreshToken.updateMany({
        where: { tokenHash, userId, revokedAt: null },
        data: { revokedAt: new Date() },
      });
    } else {
      // Revoke all active sessions for this user
      await this.prisma.refreshToken.updateMany({
        where: { userId, revokedAt: null },
        data: { revokedAt: new Date() },
      });
    }

    return {
      success: true,
      message: 'Logged out successfully',
    };
  }

  async listSessions(userId: string) {
    const sessions = await this.prisma.refreshToken.findMany({
      where: {
        userId,
        revokedAt: null,
        expiresAt: { gt: new Date() },
      },
      select: {
        id: true,
        createdAt: true,
        expiresAt: true,
      },
      orderBy: {
        createdAt: 'desc',
      },
    });

    return sessions.map((s) => ({
      id: s.id,
      createdAt: s.createdAt.toISOString(),
      expiresAt: s.expiresAt.toISOString(),
    }));
  }

  async revokeSession(userId: string, sessionId: string) {
    const session = await this.prisma.refreshToken.findFirst({
      where: {
        id: sessionId,
        userId,
      },
    });

    if (!session) {
      throw new NotFoundException('Session not found.');
    }

    await this.prisma.refreshToken.update({
      where: { id: sessionId },
      data: { revokedAt: new Date() },
    });

    return {
      success: true,
      message: 'Device session revoked successfully.',
    };
  }

  async deleteAccount(userId: string) {
    return this.usersService.deleteAccount(userId);
  }
}
