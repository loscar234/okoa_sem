"use client";

import { useEffect, useState } from "react";
import Link from "next/link";
import { usePathname } from "next/navigation";
import { Menu, X, Download } from "lucide-react";
import { PRIMARY_NAV_ITEMS } from "@/config/navigation";

export function MobileNav() {
  const [isOpen, setIsOpen] = useState(false);
  const pathname = usePathname();

  useEffect(() => {
    if (!isOpen) return;

    function handleKeyDown(event: KeyboardEvent) {
      if (event.key === "Escape") {
        setIsOpen(false);
      }
    }

    window.addEventListener("keydown", handleKeyDown);
    return () => window.removeEventListener("keydown", handleKeyDown);
  }, [isOpen]);

  return (
    <div className="md:hidden">
      <button
        type="button"
        aria-expanded={isOpen}
        aria-controls="mobile-primary-menu"
        aria-label={isOpen ? "Close navigation menu" : "Open navigation menu"}
        onClick={() => setIsOpen((prev) => !prev)}
        className="inline-flex h-11 w-11 items-center justify-center rounded-xl border border-[#262636] bg-[#15151F] text-white transition-colors hover:border-[#F472B6]/60 hover:text-[#F472B6]"
      >
        {isOpen ? <X className="h-5 w-5" aria-hidden="true" /> : <Menu className="h-5 w-5" aria-hidden="true" />}
      </button>

      {isOpen && (
        <div
          id="mobile-primary-menu"
          className="absolute inset-x-0 top-full z-50 border-b border-[#262636] bg-[#08080D]/98 px-4 pb-6 pt-3 shadow-2xl backdrop-blur-xl"
        >
          <nav aria-label="Mobile navigation" className="flex flex-col gap-1.5">
            {PRIMARY_NAV_ITEMS.map((item) => {
              const isActive = pathname === item.href;
              return (
                <Link
                  key={item.href}
                  href={item.href}
                  onClick={() => setIsOpen(false)}
                  aria-current={isActive ? "page" : undefined}
                  className={`rounded-xl px-4 py-3 text-sm font-medium transition-colors ${
                    isActive
                      ? "border border-[#F472B6]/40 bg-[#EC4899]/15 text-[#F472B6]"
                      : "text-[#B7B7C5] hover:bg-[#15151F] hover:text-white"
                  }`}
                >
                  {item.label}
                </Link>
              );
            })}
            <Link
              href="/download"
              onClick={() => setIsOpen(false)}
              className="mt-3 inline-flex min-h-12 items-center justify-center gap-2 rounded-full bg-gradient-to-r from-[#EC4899] to-[#FF1493] px-5 py-3 text-sm font-semibold text-white shadow-[0_0_24px_rgba(236,72,153,0.3)]"
            >
              <Download className="h-4 w-4" aria-hidden="true" />
              Download Android APK
            </Link>
          </nav>
        </div>
      )}
    </div>
  );
}
