import type { Metadata } from "next";
import Link from "next/link";
import { LifeBuoy, Mail, Wrench } from "lucide-react";
import { getApkReleaseConfig } from "@/config/release";
import { SUPPORT_FAQS } from "@/data/steps";
import { Badge } from "@/components/Badge";
import { SectionHeading } from "@/components/SectionHeading";
import { FaqAccordion } from "@/components/FaqAccordion";

export const metadata: Metadata = {
  title: "Support & FAQs",
  description:
    "Get help installing the OKOA SEM Android APK, configuring OEM battery permissions, troubleshooting step tracking or app blocking, and managing your account.",
};

const TROUBLESHOOTING_CARDS = [
  {
    title: "APK Won't Install ('App not installed' or blocked)",
    bullets: [
      "Confirm your device runs Android 7.0 (API 24) or newer.",
      "Allow 'Install unknown apps' only for your browser or Files app inside Android Settings.",
      "If a conflicting debug test build of com.okoasem.mobile was installed previously, uninstall it cleanly before installing an official signed release.",
    ],
  },
  {
    title: "App Blocking or Step Counter Stops When Locked",
    bullets: [
      "Open OKOA SEM → Settings → Configure Permissions and ensure Unrestricted Battery Optimization is enabled.",
      "Ensure Physical Activity, Accessibility Service, Usage Access, and Display Over Other Apps all report active status.",
      "On Infinix XOS, Tecno HiOS, Xiaomi MIUI, or Samsung One UI, disable aggressive background sleep for OKOA SEM.",
    ],
  },
  {
    title: "Need Account Sync or Override Assistance",
    bullets: [
      "Offline task enforcement continues without Wi-Fi or mobile data; reconnect when ready to synchronize completions.",
      "Verify M-Pesa confirmation in Payment Screen using 'Check Again' if Safaricom STK confirmation is delayed.",
      "Use Settings → Account & Data Privacy to sign out or permanently delete cloud account data.",
    ],
  },
] as const;

export default function SupportPage() {
  const release = getApkReleaseConfig();

  return (
    <>
      <section className="spatial-grid-bg border-b border-[#262636] py-14 sm:py-16">
        <div className="mx-auto max-w-5xl px-4 sm:px-6 lg:px-8">
          <Badge variant="pink">Help &amp; Troubleshooting</Badge>
          <h1 className="mt-4 text-3xl font-extrabold tracking-tight text-white sm:text-5xl">
            OKOA SEM Support Center
          </h1>
          <p className="mt-4 max-w-2xl text-base leading-relaxed text-[#B7B7C5]">
            Answers to common APK sideload questions, Android permission
            troubleshooting, movement gating behavior, and account management.
          </p>
        </div>
      </section>

      <div className="mx-auto max-w-5xl px-4 py-12 sm:px-6 lg:px-8">
        <section aria-labelledby="troubleshooting-heading">
          <SectionHeading
            headingId="troubleshooting-heading"
            eyebrow="Quick Fixes"
            eyebrowVariant="cyan"
            title="Common Android troubleshooting steps"
          />

          <div className="mt-8 grid grid-cols-1 gap-5 md:grid-cols-3">
            {TROUBLESHOOTING_CARDS.map((card) => (
              <article
                key={card.title}
                className="rounded-2xl border border-[#262636] bg-[#15151F] p-6"
              >
                <div className="flex h-9 w-9 items-center justify-center rounded-xl border border-[#262636] bg-[#1E1E2C] text-[#00E5FF]">
                  <Wrench className="h-4 w-4" aria-hidden="true" />
                </div>
                <h2 className="mt-4 text-base font-bold text-white">
                  {card.title}
                </h2>
                <ul className="mt-3 space-y-2 text-xs leading-relaxed text-[#B7B7C5]">
                  {card.bullets.map((bullet) => (
                    <li key={bullet} className="flex items-start gap-2">
                      <span
                        aria-hidden="true"
                        className="mt-1.5 h-1.5 w-1.5 shrink-0 rounded-full bg-[#00E5FF]"
                      />
                      <span>{bullet}</span>
                    </li>
                  ))}
                </ul>
              </article>
            ))}
          </div>
        </section>

        <section aria-labelledby="faq-heading" className="mt-16">
          <SectionHeading
            headingId="faq-heading"
            eyebrow="FAQs"
            title="Frequently asked questions"
          />
          <div className="mt-8">
            <FaqAccordion items={SUPPORT_FAQS} />
          </div>
        </section>

        <section
          aria-labelledby="support-contact-heading"
          className="mt-14 rounded-3xl border border-[#262636] bg-[#15151F] p-6 sm:p-8"
        >
          <div className="flex flex-col justify-between gap-6 sm:flex-row sm:items-center">
            <div className="flex items-start gap-3">
              <div className="flex h-10 w-10 shrink-0 items-center justify-center rounded-xl border border-[#262636] bg-[#1E1E2C] text-[#F472B6]">
                {release.supportEmail ? (
                  <Mail className="h-5 w-5" aria-hidden="true" />
                ) : (
                  <LifeBuoy className="h-5 w-5" aria-hidden="true" />
                )}
              </div>
              <div>
                <h2
                  id="support-contact-heading"
                  className="text-lg font-bold text-white"
                >
                  Official Support Contact
                </h2>
                {release.supportEmail ? (
                  <p className="mt-1 text-sm text-[#B7B7C5]">
                    Need help not covered above? Reach the verified OKOA SEM
                    support channel at{" "}
                    <a
                      href={`mailto:${release.supportEmail}`}
                      className="font-semibold text-[#F472B6] underline underline-offset-4 hover:text-white"
                    >
                      {release.supportEmail}
                    </a>
                    .
                  </p>
                ) : (
                  <p className="mt-1 text-sm leading-relaxed text-[#B7B7C5]">
                    An official support email address has not been published for
                    this deployment yet (<code className="font-mono text-white">NEXT_PUBLIC_SUPPORT_EMAIL</code>{" "}
                    is unconfigured). Use the troubleshooting guides above or review{" "}
                    <Link
                      href="/how-it-works"
                      className="font-semibold text-[#F472B6] underline underline-offset-4 hover:text-white"
                    >
                      setup instructions
                    </Link>{" "}
                    and{" "}
                    <Link
                      href="/privacy"
                      className="font-semibold text-[#F472B6] underline underline-offset-4 hover:text-white"
                    >
                      privacy controls
                    </Link>
                    .
                  </p>
                )}
              </div>
            </div>
          </div>
        </section>
      </div>
    </>
  );
}
