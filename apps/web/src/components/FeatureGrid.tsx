import Link from "next/link";
import { ArrowRight } from "lucide-react";
import { CORE_FEATURES, type CoreFeature } from "@/data/features";
import { Badge } from "./Badge";
import { SectionHeading } from "./SectionHeading";

const ACCENT_VARIANT_MAP: Record<CoreFeature["accent"], "pink" | "cyan" | "success" | "warning"> = {
  pink: "pink",
  cyan: "cyan",
  success: "success",
  warning: "warning",
};

export function FeatureGrid() {
  return (
    <section
      aria-labelledby="key-features-heading"
      className="mx-auto max-w-6xl px-4 py-16 sm:px-6 sm:py-20 lg:px-8"
    >
      <div className="flex flex-col justify-between gap-4 sm:flex-row sm:items-end">
        <SectionHeading
          headingId="key-features-heading"
          eyebrow="Verified Capabilities"
          title="Built for genuine follow-through"
          description="Every feature documented on this site maps directly to OKOA SEM's Android client, native enforcement services, and sync backend."
        />
        <Link
          href="/features"
          className="inline-flex items-center gap-1.5 text-sm font-semibold text-[#F472B6] transition-colors hover:text-white"
        >
          Full capability breakdown
          <ArrowRight className="h-4 w-4" aria-hidden="true" />
        </Link>
      </div>

      <div className="mt-10 grid grid-cols-1 gap-6 md:grid-cols-2 lg:grid-cols-3">
        {CORE_FEATURES.map((feature) => (
          <article
            key={feature.id}
            className="flex flex-col rounded-2xl border border-[#262636] bg-[#15151F] p-6 transition-colors hover:border-[#F472B6]/45"
          >
            <div>
              <Badge variant={ACCENT_VARIANT_MAP[feature.accent]}>
                {feature.category}
              </Badge>
            </div>
            <h3 className="mt-4 text-lg font-bold text-white">{feature.title}</h3>
            <p className="mt-2 text-sm leading-relaxed text-[#B7B7C5]">
              {feature.summary}
            </p>
            <ul className="mt-4 space-y-2 border-t border-[#262636] pt-4 text-xs leading-relaxed text-[#B7B7C5]">
              {feature.details.map((detail) => (
                <li key={detail} className="flex items-start gap-2">
                  <span
                    aria-hidden="true"
                    className="mt-1.5 h-1.5 w-1.5 shrink-0 rounded-full bg-[#F472B6]"
                  />
                  <span>{detail}</span>
                </li>
              ))}
            </ul>
          </article>
        ))}
      </div>
    </section>
  );
}
