# Migration Safety Procedure

OKOA SEM runs a read-only migration preflight before applying Prisma migrations. The preflight is implemented in `apps/api/scripts/migration-preflight.mjs` and exposed as `npm run migration:preflight`.

The preflight requires `DATABASE_URL` and inspects the target database before migration execution. It records the existing public tables, foreign-key and other constraints, and row counts for every existing table. It also identifies pending Prisma migrations and scans their SQL for destructive operations such as `DROP TABLE`, `DROP COLUMN`, `DROP CONSTRAINT`, `TRUNCATE`, and `DELETE FROM`.

The command produces a JSON report and exits non-zero when a destructive operation is detected. A destructive migration must not be applied automatically. The migration must first be reviewed against the live relationships, constraints, and records, with a backup and an explicit approval recorded separately.

Backend Quality CI provisions a disposable PostgreSQL 16 database, runs this preflight, applies migrations, and then runs backend tests. This is the safe development/test database verification required for migration changes.

For a production deployment, run the following from `apps/api` using the intended production connection string, without exposing the value in shell history or logs:

```powershell
$env:DATABASE_URL = "<production-connection-string>"
npm run migration:preflight
```

Review the JSON output before running `npx prisma migrate deploy`. The current admin and synchronization migration is additive: it adds columns, enum values, tables, indexes, and foreign keys; it contains no detected destructive operation.
