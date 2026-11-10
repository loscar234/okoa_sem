# Phase Zero Audit — OKOA SEM Public App Download Website

**Date:** 2026-11-10  
**Target Scope:** Standalone Public App Download Website (`apps/web/`)  
**Baseline Commit:** `004eab4` (`main`)

---

## 1. Repository Architecture Discovered

OKOA SEM is organized as a multi-project monorepo under `apps/`, with supporting documentation and CI workflows at the repository root:

- `apps/api/` — NestJS 11 (`@nestjs/common`, TypeScript) backend API backed by PostgreSQL + Prisma ORM (`apps/api/prisma/schema.prisma`). Exposes auth (JWT + refresh token sessions), tasks, one-time/recurring schedules, occurrence evaluation, manual/auto sync, and M-Pesa Daraja STK Push override payments (`PaymentTransaction`, default `KES 20`, `FULL` / `PARTIAL` resolution).
- `apps/mobile/` — Flutter + Dart Android application (`applicationId = "com.okoasem.mobile"`, `version: 1.0.0+1`, `minSdkVersion = 24` / Android 7.0, `targetSdkVersion = 36` / Android 16) using Riverpod state management, Drift/SQLite offline storage (`okoa_sem.sqlite`), `FlutterSecureStorage`, and native Kotlin Android enforcement services (`EnforcementForegroundService`, `EnforcementAccessibilityService`, `UsageStatsManager` detection, overlay `RestrictionScreen`, and hardware step-counter tracking).
- `poc/android-enforcement/` — Earlier Android enforcement proof-of-concept reference.
- `docs/` — Architecture, design system (`docs/phase-4/DESIGN_SYSTEM.md`), API contracts, privacy & retention policy (`docs/phase-11/PRIVACY_AND_RETENTION.md`), and merge policy.
- `.github/workflows/` — Existing CI pipelines: `mobile-quality.yml`, `android-quality.yml`, `backend-quality.yml`, and `security.yml` (Gitleaks + backend `npm audit`).
- **Root workspace tooling:** No root `package.json`, Turborepo, or Nx workspace manager exists. Node `v26.8.2` and npm `11.19.1` are installed locally.

---

## 2. Target Website Location

The public website will live inside its own isolated application directory:

- **`apps/web/`** — Next.js (App Router) + TypeScript + React + Tailwind CSS + Lucide icons (`lucide-react`), plus Vitest + React Testing Library for unit/component tests.

This follows the existing `apps/*` monorepo layout (`apps/api/`, `apps/mobile/`, `apps/web/`), keeps dependencies completely isolated in `apps/web/package.json`, and leaves `apps/api/` and `apps/mobile/` completely untouched.

---

## 3. Planned Files & Directory Structure

### Website Application (`apps/web/`)
- `apps/web/package.json`, `apps/web/package-lock.json`, `apps/web/tsconfig.json`, `apps/web/next.config.ts`, `apps/web/vitest.config.ts`, `apps/web/vitest.setup.tsx`, `apps/web/eslint.config.mjs`
- `apps/web/.env.example` — Non-secret environment variable template for APK metadata and support email
- `apps/web/README.md` — Setup, APK release publishing configuration, SHA-256 verification, and deployment guide
- `apps/web/public/brand/okoa-sem-icon.png` — Official OKOA SEM app icon copied from `apps/mobile/assets/branding/okoa_sem_icon.png`
- `apps/web/src/config/release.ts` — Centralized APK release & support contact configuration with strict URL/field validation
- `apps/web/src/data/features.ts` — Verified feature catalog matching implemented Flutter/Kotlin/NestJS behavior
- `apps/web/src/data/steps.ts` — Beginner onboarding guide, sideloading install steps, Android permissions reference, and FAQ entries
- `apps/web/src/data/privacy.ts` — Verified privacy/retention facts grounded in `docs/phase-11/PRIVACY_AND_RETENTION.md`, `schema.prisma`, and `AndroidManifest.xml`
- `apps/web/src/components/` — Reusable UI primitives (`Navbar`, `MobileNav`, `Footer`, `OkoaLogo`, `Badge`, `SectionHeading`, `CTASection`, `HeroSection`, `AppShowcase`, `FeatureCard`, `FeatureGrid`, `ModeComparisonCard`, `HowItWorksSteps`, `GuideStepCard`, `PermissionExplanationCard`, `DownloadCard`, `DownloadButton`, `ShaChecksumCopy`, `InstallationGuide`, `FaqAccordion`)
- `apps/web/src/app/` — App Router pages and SEO files:
  - `layout.tsx`, `globals.css` (Spatial Dark palette `#08080D` / `#15151F` / `#1E1E2C` / `#EC4899`–`#FF1493` matched to `app_colors.dart` & `DESIGN_SYSTEM.md`)
  - `page.tsx` (`/`)
  - `features/page.tsx` (`/features`)
  - `how-it-works/page.tsx` (`/how-it-works`)
  - `download/page.tsx` (`/download`)
  - `privacy/page.tsx` (`/privacy`)
  - `support/page.tsx` (`/support`)
  - `sitemap.ts`, `robots.ts`
- `apps/web/tests/` — Automated unit, component, configuration, and page-rendering tests

### Repository / CI Additions
- `docs/web/PHASE_0_PUBLIC_WEBSITE_AUDIT.md` (this document)
- `.github/workflows/web-quality.yml` — Path-scoped CI workflow (`apps/web/**`)
- `.gitignore` — Ensure Next.js build outputs (`.next/`, `apps/web/out/`) are ignored if not already ignored globally

