import { describe, expect, it } from "vitest";
import {
  getApkReleaseConfig,
  sanitizeDownloadUrl,
  sanitizeEmail,
  sanitizeSha256,
} from "@/config/release";

describe("APK release configuration", () => {
  it("defaults to the verified bundled v1.0.1 APK when environment values are unset", () => {
    const config = getApkReleaseConfig({});

    expect(config.appName).toBe("OKOA SEM");
    expect(config.packageId).toBe("com.okoasem.mobile");
    expect(config.version).toBe("1.0.1");
    expect(config.minAndroidVersion).toBe("Android 7.0 (API 24)+");
    expect(config.apkDownloadUrl).toBe("/download/app-release.apk");
    expect(config.isDownloadAvailable).toBe(true);
    expect(config.isTestBuild).toBe(false);
    expect(config.sha256).toBe(
      "a2b7705171455c1085385397ba04c47a88d7fa440c8d4156bbc22301354b0658"
    );
    expect(config.supportEmail).toBeNull();
  });

  it("enables verified download metadata when valid environment values are provided", () => {
    const validSha = "a".repeat(64);
    const config = getApkReleaseConfig({
      NEXT_PUBLIC_APK_DOWNLOAD_URL:
        "https://releases.okoasem.app/okoa-sem-v1.0.1.apk",
      NEXT_PUBLIC_APP_VERSION: "1.0.1",
      NEXT_PUBLIC_APP_VERSION_CODE: "1",
      NEXT_PUBLIC_RELEASE_DATE: "2026-12-14",
      NEXT_PUBLIC_APK_SIZE: "66.1 MB",
      NEXT_PUBLIC_MIN_ANDROID_VERSION: "Android 7.0 (API 24)+",
      NEXT_PUBLIC_APK_SHA256: validSha.toUpperCase(),
      NEXT_PUBLIC_SUPPORT_EMAIL: "support@okoasem.app",
    });

    expect(config.isDownloadAvailable).toBe(true);
    expect(config.apkDownloadUrl).toBe(
      "https://releases.okoasem.app/okoa-sem-v1.0.1.apk"
    );
    expect(config.releaseDate).toBe("2026-12-14");
    expect(config.fileSize).toBe("66.1 MB");
    expect(config.sha256).toBe(validSha);
    expect(config.supportEmail).toBe("support@okoasem.app");
    expect(config.isTestBuild).toBe(false);
  });

  it("allows a safe same-origin test APK path", () => {
    const config = getApkReleaseConfig({
      NEXT_PUBLIC_APK_DOWNLOAD_URL: "/download/okoa-sem-test.apk",
    });

    expect(config.apkDownloadUrl).toBe("/download/okoa-sem-test.apk");
    expect(config.isDownloadAvailable).toBe(true);
    expect(config.isTestBuild).toBe(true);
    expect(sanitizeDownloadUrl("/unsafe/app.apk")).toBeNull();
    expect(sanitizeDownloadUrl("/download/../app.apk")).toBeNull();
  });

  it("rejects unsafe, placeholder, or debug APK URLs and malformed hashes", () => {
    expect(sanitizeDownloadUrl("javascript:alert(1)")).toBeNull();
    expect(sanitizeDownloadUrl("https://example.com/app.apk")).toBeNull();
    expect(sanitizeDownloadUrl("https://okoasem.app/app-debug.apk")).toBeNull();
    expect(sanitizeDownloadUrl("not a url")).toBeNull();
    expect(sanitizeSha256("short-hash")).toBeNull();
    expect(sanitizeEmail("invalid-email")).toBeNull();
  });
});
