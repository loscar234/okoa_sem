-- Add nullable IANA timezone columns for creation-timezone scheduling policy.
--
-- Policy (approved Decision 1 / Decision 2):
--   * Each schedule retains the timezone in which it was created.
--   * Existing schedules keep NULL when the original timezone cannot be
--     reliably established. NULL is never backfilled from the server clock,
--     the device clock, or a guessed geographic location.
--   * schedule_occurrences.timezone is denormalized from its template so
--     payment/override validation does not require a join for the common path.
--
-- Nullable columns keep this migration a no-op for existing data: no rows are
-- rewritten, no timestamps are reinterpreted.

ALTER TABLE "schedule_templates"
  ADD COLUMN "timezone" TEXT;

ALTER TABLE "schedule_occurrences"
  ADD COLUMN "timezone" TEXT;
