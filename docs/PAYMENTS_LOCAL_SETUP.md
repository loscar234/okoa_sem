# OKOA SEM payments: local setup and verification

The payment module is backend-authoritative. The client never treats a local STK event as payment success. A payment becomes usable only after the API records a verified Daraja success callback or a successful Daraja status query.

## Local setup

1. Copy `apps/api/.env.example` to `apps/api/.env` and provide a PostgreSQL `DATABASE_URL` and a long random `JWT_SECRET`.
2. Keep `DARAJA_*` variables empty for ordinary offline development. The API will return a recoverable `DISPATCH_UNCERTAIN` state instead of pretending that a payment succeeded.
3. For Daraja sandbox testing, provide the sandbox consumer key/secret, shortcode, passkey, and a publicly reachable HTTPS `DARAJA_CALLBACK_URL` ending in `/payments/daraja/callback`.
4. From `apps/api`, run `npm install`, `npx prisma generate`, apply migrations with `npx prisma migrate deploy`, and run `npm run build`.
5. From `apps/mobile`, run `flutter pub get` and `flutter analyze` when Flutter is installed. The mobile base URL currently follows the existing `AuthInterceptor.defaultBaseUrl`; update that project setting for the target device/network rather than hard-coding a production endpoint.

## Payment lifecycle

`POST /payments/initiate` creates or recovers one idempotent transaction for an occurrence. `GET /payments/occurrences/:occurrenceId/active` recovers pending or paid-available transactions. `POST /payments/:transactionId/refresh` reconciles pending state with Daraja. `POST /payments/:transactionId/consume` atomically consumes a paid entitlement and either cancels the occurrence for FULL or moves its start time for PARTIAL. `POST /payments/daraja/callback` is public for gateway reachability but accepts only callbacks matching a known checkout request.

The paid cap is three consumed entitlements per occurrence. The existing free two-per-day, 30-minute override policy is not changed by this module.

## Required verification

Run the backend build and focused service tests first. Then run the full backend suite and, on a Flutter-enabled workstation, the Flutter analyzer and payment tests. Use a real Daraja sandbox only after confirming the callback is reachable over HTTPS. Never commit `.env`, generated `dist`, dependency directories, or real credentials.
