import Link from "next/link";
import { FOOTER_NAV_ITEMS } from "@/config/navigation";
import { OkoaLogo } from "./OkoaLogo";

export function Footer() {
  return (
    <footer className="border-t border-[#262636] bg-[#08080D]">
      <div className="mx-auto max-w-6xl px-4 py-12 sm:px-6 lg:px-8">
        <div className="flex flex-col justify-between gap-8 md:flex-row md:items-start">
          <div className="max-w-sm">
            <OkoaLogo showSubtitle size="md" />
            <p className="mt-4 text-sm leading-relaxed text-[#B7B7C5]">
              Android academic discipline system pairing scheduled time windows,
              strict app blocking, hardware step verification, and transparent
              accountability.
            </p>
          </div>

          <nav
            aria-label="Footer navigation"
            className="grid grid-cols-2 gap-x-8 gap-y-3 sm:grid-cols-3"
          >
            {FOOTER_NAV_ITEMS.map((item) => (
              <Link
                key={item.href}
                href={item.href}
                className="text-sm font-medium text-[#B7B7C5] transition-colors hover:text-[#F472B6]"
              >
                {item.label}
              </Link>
            ))}
          </nav>
        </div>

        <div className="mt-10 flex flex-col justify-between gap-4 border-t border-[#262636] pt-6 text-xs text-[#9494A6] sm:flex-row sm:items-center">
          <p>&copy; {new Date().getFullYear()} OKOA SEM. Official public download portal.</p>
          <p>Android 7.0 (API 24)+ &middot; Package ID: com.okoasem.mobile</p>
        </div>
      </div>
    </footer>
  );
}
