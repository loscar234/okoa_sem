import type { Metadata } from "next";
import { Lock } from "lucide-react";
import { getApkReleaseConfig } from "@/config/release";
import {
  ANDROID_PERMISSION_GUIDES,
  BEGINNER_WALKTHROUGH_STEPS,
} from "@/data/steps";
import { Badge } from "@/components/Badge";
import { SectionHeading } from "@/components/SectionHeading";
import { CTASection } from "@/components/CTASection";

export const metadata: Metadata = {
  title: "How It Works",
  description:
    "Beginner walkthrough for downloading OKOA SEM on Android, completing setup permissions transparently, scheduling tasks, and tracking focus and movement goals.",
};

export default function HowItWorksPage() {
  const release = getApkReleaseConfig();

  return (
    <>
      <section className="spatial-grid-bg border-b border-[#262636] py-14 sm:py-20">
        <div className="mx-auto max-w-6xl px-4 sm:px-6 lg:px-8">
          <Badge variant="cyan">Step-by-Step Guide</Badge>
          <h1 className="mt-4 max-w-3xl text-3xl font-extrabold tracking-tight text-white sm:text-5xl">
            How OKOA SEM works from install to completion
          </h1>
          <p className="mt-4 max-w-2xl text-base leading-relaxed text-[#B7B7C5] sm:text-lg">
            Follow the beginner onboarding flow below to set up OKOA SEM cleanly
            on Android and understand every permission before turning it on.
          </p>
        </div>
      </section>

      <section
        aria-labelledby="walkthrough-steps-heading"
        className="mx-auto max-w-6xl px-4 py-16 sm:px-6 lg:px-8"
      >
        <SectionHeading
          headingId="walkthrough-steps-heading"
          eyebrow="6-Step Journey"
          title="Getting started cleanly"
        />

        <ol className="mt-10 grid grid-cols-1 gap-6 md:grid-cols-2 lg:grid-cols-3">
          {BEGINNER_WALKTHROUGH_STEPS.map((step) => (
            <li
              key={step.stepNumber}
              className="rounded-2xl border border-[#262636] bg-[#15151F] p-6"
            >
              <span className="inline-flex h-10 w-10 items-center justify-center rounded-xl border border-[#262636] bg-[#1E1E2C] font-mono text-sm font-bold text-[#F472B6]">
                {step.stepNumber}
              </span>
              <h2 className="mt-4 text-lg font-bold text-white">{step.title}</h2>
              <p className="mt-2 text-sm leading-relaxed text-[#B7B7C5]">
                {step.description}
              </p>
            </li>
          ))}
        </ol>
      </section>

      <section
        aria-labelledby="permissions-transparency-heading"
        className="border-t border-[#262636] bg-[#15151F]/40 py-16"
      >
        <div className="mx-auto max-w-6xl px-4 sm:px-6 lg:px-8">
          <SectionHeading
            headingId="permissions-transparency-heading"
            eyebrow="Android Permissions Explained"
            eyebrowVariant="pink"
            title="Why OKOA SEM asks for each permission"
            description="Every system capability serves local schedule and distraction enforcement on your phone — with zero screen-content capture or keystroke recording."
          />

          <div className="mt-10 grid grid-cols-1 gap-5 md:grid-cols-2 lg:grid-cols-3">
            {ANDROID_PERMISSION_GUIDES.map((perm) => (
              <article
                key={perm.id}
                className="flex flex-col rounded-2xl border border-[#262636] bg-[#15151F] p-6"
              >
                <div className="flex items-start justify-between gap-3">
                  <h3 className="text-base font-bold text-white">{perm.name}</h3>
                  <Lock className="h-4 w-4 shrink-0 text-[#00E5FF]" aria-hidden="true" />
                </div>
                <p className="mt-1 font-mono text-[11px] text-[#F472B6]">
                  {perm.androidSettingLabel}
                </p>
                <p className="mt-3 text-sm leading-relaxed text-[#B7B7C5]">
                  {perm.requiredFor}
                </p>
                <p className="mt-4 border-t border-[#262636] pt-3 text-xs leading-relaxed text-[#9494A6]">
                  <strong className="text-[#00E676]">Privacy guardrail:</strong>{" "}
                  {perm.privacyNote}
                </p>
              </article>
            ))}
          </div>
        </div>
      </section>

      <CTASection release={release} />
    </>
  );
}
