import Link from "next/link";
import { ArrowRight } from "lucide-react";
import { QUICK_HOW_IT_WORKS } from "@/data/steps";
import { SectionHeading } from "./SectionHeading";

export function HowItWorksSteps() {
  return (
    <section
      aria-labelledby="how-it-works-heading"
      className="mx-auto max-w-6xl px-4 py-16 sm:px-6 sm:py-20 lg:px-8"
    >
      <div className="flex flex-col justify-between gap-4 sm:flex-row sm:items-end">
        <SectionHeading
          headingId="how-it-works-heading"
          eyebrow="Simple Onboarding"
          eyebrowVariant="cyan"
          title="From APK download to protected study sessions"
          description="Set up OKOA SEM cleanly in four steps with clear Android permission guidance."
        />
        <Link
          href="/how-it-works"
          className="inline-flex items-center gap-1.5 text-sm font-semibold text-[#00E5FF] transition-colors hover:text-white"
        >
          Read full walkthrough
          <ArrowRight className="h-4 w-4" aria-hidden="true" />
        </Link>
      </div>

      <ol className="mt-10 grid grid-cols-1 gap-6 sm:grid-cols-2 lg:grid-cols-4">
        {QUICK_HOW_IT_WORKS.map((step) => (
          <li
            key={step.stepNumber}
            className="rounded-2xl border border-[#262636] bg-[#15151F] p-6"
          >
            <span className="inline-flex h-9 w-9 items-center justify-center rounded-xl border border-[#262636] bg-[#1E1E2C] font-mono text-sm font-bold text-[#F472B6]">
              {step.stepNumber}
            </span>
            <h3 className="mt-4 text-base font-bold text-white">{step.title}</h3>
            <p className="mt-2 text-sm leading-relaxed text-[#B7B7C5]">
              {step.description}
            </p>
          </li>
        ))}
      </ol>
    </section>
  );
}
