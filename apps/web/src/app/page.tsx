import type { Metadata } from "next";
import { Cpu, Smartphone, ShieldAlert } from "lucide-react";
import { getApkReleaseConfig } from "@/config/release";
import { getResolvedAppScreenshots } from "@/config/screenshots.server";
import { HeroSection } from "@/components/HeroSection";
import { FeatureGrid } from "@/components/FeatureGrid";
import { HowItWorksSteps } from "@/components/HowItWorksSteps";
import { AppShowcase } from "@/components/AppShowcase";
import { CTASection } from "@/components/CTASection";

export const metadata: Metadata = {
  title: "OKOA SEM — Android Focus Protection & APK Download",
  description:
    "Download OKOA SEM for Android. Combine scheduled study windows, native on-device app blocking, and hardware step verification in a clean Spatial Dark experience.",
};

const INTRO_PILLARS = [
  {
    icon: Cpu,
    title: "Native Android Enforcement",
    description:
      "Runs directly in Kotlin foreground and accessibility services so blocks still fire when screens lock or the app is backgrounded.",
  },
  {
    icon: Smartphone,
    title: "Conditional Movement Unlocks",
    description:
      "Pair restricted apps with physical step targets: distracting apps stay locked while stationary and open briefly only during verified walking.",
  },
  {
    icon: ShieldAlert,
    title: "Built-In Accountability Friction",
    description:
      "Daily emergency override caps, 7:00 AM planning checks, and optional M-Pesa override resolution guard against impulsive distractions.",
  },
] as const;

export default function HomePage() {
  const release = getApkReleaseConfig();
  const screenshots = getResolvedAppScreenshots();
  const heroScreenshot = screenshots[0];

  return (
    <>
      <HeroSection release={release} heroScreenshot={heroScreenshot} />

      <section
        aria-label="Product introduction"
        className="mx-auto max-w-6xl px-4 py-12 sm:px-6 lg:px-8"
      >
        <div className="grid grid-cols-1 gap-4 md:grid-cols-3">
          {INTRO_PILLARS.map((pillar) => {
            const Icon = pillar.icon;
            return (
              <div
                key={pillar.title}
                className="rounded-2xl border border-[#262636] bg-[#15151F]/80 p-6"
              >
                <div className="flex h-10 w-10 items-center justify-center rounded-xl border border-[#262636] bg-[#1E1E2C] text-[#F472B6]">
                  <Icon className="h-5 w-5" aria-hidden="true" />
                </div>
                <h2 className="mt-4 text-base font-bold text-white">
                  {pillar.title}
                </h2>
                <p className="mt-2 text-sm leading-relaxed text-[#B7B7C5]">
                  {pillar.description}
                </p>
              </div>
            );
          })}
        </div>
      </section>

      <FeatureGrid />
      <AppShowcase screenshots={screenshots} />
      <HowItWorksSteps />
      <CTASection release={release} />
    </>
  );
}
