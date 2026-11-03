CREATE TYPE "PaymentTransactionStatus" AS ENUM ('DISPATCHING', 'PENDING_USER_INPUT', 'PENDING_GATEWAY_VERIFICATION', 'PENDING_PAYMENT_EVIDENCE', 'PAID_AVAILABLE', 'CONSUMED', 'FAILED', 'DISPATCH_UNCERTAIN');
CREATE TYPE "PaidOverrideType" AS ENUM ('FULL', 'PARTIAL');

ALTER TABLE "schedule_occurrences"
  ADD COLUMN "actualStartTime" TIMESTAMP(3),
  ADD COLUMN "actualEndTime" TIMESTAMP(3);

CREATE TABLE "payment_transactions" (
  "id" TEXT NOT NULL,
  "userId" TEXT NOT NULL,
  "occurrenceId" TEXT NOT NULL,
  "idempotencyKey" TEXT NOT NULL,
  "phoneNumber" TEXT NOT NULL,
  "amount" DECIMAL(10,2) NOT NULL,
  "status" "PaymentTransactionStatus" NOT NULL DEFAULT 'DISPATCHING',
  "merchantRequestId" TEXT,
  "checkoutRequestId" TEXT,
  "mpesaReceiptNumber" TEXT,
  "resultCode" INTEGER,
  "resultDescription" TEXT,
  "callbackPayload" JSONB,
  "overrideType" "PaidOverrideType",
  "partialStartTime" TIMESTAMP(3),
  "consumedAt" TIMESTAMP(3),
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL,
  CONSTRAINT "payment_transactions_pkey" PRIMARY KEY ("id")
);

ALTER TABLE "override_records"
  ADD COLUMN "paymentTransactionId" TEXT;

CREATE UNIQUE INDEX "payment_transactions_userId_idempotencyKey_key" ON "payment_transactions"("userId", "idempotencyKey");
CREATE UNIQUE INDEX "payment_transactions_checkoutRequestId_key" ON "payment_transactions"("checkoutRequestId");
CREATE UNIQUE INDEX "override_records_paymentTransactionId_key" ON "override_records"("paymentTransactionId");
CREATE INDEX "payment_transactions_userId_occurrenceId_status_idx" ON "payment_transactions"("userId", "occurrenceId", "status");
CREATE INDEX "payment_transactions_merchantRequestId_idx" ON "payment_transactions"("merchantRequestId");

ALTER TABLE "payment_transactions" ADD CONSTRAINT "payment_transactions_userId_fkey" FOREIGN KEY ("userId") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "payment_transactions" ADD CONSTRAINT "payment_transactions_occurrenceId_fkey" FOREIGN KEY ("occurrenceId") REFERENCES "schedule_occurrences"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "override_records" ADD CONSTRAINT "override_records_paymentTransactionId_fkey" FOREIGN KEY ("paymentTransactionId") REFERENCES "payment_transactions"("id") ON DELETE SET NULL ON UPDATE CASCADE;
