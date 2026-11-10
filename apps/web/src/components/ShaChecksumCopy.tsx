"use client";

import { useState } from "react";
import { Check, Copy } from "lucide-react";

interface ShaChecksumCopyProps {
  sha256: string | null;
}

export function ShaChecksumCopy({ sha256 }: ShaChecksumCopyProps) {
  const [copied, setCopied] = useState(false);

  if (!sha256) {
    return (
      <p className="font-mono text-xs text-[#9494A6]">
        Pending signed release publish (not configured)
      </p>
    );
  }

  async function handleCopy() {
    if (!sha256 || !navigator.clipboard) return;
    try {
      await navigator.clipboard.writeText(sha256);
      setCopied(true);
      setTimeout(() => setCopied(false), 2000);
    } catch {
      setCopied(false);
    }
  }

  return (
    <div className="flex flex-col gap-2 sm:flex-row sm:items-center">
      <code className="block break-all rounded-lg border border-[#262636] bg-[#08080D] px-3 py-2 font-mono text-xs text-[#B7B7C5]">
        {sha256}
      </code>
      <button
        type="button"
        onClick={handleCopy}
        className="inline-flex min-h-9 shrink-0 items-center justify-center gap-1.5 rounded-lg border border-[#262636] bg-[#1E1E2C] px-3 py-1.5 text-xs font-semibold text-white transition-colors hover:border-[#F472B6]/60 hover:text-[#F472B6]"
      >
        {copied ? (
          <>
            <Check className="h-3.5 w-3.5 text-[#00E676]" aria-hidden="true" />
            Copied
          </>
        ) : (
          <>
            <Copy className="h-3.5 w-3.5" aria-hidden="true" />
            Copy SHA-256
          </>
        )}
      </button>
    </div>
  );
}
