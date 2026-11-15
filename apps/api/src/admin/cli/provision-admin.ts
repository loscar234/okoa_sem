import { AccountStatus, PrismaClient, UserRole } from '@prisma/client';
import * as bcrypt from 'bcrypt';
import { createInterface } from 'node:readline/promises';
import { stdin as input, stdout as output } from 'node:process';

const SALT_ROUNDS = 12;

interface ParsedArgs {
  email?: string;
  name?: string;
  passwordStdin: boolean;
  force: boolean;
}

function parseCliArgs(argv: string[]): ParsedArgs {
  const args: ParsedArgs = { passwordStdin: false, force: false };
  for (let i = 0; i < argv.length; i += 1) {
    const flag = argv[i];
    if (flag === '--email' && argv[i + 1]) {
      args.email = argv[i + 1];
      i += 1;
    } else if (flag === '--name' && argv[i + 1]) {
      args.name = argv[i + 1];
      i += 1;
    } else if (flag === '--password-stdin') {
      args.passwordStdin = true;
    } else if (flag === '--force' || flag === '-f') {
      args.force = true;
    }
  }
  return args;
}

export function validateStrongPassword(password: string): string | null {
  if (password.length < 12) {
    return 'Password must be at least 12 characters long.';
  }
  if (!/[A-Z]/.test(password)) {
    return 'Password must include at least one uppercase letter.';
  }
  if (!/[a-z]/.test(password)) {
    return 'Password must include at least one lowercase letter.';
  }
  if (!/\d/.test(password)) {
    return 'Password must include at least one digit.';
  }
  if (!/[^A-Za-z0-9]/.test(password)) {
    return 'Password must include at least one special character.';
  }
  return null;
}

async function readPasswordFromStdin(): Promise<string> {
  const chunks: Buffer[] = [];
  for await (const chunk of process.stdin) {
    chunks.push(Buffer.isBuffer(chunk) ? chunk : Buffer.from(String(chunk)));
  }
  return Buffer.concat(chunks).toString('utf8').replace(/[\r\n]+$/, '');
}

async function resolvePassword(args: ParsedArgs): Promise<string> {
  if (args.passwordStdin) {
    return readPasswordFromStdin();
  }
  const fromEnv = process.env.ADMIN_BOOTSTRAP_PASSWORD;
  if (fromEnv && fromEnv.trim().length > 0) {
    return fromEnv;
  }

  if (!input.isTTY) {
    throw new Error(
      'No password supplied. Provide ADMIN_BOOTSTRAP_PASSWORD environment variable, --password-stdin, or run in an interactive TTY.',
    );
  }

  const rl = createInterface({ input, output });
  try {
    const entered = await rl.question('Enter administrator password (min 12 chars, mixed complexity): ');
    const confirm = await rl.question('Confirm administrator password: ');
    if (entered !== confirm) {
      throw new Error('Passwords did not match.');
    }
    return entered;
  } finally {
    rl.close();
  }
}

async function main() {
  const args = parseCliArgs(process.argv.slice(2));
  const rawEmail = args.email || process.env.ADMIN_BOOTSTRAP_EMAIL;
  const rawName = args.name || process.env.ADMIN_BOOTSTRAP_NAME || 'OKOA SEM Administrator';

  if (!rawEmail || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(rawEmail.trim())) {
    throw new Error(
      'Valid administrator email is required (--email admin@example.com or ADMIN_BOOTSTRAP_EMAIL).',
    );
  }

  const email = rawEmail.trim().toLowerCase();
  const displayName = rawName.trim();
  const password = await resolvePassword(args);
  const allowBypass = args.force || process.env.ADMIN_FORCE_ALLOW === 'true';
  const passwordError = allowBypass ? null : validateStrongPassword(password);
  if (passwordError) {
    throw new Error(passwordError);
  }

  const passwordHash = await bcrypt.hash(password, SALT_ROUNDS);
  const prisma = new PrismaClient();
  try {
    const existing = await prisma.user.findUnique({ where: { email } });
    const admin = existing
      ? await prisma.user.update({
          where: { id: existing.id },
          data: {
            displayName,
            passwordHash,
            role: UserRole.ADMIN,
            status: AccountStatus.ACTIVE,
            failedLoginAttempts: 0,
            lockedUntil: null,
          },
          select: { id: true, email: true, displayName: true, role: true, status: true },
        })
      : await prisma.user.create({
          data: {
            email,
            displayName,
            passwordHash,
            role: UserRole.ADMIN,
            status: AccountStatus.ACTIVE,
          },
          select: { id: true, email: true, displayName: true, role: true, status: true },
        });

    await prisma.adminAuditLog.create({
      data: {
        actorAdminId: admin.id,
        actorEmail: admin.email,
        action: existing ? 'ADMIN_ACCOUNT_UPDATED_CLI' : 'ADMIN_ACCOUNT_PROVISIONED_CLI',
        targetType: 'USER',
        targetId: admin.id,
        outcome: 'SUCCESS',
        metadata: { via: 'cli' },
      },
    });

    console.log(
      `Administrator ready: ${admin.email} (id=${admin.id}, role=${admin.role}, status=${admin.status})`,
    );
  } finally {
    await prisma.$disconnect();
  }
}

const isEntrypoint = process.argv[1]?.includes('provision-admin');
if (isEntrypoint) {
  main().catch((err: unknown) => {
    console.error(`Provisioning failed: ${(err as Error).message}`);
    process.exit(1);
  });
}
