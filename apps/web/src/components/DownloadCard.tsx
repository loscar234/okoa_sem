import Image from "next/image";
import { ShieldCheck, FileCheck2 } from "lucide-react";
import type { ApkReleaseConfig } from "@/config/release";
import { Badge } from "./Badge";
import { DownloadButton } from "./DownloadButton";
import { ShaChecksumCopy } from "./ShaChecksumCopy";

interface DownloadCardProps {
  release: ApkReleaseConfig;
}

export function DownloadCard({ release }: DownloadCardProps) {
  return (
    <section
      aria-labelledby="apk-release-card-heading"
      className="rounded-3xl border border-[#262636] bg-[#15151F] p-6 shadow-2xl sm:p-8"
    >
      <div className="flex flex-col gap-6 border-b border-[#262636] pb-6 md:flex-row md:items-center md:justify-between">
        <div className="flex items-center gap-4">
          <Image
            src={release.logoPath}
            alt="OKOA SEM application icon"
            width={64}
            height={64}
            className="rounded-2xl border border-[#262636] bg-[#08080D] shadow-[0_0_24px_rgba(236,72,153,0.22)]"
          />
          <div>
            <div className="flex flex-wrap items-center gap-2">
              <h2
                id="apk-release-card-heading"
                className="text-2xl font-bold text-white"
              >
                {release.appName} for Android
              </h2>
              <Badge variant={release.isDownloadAvailable ? "success" : "warning"}>
                {!release.isDownloadAvailable
                  ? "Release Pending"
                  : release.isTestBuild
                    ? "Test Build"
                    : "Official Release"}
              </Badge>
            </div>
            <p className="mt-1 font-mono text-xs text-[#B7B7C5]">
              Package ID: {release.packageId}
            </p>
          </div>
        </div>

        <div className="flex items-center gap-2 text-xs font-medium text-[#00E676]">
          <ShieldCheck className="h-4 w-4 shrink-0" aria-hidden="true" />
          <span>On-device native enforcement APK</span>
        </div>
      </div>

      <dl className="mt-6 grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-4">
        <div className="rounded-2xl border border-[#262636] bg-[#08080D] p-4">
          <dt className="text-xs font-medium text-[#9494A6]">Version</dt>
          <dd className="mt-1 font-mono text-sm font-bold text-white">
            v{release.version} (build {release.versionCode})
          </dd>
        </div>

        <div className="rounded-2xl border border-[#262636] bg-[#08080D] p-4">
          <dt className="text-xs font-medium text-[#9494A6]">Release Date</dt>
          <dd className="mt-1 text-sm font-semibold text-white">
            {release.releaseDate ?? "Pending publication"}
          </dd>
        </div>

        <div className="rounded-2xl border border-[#262636] bg-[#08080D] p-4">
          <dt className="text-xs font-medium text-[#9494A6]">APK File Size</dt>
          <dd className="mt-1 text-sm font-semibold text-white">
            {release.fileSize ?? "Pending build verification"}
          </dd>
        </div>

        <div className="rounded-2xl border border-[#262636] bg-[#08080D] p-4">
          <dt className="text-xs font-medium text-[#9494A6]">Compatibility</dt>
          <dd className="mt-1 text-sm font-semibold text-white">
            {release.minAndroidVersion}
          </dd>
        </div>
      </dl>

      <div className="mt-6 rounded-2xl border border-[#262636] bg-[#08080D] p-4">
        <div className="mb-2 flex items-center gap-2 text-xs font-semibold text-[#B7B7C5]">
          <FileCheck2 className="h-4 w-4 text-[#00E5FF]" aria-hidden="true" />
          <span>SHA-256 Verification Fingerprint</span>
        </div>
        <ShaChecksumCopy sha256={release.sha256} />
      </div>

      <div className="mt-6">
        <DownloadButton release={release} />
      </div>

      <div className="mt-8 border-t border-[#262636] pt-6">
        <h3 className="text-sm font-bold uppercase tracking-wider text-[#F472B6]">
          What&apos;s Included in v{release.version}
        </h3>
        <ul className="mt-3 space-y-2 text-sm leading-relaxed text-[#B7B7C5]">
          {release.releaseNotes.map((note) => (
            <li key={note} className="flex items-start gap-2.5">
              <span
                aria-hidden="true"
                className="mt-2 h-1.5 w-1.5 shrink-0 rounded-full bg-[#F472B6]"
              />
              <span>{note}</span>
            </li>
          ))}
        </ul>
      </div>
    </section>
  );
}
