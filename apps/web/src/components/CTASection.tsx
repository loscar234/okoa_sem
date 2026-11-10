import Link from "next/link";
import { ArrowRight, Download, Clock } from "lucide-react";
import type { ApkReleaseConfig } from "@/config/release";

interface CTASectionProps {
  release: ApkReleaseConfig;
}

export function CTASection({ release }: CTASectionProps) {
  return (
    <section
      aria-labelledby="download-cta-heading"
      className="mx-auto max-w-6xl px-4 py-16 sm:px-6 lg:px-8"
    >
      <div className="relative overflow-hidden rounded-3xl border border-[#262636] bg-gradient-to-br from-[#15151F] via-[#1E1E2C] to-[#15151F] p-8 shadow-2xl sm:p-12">
        <div
          aria-hidden="true"
          className="pointer-events-none absolute -right-24 -top-24 h-64 w-64 rounded-full bg-[#EC4899]/15 blur-3xl"
        />

        <div className="relative flex flex-col justify-between gap-8 lg:flex-row lg:items-center">
          <div className="max-w-2xl">
            <p className="text-xs font-semibold uppercase tracking-[0.18em] text-[#F472B6]">
              Android APK Release {release.version}
            </p>
            <h2
              id="download-cta-heading"
              className="mt-2 text-2xl font-bold tracking-tight text-white sm:text-3xl"
            >
              Ready to protect your study hours?
            </h2>
            <p className="mt-3 text-base leading-relaxed text-[#B7B7C5]">
              {release.isDownloadAvailable
                ? `Download OKOA SEM ${release.version} (${release.minAndroidVersion}) and follow the guided Android permission setup to enforce your daily commitments.`
                : `Review the APK requirements (${release.minAndroidVersion}), verification checklist, and step-by-step sideload instructions while the signed release package is finalized.`}
            </p>
          </div>

          <div className="flex flex-col gap-3 sm:flex-row lg:shrink-0">
            <Link
              href="/download"
              className="inline-flex min-h-12 items-center justify-center gap-2 rounded-full bg-gradient-to-r from-[#EC4899] to-[#FF1493] px-6 py-3 text-sm font-semibold text-white shadow-[0_0_24px_rgba(236,72,153,0.3)] transition-transform hover:scale-[1.02]"
            >
              {release.isDownloadAvailable ? (
                <>
                  <Download className="h-4 w-4" aria-hidden="true" />
                  Download APK
                </>
              ) : (
                <>
                  <Clock className="h-4 w-4" aria-hidden="true" />
                  View Release &amp; Install Guide
                </>
              )}
            </Link>
            <Link
              href="/how-it-works"
              className="inline-flex min-h-12 items-center justify-center gap-2 rounded-full border border-[#262636] bg-[#08080D]/70 px-6 py-3 text-sm font-semibold text-white transition-colors hover:border-[#F472B6]/50 hover:text-[#F472B6]"
            >
              Setup Walkthrough
              <ArrowRight className="h-4 w-4" aria-hidden="true" />
            </Link>
          </div>
        </div>
      </div>
    </section>
  );
}
