import Image from "next/image";
import { Smartphone } from "lucide-react";
import type { AppScreenshotSlot } from "@/config/screenshots";
import { Badge } from "./Badge";
import { SectionHeading } from "./SectionHeading";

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
                ? `${uploadedCount} of ${screenshots.length} genuine Android screenshots loaded directly from the mobile app.`
                : "Dedicated 8-screen gallery reserved for genuine OKOA SEM screenshots from Android."
            }
          />
          <Badge variant={uploadedCount === screenshots.length ? "success" : "neutral"}>
            {uploadedCount} / {screenshots.length} Screenshots Ready
          </Badge>
        </div>

        <div className="mt-10 grid grid-cols-1 gap-6 sm:grid-cols-2 lg:grid-cols-4">
          {screenshots.map((slot) => (
            <article
              key={slot.id}
              className="flex flex-col overflow-hidden rounded-2xl border border-[#262636] bg-[#15151F] p-4 transition-colors hover:border-[#F472B6]/40"
            >
              <div className="mb-3 flex items-center justify-between gap-2">
                <span className="font-mono text-xs font-bold text-[#F472B6]">
                  #{String(slot.order).padStart(2, "0")}
                </span>
                {slot.essential ? (
                  <Badge variant="pink">Essential</Badge>
                ) : (
                  <Badge variant="neutral">Core Flow</Badge>
                )}
              </div>

              {slot.imagePath ? (
                <div className="relative aspect-[9/19.5] w-full overflow-hidden rounded-xl border border-[#262636] bg-[#08080D]">
                  <Image
                    src={slot.imagePath}
                    alt={`${slot.title} — genuine OKOA SEM Android screenshot`}
                    fill
                    className="object-cover"
                  />
                </div>
              ) : (
                <div className="flex aspect-[9/19.5] w-full flex-col items-center justify-center rounded-xl border border-dashed border-[#262636] bg-[#08080D] p-5 text-center">
                  <div className="flex h-11 w-11 items-center justify-center rounded-xl border border-[#262636] bg-[#15151F] text-[#F472B6]">
                    <Smartphone className="h-5 w-5" aria-hidden="true" />
                  </div>
                  <p className="mt-3 text-xs font-semibold text-white">
                    Screenshot Slot #{slot.order}
                  </p>
                  <p className="mt-1 text-[11px] text-[#9494A6]">
                    Pending genuine phone capture
                  </p>
                  <code className="mt-3 rounded bg-[#15151F] px-2 py-1 font-mono text-[10px] text-[#B7B7C5]">
                    {slot.fileStem}.png
                  </code>
                </div>
              )}

              <h3 className="mt-4 text-base font-bold text-white">{slot.title}</h3>
              <p className="mt-1.5 text-xs leading-relaxed text-[#B7B7C5]">
                {slot.caption}
              </p>
            </article>
          ))}
        </div>
      </div>
    </section>
  );
}
