"use client";

import { useEffect, useState } from "react";
import Image from "next/image";
import {
  ChevronLeft,
  ChevronRight,
  Expand,
  Smartphone,
  X,
} from "lucide-react";
import type { AppScreenshotSlot } from "@/config/screenshots";
import { Badge } from "./Badge";

interface ScreenshotGridClientProps {
  screenshots: readonly AppScreenshotSlot[];
}

export function ScreenshotGridClient({
  screenshots,
}: ScreenshotGridClientProps) {
  const [activeIndex, setActiveIndex] = useState<number | null>(null);

  const activeSlot =
    activeIndex !== null ? screenshots[activeIndex] ?? null : null;

  useEffect(() => {
    if (activeIndex === null) return;

    function handleKeyDown(event: KeyboardEvent) {
      if (event.key === "Escape") {
        setActiveIndex(null);
      } else if (event.key === "ArrowRight") {
        setActiveIndex((prev) =>
          prev === null ? null : (prev + 1) % screenshots.length
        );
      } else if (event.key === "ArrowLeft") {
        setActiveIndex((prev) =>
          prev === null
            ? null
            : (prev - 1 + screenshots.length) % screenshots.length
        );
      }
    }

    window.addEventListener("keydown", handleKeyDown);
    return () => window.removeEventListener("keydown", handleKeyDown);
  }, [activeIndex, screenshots.length]);

  return (
    <>
      <div className="mt-10 grid grid-cols-1 gap-6 sm:grid-cols-2 lg:grid-cols-4">
        {screenshots.map((slot, index) => (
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
              <button
                type="button"
                onClick={() => setActiveIndex(index)}
                aria-label={`Inspect screenshot ${slot.order}: ${slot.title}`}
                className="group relative aspect-[9/20] w-full overflow-hidden rounded-xl border border-[#262636] bg-[#08080D] text-left focus-visible:outline-2 focus-visible:outline-[#F472B6]"
              >
                <Image
                  src={slot.imagePath}
                  alt={`${slot.title} — genuine OKOA SEM Android screenshot`}
                  fill
                  className="object-contain transition-transform duration-200 group-hover:scale-[1.02]"
                />
                <span className="pointer-events-none absolute bottom-2.5 right-2.5 inline-flex items-center gap-1 rounded-full border border-[#262636] bg-[#08080D]/85 px-2.5 py-1 text-[11px] font-medium text-white opacity-90 backdrop-blur-sm transition-opacity group-hover:border-[#F472B6]/60 group-hover:text-[#F472B6]">
                  <Expand className="h-3 w-3" aria-hidden="true" />
                  Zoom
                </span>
              </button>
            ) : (
              <div className="flex aspect-[9/20] w-full flex-col items-center justify-center rounded-xl border border-dashed border-[#262636] bg-[#08080D] p-5 text-center">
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

      {activeSlot && activeSlot.imagePath && (
        <div
          role="dialog"
          aria-modal="true"
          aria-label={`Screenshot preview: ${activeSlot.title}`}
          className="fixed inset-0 z-50 flex items-center justify-center bg-black/85 p-4 backdrop-blur-sm"
          onClick={() => setActiveIndex(null)}
        >
          <div
            className="relative flex max-h-[92vh] w-full max-w-lg flex-col rounded-3xl border border-[#262636] bg-[#15151F] p-4 shadow-2xl sm:p-6"
            onClick={(event) => event.stopPropagation()}
          >
            <div className="flex items-center justify-between gap-4 border-b border-[#262636] pb-3">
              <div>
                <p className="font-mono text-xs font-bold text-[#F472B6]">
                  #{String(activeSlot.order).padStart(2, "0")} /{" "}
                  {screenshots.length}
                </p>
                <h3 className="text-base font-bold text-white">
                  {activeSlot.title}
                </h3>
              </div>
              <button
                type="button"
                aria-label="Close screenshot preview"
                onClick={() => setActiveIndex(null)}
                className="inline-flex h-10 w-10 items-center justify-center rounded-xl border border-[#262636] bg-[#08080D] text-white transition-colors hover:border-[#F472B6]/60 hover:text-[#F472B6]"
              >
                <X className="h-5 w-5" aria-hidden="true" />
              </button>
            </div>

            <div className="relative my-4 h-[60vh] min-h-[320px] w-full overflow-hidden rounded-2xl border border-[#262636] bg-[#08080D]">
              <Image
                src={activeSlot.imagePath}
                alt={`${activeSlot.title} — full OKOA SEM screenshot`}
                fill
                className="object-contain"
              />
            </div>

            <p className="text-xs leading-relaxed text-[#B7B7C5]">
              {activeSlot.caption}
            </p>

            <div className="mt-4 flex items-center justify-between gap-3">
              <button
                type="button"
                aria-label="Previous screenshot"
                onClick={() =>
                  setActiveIndex((prev) =>
                    prev === null
                      ? 0
                      : (prev - 1 + screenshots.length) % screenshots.length
                  )
                }
                className="inline-flex min-h-10 items-center gap-1.5 rounded-full border border-[#262636] bg-[#08080D] px-4 py-2 text-xs font-semibold text-white hover:border-[#F472B6]/60 hover:text-[#F472B6]"
              >
                <ChevronLeft className="h-4 w-4" aria-hidden="true" />
                Previous
              </button>
              <button
                type="button"
                aria-label="Next screenshot"
                onClick={() =>
                  setActiveIndex((prev) =>
                    prev === null ? 0 : (prev + 1) % screenshots.length
                  )
                }
                className="inline-flex min-h-10 items-center gap-1.5 rounded-full border border-[#262636] bg-[#08080D] px-4 py-2 text-xs font-semibold text-white hover:border-[#F472B6]/60 hover:text-[#F472B6]"
              >
                Next
                <ChevronRight className="h-4 w-4" aria-hidden="true" />
              </button>
            </div>
          </div>
        </div>
      )}
    </>
  );
}
