# Migration Safety Procedure

OKOA SEM runs a read-only migration preflight before applying Prisma migrations. The preflight is implemented in `apps/api/scripts/migration-preflight.mjs` and exposed as `npm run migration:preflight`.

The preflight requires `DATABASE_URL` and inspects the target database before migration execution. It records the existing public tables, foreign-key and other constraints, and row counts for every existing table. It also identifies pending Prisma migrations and scans their SQL for destructive operations such as `DROP TABLE`, `DROP COLUMN`, `DROP CONSTRAINT`, `TRUNCATE`, and `DELETE FROM`.

The command produces a JSON report and exits non-zero when an unreviewed destructive operation is detected. A destructive migration must not be applied automatically. The migration must first be reviewed against the live relationships, constraints, and records, with a backup and an explicit approval recorded separately. Reviewed migration names may be supplied through `MIGRATION_PREFLIGHT_REVIEWED_ALLOWLIST`; the report still lists every destructive operation and distinguishes reviewed from unreviewed operations.

Backend Quality CI provisions a disposable PostgreSQL 16 database, runs this preflight, applies migrations, and then runs backend tests. The CI-only allowlist contains the historical migration `20261108085808_sync_task_template_and_payment_task_id`, which drops the legacy `daily_schedules` table and removes obsolete columns after the schema transition. That migration is explicitly reported as destructive; it is allowlisted only so the clean test database can replay the repository's historical migration chain. New destructive migrations are not allowlisted.

For a production deployment, run the following from `apps/api` using the intended production connection string, without exposing the value in shell history or logs:

```powershell
$env:DATABASE_URL = "<production-connection-string>"
npm run migration:preflight
```

Review the JSON output before running `npx prisma migrate deploy`. The current admin and synchronization migration is additive: it adds columns, enum values, tables, indexes, and foreign keys; it contains no destructive operation. Do not copy the CI allowlist to production without reviewing the live database, backup, relationships, constraints, and records first.

The unresolved production concern is the historical `20261108085808` migration: it is destructive by design and may lose legacy data if those objects still contain records. This remediation does not rewrite an already-published Prisma migration. A production deployment where that migration is still pending must stop for a live-data review and explicit approval rather than bypassing the preflight.