---

## 4. Minimal Existing Workflow Integration

No existing CI workflow (`mobile-quality.yml`, `android-quality.yml`, `backend-quality.yml`, `security.yml`) will be modified, renamed, or weakened. Instead, a single standalone workflow `.github/workflows/web-quality.yml` will be added, triggering only on changes under `apps/web/**` or `.github/workflows/web-quality.yml` and executing `npm ci`, `npm run lint`, `npx tsc --noEmit`, `npm test`, and `npm run build` inside `apps/web`.

---

## 5. Admin Portal Status & Isolation Strategy

A full audit of the repository working tree and git history (`main` at `004eab4`) confirmed that **no admin portal, admin route, or admin dashboard currently exists anywhere in the repository**.

To strictly preserve scope boundaries for the future Admin Records Portal phase:
- `apps/web/` implements **only** public routes (`/`, `/features`, `/how-it-works`, `/download`, `/privacy`, `/support`).
- **Zero `/admin` routes**, admin layouts, admin authentication flows, user/payment/task/audit management UIs, or admin backend endpoints will be added.
- Root backend controllers (`apps/api`) and database schema (`schema.prisma`) remain completely unmodified.

---

## 6. Discovered Risks, Constraints & Incompatibilities

1. **No Official Released APK Artifact Exists:** Only an unverified, gitignored local debug build (`app-debug.apk`) exists on disk; no GitHub Releases tag or hosted release APK URL exists in the repository. Linking a debug build or fabricating a download URL would mislead users.
2. **No Official Support Contact Published:** Repository files contain no verified support email or phone number (`student@university.edu` in API contract docs is illustrative only). Support pages must avoid fabricated contact addresses and read an optional verified env value (`NEXT_PUBLIC_SUPPORT_EMAIL`) or clearly display a pending/in-app troubleshooting notice.
3. **Android Manifest Location Declaration vs. Privacy Policy Nuance:** `apps/mobile/android/app/src/main/AndroidManifest.xml` currently declares `ACCESS_COARSE_LOCATION` and `ACCESS_FINE_LOCATION` permissions, whereas `docs/phase-11/PRIVACY_AND_RETENTION.md` states OKOA SEM does not collect or transmit GPS coordinates or spatial telemetry. The public `/privacy` page will accurately document verified data flows and explicitly flag this manifest permission discrepancy for pre-release engineering/legal review.
4. **Secret Scanning CI (`security.yml`):** Gitleaks runs on every push/PR to `main`; `apps/web/.env.example` and tests must never contain credential-like strings.
5. **Pre-Existing Local Working Tree Edits:** Existing uncommitted changes in `apps/api/` (`src/main.ts`, `dist/*`, `tsconfig.build.tsbuildinfo`) and `apps/mobile/` (`recurring_schedule_screen.dart`, `recurring_schedule_test.dart`) must remain completely untouched across all commits.
6. **Accurate Feature Distinction & Representative Previews:** Marketing copy must accurately distinguish:
   - `Time` tasks (strictly scheduled time windows)
   - `Application` tasks (strict app blocking via Accessibility Service + Usage Access + Overlay)
   - `Movement` tasks (hardware step sensor + `0.762 m/step` distance estimate + optional conditional app blocking gated by `12` qualifying steps in a `15s` sliding window and `20s` movement lease, where strict `Application` tasks always override conditional movement unlocks)
   - Paid overrides via M-Pesa Daraja STK Push (`KES 20` default, max `3` paid overrides per task, `FULL` / `PARTIAL` resolution, plus emergency daily override limits).
   Clean representative device previews will model these verified screens using `okoa_sem_icon.png` and exact Spatial Dark design tokens, without altering `apps/mobile` or capturing debug builds with dev banners/overflows.

---

## 7. Centralized APK Release Configuration & Unavailable-Download Handling

All release metadata lives in `apps/web/src/config/release.ts`, driven by environment variables with verified defaults from `apps/mobile/pubspec.yaml` and `apps/mobile/android/app/build.gradle.kts`:

- `NEXT_PUBLIC_APK_DOWNLOAD_URL` (optional verified `https://` or approved `http://` release APK URL)
- `NEXT_PUBLIC_APP_VERSION` (defaults to `1.0.0`)
- `NEXT_PUBLIC_RELEASE_DATE` (optional verified ISO/display release date; omitted/marked pending when unconfigured)
- `NEXT_PUBLIC_APK_SIZE` (optional verified binary file size; marked pending when unconfigured)
- `NEXT_PUBLIC_MIN_ANDROID_VERSION` (defaults to `Android 7.0 (API 24)+`)
- `NEXT_PUBLIC_APK_SHA256` (optional verified 64-hex SHA-256 checksum; hidden/marked pending when absent)
- `NEXT_PUBLIC_RELEASE_NOTES` (optional pipe- or newline-delimited verified release notes, defaulting to verified `1.0.0` baseline capabilities)
- `NEXT_PUBLIC_SUPPORT_EMAIL` (optional verified support email; never fabricated)

When `NEXT_PUBLIC_APK_DOWNLOAD_URL` is unset or invalid, all download CTAs cleanly present an **Unavailable / Official Release Pending** state with guidance for testers and administrators rather than a broken link or a debug APK.
