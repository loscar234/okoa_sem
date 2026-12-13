"use client";

import { useState } from "react";
import { Download, CheckCircle2, Clock } from "lucide-react";
import type { ApkReleaseConfig } from "@/config/release";

interface DownloadButtonProps {
  release: ApkReleaseConfig;
}

export function DownloadButton({ release }: DownloadButtonProps) {
  const [downloadInitiated, setDownloadInitiated] = useState(false);

  if (!release.isDownloadAvailable || !release.apkDownloadUrl) {
    return (
      <div
        role="status"
        className="rounded-2xl border border-[#FFB300]/35 bg-[#FFB300]/10 p-4 text-left"
      >
        <div className="flex items-start gap-3">
          <Clock
            className="mt-0.5 h-5 w-5 shrink-0 text-[#FFB300]"
            aria-hidden="true"
          />
          <div>
            <p className="text-sm font-bold text-white">
              Official APK Release Pending
            </p>
            <p className="mt-1 text-xs leading-relaxed text-[#B7B7C5]">
              A signed public APK distribution URL has not been published for
              v{release.version} yet. Check back after release publishing or
              configure <code className="font-mono text-white">NEXT_PUBLIC_APK_DOWNLOAD_URL</code>{" "}
              in the website deployment settings.
            </p>
          </div>
        </div>
      </div>
    );
  }

  return (
    <div className="space-y-3">
      <a
        href={release.apkDownloadUrl}
        download
        rel="noopener noreferrer"
        onClick={() => setDownloadInitiated(true)}
        className="inline-flex min-h-12 w-full items-center justify-center gap-2 rounded-full bg-gradient-to-r from-[#EC4899] to-[#FF1493] px-7 py-3.5 text-sm font-semibold text-white shadow-[0_0_28px_rgba(236,72,153,0.35)] transition-transform hover:scale-[1.01] sm:w-auto"
      >
        <Download className="h-4 w-4" aria-hidden="true" />
        Download OKOA SEM {release.isTestBuild ? "test " : ""}APK (v{release.version})
      </a>

      {downloadInitiated && (
        <p
          role="status"
          className="flex items-center gap-2 text-xs font-medium text-[#00E676]"
        >
          <CheckCircle2 className="h-4 w-4 shrink-0" aria-hidden="true" />
          Download started. Follow the Android installation steps below once
          the APK finishes saving.
        </p>
      )}
    </div>
  );
}
