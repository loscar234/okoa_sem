import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { afterEach, describe, expect, it } from "vitest";
import { getResolvedAppScreenshots } from "@/config/screenshots.server";

describe("getResolvedAppScreenshots", () => {
  const tempDirs: string[] = [];

  afterEach(() => {
    for (const dir of tempDirs) {
      fs.rmSync(dir, { recursive: true, force: true });
    }
    tempDirs.length = 0;
  });

  it("returns 8 slots with null imagePath when screenshots directory is empty", () => {
    const tempPublic = fs.mkdtempSync(path.join(os.tmpdir(), "okoa-web-empty-"));
    tempDirs.push(tempPublic);

    const resolved = getResolvedAppScreenshots(tempPublic);
    expect(resolved).toHaveLength(8);
    expect(resolved.every((slot) => slot.imagePath === null)).toBe(true);
  });

  it("detects uploaded screenshot files automatically by matching fileStem and extension", () => {
    const tempPublic = fs.mkdtempSync(path.join(os.tmpdir(), "okoa-web-shots-"));
    tempDirs.push(tempPublic);
    const screenshotsDir = path.join(tempPublic, "screenshots");
    fs.mkdirSync(screenshotsDir, { recursive: true });

    fs.writeFileSync(path.join(screenshotsDir, "01-home-dashboard.png"), "");
    fs.writeFileSync(path.join(screenshotsDir, "03-restriction-screen.jpg"), "");

    const resolved = getResolvedAppScreenshots(tempPublic);

    expect(resolved[0].imagePath).toBe("/screenshots/01-home-dashboard.png");
    expect(resolved[1].imagePath).toBeNull();
    expect(resolved[2].imagePath).toBe("/screenshots/03-restriction-screen.jpg");
  });
});
