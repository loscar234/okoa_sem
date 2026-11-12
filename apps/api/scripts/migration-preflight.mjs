import { readFile } from "node:fs/promises";
import { readdir } from "node:fs/promises";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { PrismaClient } from "@prisma/client";

const apiRoot = fileURLToPath(new URL("..", import.meta.url));
const migrationsRoot = join(apiRoot, "prisma", "migrations");
const prisma = new PrismaClient();

const quoteIdentifier = (value) => `"${String(value).replaceAll('"', '""')}"`;

async function pendingMigrationSql() {
  const entries = await readdir(migrationsRoot, { withFileTypes: true });
  const migrations = [];
  for (const entry of entries.filter((item) => item.isDirectory()).sort((a, b) => a.name.localeCompare(b.name))) {
    const sqlPath = join(migrationsRoot, entry.name, "migration.sql");
    try {
      const sql = await readFile(sqlPath, "utf8");
      migrations.push({ name: entry.name, sql });
    } catch {
      // Ignore directories without a migration.sql file.
    }
  }

  const appliedRows = await prisma.$queryRawUnsafe(
    'SELECT "migration_name" FROM "_prisma_migrations" WHERE "finished_at" IS NOT NULL',
  ).catch(() => []);
  const applied = new Set(appliedRows.map((row) => row.migration_name));
  return migrations.filter((migration) => !applied.has(migration.name));
}

async function main() {
  if (!process.env.DATABASE_URL) {
    throw new Error("DATABASE_URL is required for migration:preflight");
  }

  const tables = await prisma.$queryRawUnsafe(`
    SELECT table_name
    FROM information_schema.tables
    WHERE table_schema = 'public'
      AND table_type = 'BASE TABLE'
      AND table_name <> '_prisma_migrations'
    ORDER BY table_name
  `);

  const constraints = await prisma.$queryRawUnsafe(`
    SELECT tc.table_name, tc.constraint_name, tc.constraint_type,
           kcu.column_name, ccu.table_name AS referenced_table,
           ccu.column_name AS referenced_column
    FROM information_schema.table_constraints tc
    LEFT JOIN information_schema.key_column_usage kcu
      ON tc.constraint_name = kcu.constraint_name
     AND tc.table_schema = kcu.table_schema
    LEFT JOIN information_schema.constraint_column_usage ccu
      ON tc.constraint_name = ccu.constraint_name
     AND tc.table_schema = ccu.table_schema
    WHERE tc.table_schema = 'public'
    ORDER BY tc.table_name, tc.constraint_name, kcu.ordinal_position
  `);

  const records = [];
  for (const table of tables) {
    const tableName = table.table_name;
    const result = await prisma.$queryRawUnsafe(
      `SELECT COUNT(*)::bigint AS count FROM ${quoteIdentifier(tableName)}`,
    );
    records.push({ table: tableName, count: Number(result[0].count) });
  }

  const pending = await pendingMigrationSql();
  const destructivePattern = /\b(?:DROP\s+(?:TABLE|COLUMN|CONSTRAINT|INDEX|TYPE)|TRUNCATE(?:\s+TABLE)?|DELETE\s+FROM)\b/gi;
  const destructive = pending.flatMap(({ name, sql }) =>
    [...sql.matchAll(destructivePattern)].map((match) => ({ migration: name, statement: match[0] })),
  );
  const reviewedAllowlist = new Set(
    (process.env.MIGRATION_PREFLIGHT_REVIEWED_ALLOWLIST ?? "")
      .split(",")
      .map((name) => name.trim())
      .filter(Boolean),
  );
  const unreviewedDestructive = destructive.filter(
    ({ migration }) => !reviewedAllowlist.has(migration),
  );

  const report = {
    database: process.env.DATABASE_URL.replace(/:[^:@/]+@/, ":***@"),
    inspectedAt: new Date().toISOString(),
    tables: tables.map((table) => table.table_name),
    constraints,
    records,
    pendingMigrations: pending.map((migration) => migration.name),
    destructiveOperations: destructive,
    reviewedDestructiveMigrations: [...reviewedAllowlist].filter((migration) =>
      destructive.some((operation) => operation.migration === migration),
    ),
    unreviewedDestructiveOperations: unreviewedDestructive,
  };
  console.log(JSON.stringify(report, null, 2));

  if (unreviewedDestructive.length > 0) {
    throw new Error(
      "Unreviewed destructive migration operation detected. Review and explicitly approve it before deployment.",
    );
  }
}

try {
  await main();
} finally {
  await prisma.$disconnect();
}
