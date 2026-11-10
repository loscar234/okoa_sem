import { Info } from "lucide-react";
import { APK_INSTALL_STEPS } from "@/data/steps";
import { SectionHeading } from "./SectionHeading";

export function InstallationGuide() {
  return (
    <section
      aria-labelledby="apk-install-guide-heading"
      className="mt-14"
    >
      <SectionHeading
        headingId="apk-install-guide-heading"
        eyebrow="Android Installation"
        eyebrowVariant="cyan"
        title="How to install the OKOA SEM APK safely"
        description="Because OKOA SEM runs directly via Android APK distribution, follow these five built-in Android steps to install without weakening device security."
      />

      <ol className="mt-8 space-y-4">
        {APK_INSTALL_STEPS.map((step) => (
          <li
            key={step.number}
            className="rounded-2xl border border-[#262636] bg-[#15151F] p-5 sm:p-6"
          >
            <div className="flex items-start gap-4">
              <span className="inline-flex h-8 w-8 shrink-0 items-center justify-center rounded-xl border border-[#262636] bg-[#1E1E2C] font-mono text-sm font-bold text-[#F472B6]">
                {step.number}
              </span>
              <div className="flex-1">
                <h3 className="text-base font-bold text-white">{step.title}</h3>
                <p className="mt-1.5 text-sm leading-relaxed text-[#B7B7C5]">
                  {step.detail}
                </p>
                {step.tip && (
                  <p className="mt-3 flex items-start gap-2 rounded-xl border border-[#00E5FF]/25 bg-[#00E5FF]/5 p-3 text-xs text-[#B7B7C5]">
                    <Info
                      className="mt-0.5 h-4 w-4 shrink-0 text-[#00E5FF]"
                      aria-hidden="true"
                    />
                    <span>{step.tip}</span>
                  </p>
                )}
              </div>
            </div>
          </li>
        ))}
      </ol>
    </section>
  );
}
