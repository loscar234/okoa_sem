import Image from "next/image";
import Link from "next/link";
import { Download, ShieldCheck, ArrowRight, Footprints, Clock } from "lucide-react";
import type { ApkReleaseConfig } from "@/config/release";
import type { AppScreenshotSlot } from "@/config/screenshots";
import { Badge } from "./Badge";

interface HeroSectionProps {
  release: ApkReleaseConfig;
  heroScreenshot?: AppScreenshotSlot;
}

export function HeroSection({ release, heroScreenshot }: HeroSectionProps) {
  const hasRealHeroImage = Boolean(heroScreenshot?.imagePath);

  return (
    <section
      aria-labelledby="hero-heading"
      className="spatial-grid-bg relative overflow-hidden border-b border-[#262636]"
    >
      <div className="mx-auto grid max-w-6xl items-center gap-12 px-4 py-14 sm:px-6 sm:py-20 lg:grid-cols-12 lg:px-8">
        <div className="lg:col-span-7">
          <div className="mb-5 flex flex-wrap items-center gap-2.5">
            <Badge variant="pink">Official Android App</Badge>
            <Badge variant="neutral">{release.minAndroidVersion}</Badge>
          </div>

          <h1
            id="hero-heading"
            className="text-4xl font-extrabold tracking-tight text-white sm:text-5xl lg:text-[3.25rem] lg:leading-[1.1]"
          >
            Focus protection that actually{" "}
            <span className="bg-gradient-to-r from-[#F472B6] via-[#EC4899] to-[#FF1493] bg-clip-text text-transparent">
              holds the line
            </span>{" "}
            on Android.
          </h1>

          <p className="mt-5 max-w-2xl text-base leading-relaxed text-[#B7B7C5] sm:text-lg">
            OKOA SEM enforces real study schedules on your device — combining
            time windows, native app blocking, and hardware step-verified
            unlocks in an OLED-first Spatial Dark interface.
          </p>

          <div className="mt-8 flex flex-col gap-3 sm:flex-row sm:items-center">
            <Link
              href="/download"
              className="inline-flex min-h-12 items-center justify-center gap-2 rounded-full bg-gradient-to-r from-[#EC4899] to-[#FF1493] px-7 py-3.5 text-sm font-semibold text-white shadow-[0_0_28px_rgba(236,72,153,0.35)] transition-transform hover:scale-[1.02]"
            >
              {release.isDownloadAvailable ? (
                <>
                  <Download className="h-4 w-4" aria-hidden="true" />
                  Download OKOA SEM
                </>
              ) : (
                <>
                  <Clock className="h-4 w-4" aria-hidden="true" />
                  Download &amp; Release Info
                </>
              )}
            </Link>

            <Link
              href="/features"
              className="inline-flex min-h-12 items-center justify-center gap-2 rounded-full border border-[#262636] bg-[#15151F] px-7 py-3.5 text-sm font-semibold text-white transition-colors hover:border-[#F472B6]/60 hover:text-[#F472B6]"
            >
              Explore Features
              <ArrowRight className="h-4 w-4" aria-hidden="true" />
            </Link>
          </div>

          <dl className="mt-10 grid grid-cols-2 gap-4 border-t border-[#262636] pt-6 sm:grid-cols-3">
            <div>
              <dt className="text-xs font-medium text-[#9494A6]">Enforcement</dt>
              <dd className="mt-1 flex items-center gap-1.5 text-sm font-semibold text-white">
                <ShieldCheck className="h-4 w-4 text-[#00E676]" aria-hidden="true" />
                100% On-Device
              </dd>
            </div>
            <div>
              <dt className="text-xs font-medium text-[#9494A6]">Movement Gate</dt>
              <dd className="mt-1 flex items-center gap-1.5 text-sm font-semibold text-white">
                <Footprints className="h-4 w-4 text-[#00E5FF]" aria-hidden="true" />
                Hardware Steps
              </dd>
            </div>
            <div className="col-span-2 sm:col-span-1">
              <dt className="text-xs font-medium text-[#9494A6]">Version</dt>
              <dd className="mt-1 font-mono text-sm font-semibold text-white">
                v{release.version}{" "}
                <span className="text-xs font-normal text-[#B7B7C5]">
                  ({release.isDownloadAvailable ? "APK Ready" : "Release Pending"})
                </span>
              </dd>
            </div>
          </dl>
        </div>

        <div className="flex justify-center lg:col-span-5 lg:justify-end">
          <div className="relative w-full max-w-[300px]">
            <div
              aria-hidden="true"
              className="absolute -inset-4 rounded-[2.75rem] bg-gradient-to-b from-[#EC4899]/25 via-transparent to-[#00E5FF]/15 blur-2xl"
            />
            <div className="relative overflow-hidden rounded-[2.25rem] border border-[#262636] bg-[#15151F] p-3 shadow-2xl">
              <div className="mb-2.5 flex items-center justify-between px-2">
                <span className="text-[11px] font-semibold tracking-wider text-[#B7B7C5]">
                  {hasRealHeroImage ? "GENUINE APP SCREENSHOT" : "ANDROID APP PREVIEW"}
                </span>
                <span className="h-2 w-2 rounded-full bg-[#00E676]" />
              </div>

              {hasRealHeroImage && heroScreenshot?.imagePath ? (
                <div className="relative aspect-[9/19.5] overflow-hidden rounded-[1.5rem] border border-[#262636] bg-[#08080D]">
                  <Image
                    src={heroScreenshot.imagePath}
                    alt={`${heroScreenshot.title} screen on OKOA SEM Android app`}
                    fill
                    priority
                    className="object-cover"
                  />
                </div>
              ) : (
                <div className="flex aspect-[9/19.5] flex-col items-center justify-between rounded-[1.5rem] border border-[#262636] bg-[#08080D] p-6 text-center">
                  <div className="w-full text-left">
                    <p className="text-[11px] font-bold tracking-[0.16em] text-[#F472B6]">
                      OKOA SEM
                    </p>
                    <p className="mt-1 text-base font-bold text-white">
                      Home / Dashboard
                    </p>
                  </div>

                  <div className="flex flex-col items-center">
                    <Image
                      src="/brand/okoa-sem-icon.png"
                      alt="OKOA SEM emblem"
                      width={84}
                      height={84}
                      className="rounded-2xl border border-[#262636] shadow-[0_0_24px_rgba(236,72,153,0.3)]"
                    />
                    <p className="mt-4 text-xs font-medium text-[#B7B7C5]">
                      Genuine phone screenshot pending upload
                    </p>
                  </div>

                  <a
                    href="#app-preview"
                    className="inline-flex w-full items-center justify-center rounded-full border border-[#262636] bg-[#15151F] px-4 py-2 text-xs font-semibold text-[#F472B6] transition-colors hover:border-[#F472B6]/60"
                  >
                    View 8 Screenshot Slots
                  </a>
                </div>
              )}
            </div>
          </div>
        </div>
      </div>
    </section>
  );
}
