export interface ApkReleaseConfig {
  appName: string;
  packageId: string;
  logoPath: string;
  version: string;
  versionCode: string;
  releaseDate: string | null;
  fileSize: string | null;
  minAndroidVersion: string;
  sha256: string | null;
  apkDownloadUrl: string | null;
  isDownloadAvailable: boolean;
  isTestBuild: boolean;
  releaseNotes: string[];
  supportEmail: string | null;
}

const DEFAULT_RELEASE_NOTES = [
  "Android startup fix for the network-security configuration parser crash.",
  "Strict scheduled Time, Application Restriction, and hardware Movement tasks for Android.",
  "Combined Movement + App Restriction gating using 12 qualifying steps in a 15-second window and a 20-second active movement unlock lease.",
  "Native Android Accessibility Service, Usage Access, and Foreground Service protection with offline Drift SQLite persistence and cloud sync.",
  "M-Pesa Daraja STK Push paid override resolution (KES 20 default, up to 3 paid overrides per task) plus strict daily emergency override caps.",
];

const DEFAULT_RELEASE = {
  downloadUrl: "/download/app-release.apk",
  version: "1.0.1",
  versionCode: "1",
  releaseDate: "2026-12-14",
  fileSize: "66.1 MB",
  sha256:
    "a2b7705171455c1085385397ba04c47a88d7fa440c8d4156bbc22301354b0658",
};

/**
 * Validates that an APK URL uses HTTP(S) without JavaScript/data URI schemes
 * or unreplaced template placeholders.
 */
export function sanitizeDownloadUrl(rawUrl: string | undefined): string | null {
  const trimmed = rawUrl?.trim();
  if (!trimmed) return null;
  const lowered = trimmed.toLowerCase();
  if (
    lowered.includes("example.com") ||
    lowered.includes("placeholder") ||
    lowered.includes("app-debug.apk")
  ) {
    return null;
  }

  if (trimmed.startsWith("/")) {
    return trimmed.startsWith("/download/") && !trimmed.includes("..")
      ? trimmed
      : null;
  }

  try {
    const parsed = new URL(trimmed);
    if (parsed.protocol !== "https:" && parsed.protocol !== "http:") {
      return null;
    }
    return parsed.toString();
  } catch {
    return null;
  }
}

export function sanitizeSha256(rawHash: string | undefined): string | null {
  const trimmed = rawHash?.trim();
  if (!trimmed) return null;
  return /^[a-fA-F0-9]{64}$/.test(trimmed) ? trimmed.toLowerCase() : null;
}

export function sanitizeEmail(rawEmail: string | undefined): string | null {
  const trimmed = rawEmail?.trim();
  if (!trimmed) return null;
  return /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(trimmed) ? trimmed : null;
}

function parseReleaseNotes(rawNotes: string | undefined): string[] {
  const trimmed = rawNotes?.trim();
  if (!trimmed) return DEFAULT_RELEASE_NOTES;
  const split = trimmed
    .split(/\r?\n|\|/)
    .map((line) => line.trim())
    .filter(Boolean);
  return split.length > 0 ? split : DEFAULT_RELEASE_NOTES;
}

export interface ReleaseEnvSource {
  NEXT_PUBLIC_APK_DOWNLOAD_URL?: string;
  NEXT_PUBLIC_APP_VERSION?: string;
  NEXT_PUBLIC_APP_VERSION_CODE?: string;
  NEXT_PUBLIC_RELEASE_DATE?: string;
  NEXT_PUBLIC_APK_SIZE?: string;
  NEXT_PUBLIC_MIN_ANDROID_VERSION?: string;
  NEXT_PUBLIC_APK_SHA256?: string;
  NEXT_PUBLIC_RELEASE_NOTES?: string;
  NEXT_PUBLIC_SUPPORT_EMAIL?: string;
}

/**
 * Resolves the centralized OKOA SEM release configuration.
 *
 * Defaults match verified repository constants (`version: 1.0.1+1`,
 * `applicationId: com.okoasem.mobile`, `minSdkVersion: 24` / Android 7.0+).
 * When release environment values are absent, the UI uses the verified bundled
 * v1.0.1 APK rather than exposing a broken or debug build.
 */
export function getApkReleaseConfig(
  env: ReleaseEnvSource = {
    NEXT_PUBLIC_APK_DOWNLOAD_URL: process.env.NEXT_PUBLIC_APK_DOWNLOAD_URL,
    NEXT_PUBLIC_APP_VERSION: process.env.NEXT_PUBLIC_APP_VERSION,
    NEXT_PUBLIC_APP_VERSION_CODE: process.env.NEXT_PUBLIC_APP_VERSION_CODE,
    NEXT_PUBLIC_RELEASE_DATE: process.env.NEXT_PUBLIC_RELEASE_DATE,
    NEXT_PUBLIC_APK_SIZE: process.env.NEXT_PUBLIC_APK_SIZE,
    NEXT_PUBLIC_MIN_ANDROID_VERSION:
      process.env.NEXT_PUBLIC_MIN_ANDROID_VERSION,
    NEXT_PUBLIC_APK_SHA256: process.env.NEXT_PUBLIC_APK_SHA256,
    NEXT_PUBLIC_RELEASE_NOTES: process.env.NEXT_PUBLIC_RELEASE_NOTES,
    NEXT_PUBLIC_SUPPORT_EMAIL: process.env.NEXT_PUBLIC_SUPPORT_EMAIL,
  }
): ApkReleaseConfig {
  const apkDownloadUrl = sanitizeDownloadUrl(
    env.NEXT_PUBLIC_APK_DOWNLOAD_URL || DEFAULT_RELEASE.downloadUrl
  );
  const releaseDate =
    env.NEXT_PUBLIC_RELEASE_DATE?.trim() || DEFAULT_RELEASE.releaseDate;
  const fileSize = env.NEXT_PUBLIC_APK_SIZE?.trim() || DEFAULT_RELEASE.fileSize;

  return {
    appName: "OKOA SEM",
    packageId: "com.okoasem.mobile",
    logoPath: "/brand/okoa-sem-icon.png",
    version: env.NEXT_PUBLIC_APP_VERSION?.trim() || DEFAULT_RELEASE.version,
    versionCode:
      env.NEXT_PUBLIC_APP_VERSION_CODE?.trim() || DEFAULT_RELEASE.versionCode,
    releaseDate,
    fileSize,
    minAndroidVersion:
      env.NEXT_PUBLIC_MIN_ANDROID_VERSION?.trim() || "Android 7.0 (API 24)+",
    sha256: sanitizeSha256(
      env.NEXT_PUBLIC_APK_SHA256 || DEFAULT_RELEASE.sha256
    ),
    apkDownloadUrl,
    isDownloadAvailable: apkDownloadUrl !== null,
    isTestBuild: apkDownloadUrl?.includes("-test.apk") ?? false,
    releaseNotes: parseReleaseNotes(env.NEXT_PUBLIC_RELEASE_NOTES),
    supportEmail: sanitizeEmail(env.NEXT_PUBLIC_SUPPORT_EMAIL),
  };
}
