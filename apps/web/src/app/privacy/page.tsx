import type { Metadata } from "next";
import { AlertTriangle } from "lucide-react";
import { MANIFEST_REVIEW_DISCLOSURE, PRIVACY_SECTIONS } from "@/data/privacy";
import { Badge } from "@/components/Badge";

export const metadata: Metadata = {
  title: "Privacy Policy",
  description:
    "Fact-based overview of what OKOA SEM stores on-device vs synced backend servers, Android permission usage boundaries, and permanent account deletion controls.",
};

export default function PrivacyPage() {
  return (
    <>
      <section className="spatial-grid-bg border-b border-[#262636] py-14 sm:py-16">
        <div className="mx-auto max-w-4xl px-4 sm:px-6 lg:px-8">
          <Badge variant="cyan">Privacy &amp; Data Handling</Badge>
          <h1 className="mt-4 text-3xl font-extrabold tracking-tight text-white sm:text-5xl">
            OKOA SEM Privacy &amp; Retention Notice
          </h1>
          <p className="mt-4 text-base leading-relaxed text-[#B7B7C5]">
            This summary documents OKOA SEM&apos;s verified mobile storage,
            native Android permission boundaries, and backend persistence schema.
          </p>
        </div>
      </section>

      <div className="mx-auto max-w-4xl space-y-6 px-4 py-12 sm:px-6 lg:px-8">
        {PRIVACY_SECTIONS.map((section) => (
          <section
            key={section.id}
            aria-labelledby={`privacy-${section.id}`}
            className="rounded-2xl border border-[#262636] bg-[#15151F] p-6 sm:p-8"
          >
            <h2
              id={`privacy-${section.id}`}
              className="text-xl font-bold text-white"
            >
              {section.title}
            </h2>
            <p className="mt-2 text-sm leading-relaxed text-[#B7B7C5]">
              {section.summary}
            </p>
            <ul className="mt-4 space-y-2.5 border-t border-[#262636] pt-4 text-sm leading-relaxed text-[#B7B7C5]">
              {section.bullets.map((bullet) => (
                <li key={bullet} className="flex items-start gap-2.5">
                  <span
                    aria-hidden="true"
                    className="mt-2 h-1.5 w-1.5 shrink-0 rounded-full bg-[#00E5FF]"
                  />
                  <span>{bullet}</span>
                </li>
              ))}
            </ul>
          </section>
        ))}

        <section
          aria-labelledby="manifest-review-note"
          className="rounded-2xl border border-[#FFB300]/35 bg-[#FFB300]/10 p-6 sm:p-8"
        >
          <div className="flex items-start gap-3">
            <AlertTriangle
              className="mt-0.5 h-5 w-5 shrink-0 text-[#FFB300]"
              aria-hidden="true"
            />
            <div>
              <h2
                id="manifest-review-note"
                className="text-base font-bold text-white"
              >
                {MANIFEST_REVIEW_DISCLOSURE.title}
              </h2>
              <p className="mt-2 text-sm leading-relaxed text-[#B7B7C5]">
                {MANIFEST_REVIEW_DISCLOSURE.description}
              </p>
            </div>
          </div>
        </section>
      </div>
    </>
  );
}
