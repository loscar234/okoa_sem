# OKOA SEM — Public App Download Website

Public-facing website for **OKOA SEM** (`com.okoasem.mobile`), built with Next.js App Router, React, TypeScript, Tailwind CSS, and Lucide icons.

## Local Development & Verification

```bash
cd apps/web
npm install
npm run dev
```

Open `http://localhost:3000`.

### Quality Checks

```bash
cd apps/web
npm run lint
npm run typecheck
npm test
npm run build
```

## Public Routes

- `/` — Homepage (Hero, product summary, verified capabilities, 8-screen gallery, onboarding summary, download CTA)
- `/features` — Capabilities & strict vs. movement-gated mode breakdown
- `/how-it-works` — Beginner setup steps & Android permissions transparency
- `/download` — Release metadata, SHA-256 verification, APK download CTA, and Android sideload guide
- `/privacy` — Data collection, on-device storage, retention controls, and manifest audit note
- `/support` — Troubleshooting guide, FAQ accordion, and support contact section

## Adding Genuine Phone Screenshots (8 Slots)

Place genuine Android screenshots inside `apps/web/public/screenshots/` using `.png`, `.jpg`, `.jpeg`, or `.webp` extensions matching these file stems:

1. `01-home-dashboard` — Home / Dashboard (Essential)
2. `02-task-scheduling` — Task Scheduling (Essential)
3. `03-restriction-screen` — Restriction Screen (Essential)
4. `04-movement-tracking` — Movement Tracking (Essential)
5. `05-task-progress` — Task Progress
6. `06-settings` — Settings
7. `07-paid-override` — Paid Override
8. `08-login-registration` — Login / Registration

[`getResolvedAppScreenshots()`](src/config/screenshots.server.ts) automatically detects uploaded files and renders them in both the Hero showcase and the 8-slot gallery.

## Configuring Official APK Releases

The verified `v1.0.0` APK is bundled at `public/download/app-release.apk` for the public Vercel deployment. The same-origin URL `/download/app-release.apk` avoids requiring visitors to authenticate to a private GitHub repository. For a future release, copy the signed APK into the public download directory or set an external direct URL through the hosting environment.

Copy `.env.example` to `.env.local` (for local testing) or configure environment variables in your hosting platform (`Vercel`, Node host, or container runtime):

- `NEXT_PUBLIC_APK_DOWNLOAD_URL` — Direct HTTPS URL or safe same-origin `/download/...` path to the official signed release APK (when empty, `/download` displays an explicit **Official APK Release Pending** state instead of linking debug builds)
- `NEXT_PUBLIC_APP_VERSION` — Display version (defaults to `1.0.0`)
- `NEXT_PUBLIC_APP_VERSION_CODE` — Android build code (defaults to `1`)
- `NEXT_PUBLIC_RELEASE_DATE` — ISO/display release date (e.g. `2026-11-15`)
- `NEXT_PUBLIC_APK_SIZE` — Package size (e.g. `24.8 MB`)
- `NEXT_PUBLIC_MIN_ANDROID_VERSION` — Defaults to `Android 7.0 (API 24)+`
- `NEXT_PUBLIC_APK_SHA256` — 64-character lowercase/uppercase SHA-256 checksum (`shasum -a 256 okoa-sem.apk` or `certutil -hashfile okoa-sem.apk SHA256`)
- `NEXT_PUBLIC_SUPPORT_EMAIL` — Optional verified support email
- `NEXT_PUBLIC_SITE_URL` — Canonical public origin used by `sitemap.ts` and `robots.ts`
