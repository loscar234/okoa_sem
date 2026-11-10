import type { Metadata } from "next";
import { getApkReleaseConfig } from "@/config/release";
import { CORE_FEATURES, TASK_MODE_COMPARISONS } from "@/data/features";
import { Badge } from "@/components/Badge";
import { SectionHeading } from "@/components/SectionHeading";
import { CTASection } from "@/components/CTASection";

export const metadata: Metadata = {
  title: "Features",
  description:
    "Explore OKOA SEM capabilities: Time tasks, strict Application blocking, Movement step tracking, Movement + Restricted Apps gating, M-Pesa overrides, and Spatial Dark theming.",
};

export default function FeaturesPage() {
  const release = getApkReleaseConfig();

  return (
    <>
      <section className="spatial-grid-bg border-b border-[#262636] py-14 sm:py-20">
        <div className="mx-auto max-w-6xl px-4 sm:px-6 lg:px-8">
          <Badge variant="pink">Verified Feature Architecture</Badge>
          <h1 className="mt-4 max-w-3xl text-3xl font-extrabold tracking-tight text-white sm:text-5xl">
            Every study mode built to work under real-world pressure
          </h1>
          <p className="mt-4 max-w-2xl text-base leading-relaxed text-[#B7B7C5] sm:text-lg">
            OKOA SEM separates time-window commitments, strict application locks,
            and movement-gated app access into predictable rules enforced
            natively on Android.
          </p>
        </div>
      </section>

      <section
        aria-labelledby="feature-catalog-heading"
        className="mx-auto max-w-6xl px-4 py-16 sm:px-6 lg:px-8"
      >
        <SectionHeading
          headingId="feature-catalog-heading"
          eyebrow="Core Capabilities"
          title="What OKOA SEM includes out of the box"
        />

        <div className="mt-10 grid grid-cols-1 gap-6 md:grid-cols-2">
          {CORE_FEATURES.map((feature) => (
            <article
              key={feature.id}
              className="rounded-2xl border border-[#262636] bg-[#15151F] p-6 sm:p-7"
            >
              <Badge variant={feature.accent}>{feature.category}</Badge>
              <h2 className="mt-4 text-xl font-bold text-white">
                {feature.title}
              </h2>
              <p className="mt-2 text-sm leading-relaxed text-[#B7B7C5]">
                {feature.summary}
              </p>
              <ul className="mt-5 space-y-2.5 border-t border-[#262636] pt-4 text-sm text-[#B7B7C5]">
                {feature.details.map((detail) => (
                  <li key={detail} className="flex items-start gap-2.5">
                    <span
                      aria-hidden="true"
                      className="mt-2 h-1.5 w-1.5 shrink-0 rounded-full bg-[#F472B6]"
                    />
                    <span>{detail}</span>
                  </li>
                ))}
              </ul>
            </article>
          ))}
        </div>
      </section>

      <section
        aria-labelledby="mode-comparison-heading"
        className="border-t border-[#262636] bg-[#15151F]/40 py-16"
      >
        <div className="mx-auto max-w-6xl px-4 sm:px-6 lg:px-8">
          <SectionHeading
            headingId="mode-comparison-heading"
            eyebrow="Strict vs Movement Rules"
            eyebrowVariant="cyan"
            title="How each OKOA SEM task mode behaves"
            description="Strict Application tasks always block chosen distracting apps cleanly, while Movement + Restricted Apps unlocks paired apps briefly only while genuine walking is detected."
          />

          <div className="mt-10 grid grid-cols-1 gap-5 lg:grid-cols-2">
            {TASK_MODE_COMPARISONS.map((row) => (
              <article
                key={row.taskType}
                className="rounded-2xl border border-[#262636] bg-[#15151F] p-6"
              >
                <div className="flex items-center justify-between gap-2">
                  <h3 className="text-lg font-bold text-white">{row.mode}</h3>
                  <Badge
                    variant={
                      row.taskType === "MOVEMENT + APPS"
                        ? "cyan"
                        : row.taskType === "APPLICATION"
                          ? "pink"
                          : "neutral"
                    }
                  >
                    {row.taskType}
                  </Badge>
                </div>

                <dl className="mt-4 space-y-3 text-sm">
                  <div>
                    <dt className="font-semibold text-white">Active Window</dt>
                    <dd className="mt-0.5 text-[#B7B7C5]">{row.whenItTriggers}</dd>
                  </div>
                  <div>
                    <dt className="font-semibold text-white">Restriction Behavior</dt>
                    <dd className="mt-0.5 text-[#B7B7C5]">
                      {row.restrictionBehavior}
                    </dd>
                  </div>
                  <div>
                    <dt className="font-semibold text-white">Unlock / Completion</dt>
                    <dd className="mt-0.5 text-[#B7B7C5]">
                      {row.unlockCondition}
                    </dd>
                  </div>
                </dl>
              </article>
            ))}
          </div>
        </div>
      </section>

      <CTASection release={release} />
    </>
  );
}
