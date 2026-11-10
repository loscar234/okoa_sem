import type { AppScreenshotSlot } from "@/config/screenshots";
import { Badge } from "./Badge";
import { SectionHeading } from "./SectionHeading";
import { ScreenshotGridClient } from "./ScreenshotGridClient";

interface AppShowcaseProps {
  screenshots: readonly AppScreenshotSlot[];
}

export function AppShowcase({ screenshots }: AppShowcaseProps) {
  const uploadedCount = screenshots.filter((s) => Boolean(s.imagePath)).length;

  return (
    <section
      id="app-preview"
      aria-labelledby="app-preview-heading"
      className="border-y border-[#262636] bg-[#15151F]/40 py-16 sm:py-20"
    >
      <div className="mx-auto max-w-6xl px-4 sm:px-6 lg:px-8">
        <div className="flex flex-col justify-between gap-4 md:flex-row md:items-end">
          <SectionHeading
            headingId="app-preview-heading"
            eyebrow="App Screenshots"
            title="Inside OKOA SEM on Android"
            description={
              uploadedCount > 0
                ? `${uploadedCount} of ${screenshots.length} genuine Android screenshots captured directly from the live OKOA SEM mobile app.`
                : "Dedicated 8-screen gallery reserved for genuine OKOA SEM screenshots from Android."
            }
          />
          <Badge variant={uploadedCount === screenshots.length ? "success" : "neutral"}>
            {uploadedCount} / {screenshots.length} Screenshots Ready
          </Badge>
        </div>

        <ScreenshotGridClient screenshots={screenshots} />
      </div>
    </section>
  );
}
