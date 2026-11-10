import fs from "node:fs";
import path from "node:path";
import {
  APP_SCREENSHOT_SLOTS,
  type AppScreenshotSlot,
} from "./screenshots";

const SUPPORTED_EXTENSIONS = [".png", ".jpg", ".jpeg", ".webp"] as const;

/**
 * Resolves the 8 screenshot slots against actual image files placed in
 * `public/screenshots/` so genuine mobile screenshots render automatically as
 * soon as they are uploaded.
 */
export function getResolvedAppScreenshots(
  publicDir: string = path.join(process.cwd(), "public")
): AppScreenshotSlot[] {
  const screenshotsDir = path.join(publicDir, "screenshots");

  return APP_SCREENSHOT_SLOTS.map((slot) => {
    if (slot.imagePath) {
      return slot;
    }

    for (const ext of SUPPORTED_EXTENSIONS) {
      const candidateName = `${slot.fileStem}${ext}`;
      const candidatePath = path.join(screenshotsDir, candidateName);
      if (fs.existsSync(candidatePath)) {
        return {
          ...slot,
          imagePath: `/screenshots/${candidateName}`,
        };
      }
    }

    return slot;
  });
}
