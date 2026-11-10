import type { Metadata } from "next";
import Link from "next/link";
import { ShieldCheck, ArrowRight } from "lucide-react";
import { getApkReleaseConfig } from "@/config/release";
import { Badge } from "@/components/Badge";
import { DownloadCard } from "@/components/DownloadCard";
import { InstallationGuide } from "@/components/InstallationGuide";

export const metadata: Metadata = {
  title: "Download APK",
  description:
    "Download the official OKOA SEM Android APK, verify release version compatibility (Android 7.0+) and SHA-256 fingerprint, and follow safe installation instructions.",
};

export default function DownloadPage() {
  const release = getApkReleaseConfig();

  return (
    <>
      <section className="spatial-grid-bg border-b border-[#262636] py-14 sm:py-16">
        <div className="mx-auto max-w-5xl px-4 sm:px-6 lg:px-8">
          <Badge variant="pink">Android Package Distribution</Badge>
          <h1 className="mt-4 text-3xl font-extrabold tracking-tight text-white sm:text-5xl">
            Download OKOA SEM for Android
          </h1>
          <p className="mt-4 max-w-2xl text-base leading-relaxed text-[#B7B7C5]">
            Inspect the release details, compatibility requirements, and guided
            installation steps below before installing OKOA SEM on your Android
            device.
          </p>
        </div>
      </section>

      <div className="mx-auto max-w-5xl px-4 py-12 sm:px-6 lg:px-8">
        <DownloadCard release={release} />

        <div className="mt-8 rounded-2xl border border-[#262636] bg-[#15151F]/80 p-5 sm:p-6">
          <div className="flex flex-col justify-between gap-4 sm:flex-row sm:items-center">
            <div className="flex items-start gap-3">
              <ShieldCheck
                className="mt-0.5 h-5 w-5 shrink-0 text-[#00E676]"
                aria-hidden="true"
              />
              <div>
                <h2 className="text-sm font-bold text-white">
                  Planning to enable focus enforcement right after install?
                </h2>
                <p className="mt-1 text-xs leading-relaxed text-[#B7B7C5]">
                  Review why OKOA SEM asks for Accessibility Service, Usage Access,
                  Display Over Apps, and Unrestricted Battery before first launch.
                </p>
              </div>
            </div>
            <Link
              href="/how-it-works"
              className="inline-flex shrink-0 items-center gap-1.5 text-xs font-semibold text-[#F472B6] hover:text-white"
            >
              Read Permission Guide
              <ArrowRight className="h-3.5 w-3.5" aria-hidden="true" />
            </Link>
          </div>
        </div>

        <InstallationGuide />
      </div>
    </>
  );
}
